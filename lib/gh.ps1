# gh.ps1 - gh solo en lectura, por una lista blanca de ordenes (contrato 5.9). Solo ASCII.
# Ninguna orden crea, cambia ni borra nada en GitHub: ni pr create, merge, edit o comment, ni api, ni run rerun, ni --web.
# Una orden que no es exactamente una de la lista da el codigo 9 (defecto del kit) y no llega a lanzarse.

# Las formas permitidas, ya sin -R. Cada una es un patron sobre los argumentos unidos por espacios, anclado con \z (el $ de .NET deja
# pasar un salto de linea al final). ConR dice si la orden admite -R <dueno/repo>: solo pr view, pr checks, run view y repo view.
$script:GhPermitidas = @(
  @{ Patron = '^--version\z'; ConR = $false },
  @{ Patron = '^auth status\z'; ConR = $false },
  @{ Patron = '^pr view [0-9]+ --json [A-Za-z]+(,[A-Za-z]+)*\z'; ConR = $true },
  @{ Patron = '^pr checks [0-9]+ --json [A-Za-z]+(,[A-Za-z]+)*\z'; ConR = $true },
  @{ Patron = '^run view [0-9]+ --log-failed( --job [0-9]+)?\z'; ConR = $true },
  @{ Patron = '^repo view --json [A-Za-z]+(,[A-Za-z]+)*\z'; ConR = $true }
)

# Comprueba una orden de gh contra la lista blanca. Si no vale, lanza el codigo 9. -R owner/repo puede ir, una sola vez, al final,
# y solo en las ordenes que lo admiten. Ningun argumento lleva saltos de linea ni nada fuera de letras, cifras y , . _ / -.
function Assert-OrdenGh([string[]]$Argumentos) {
  $lista = @($Argumentos)
  if ($lista.Count -eq 0) { New-ErrorKit -Codigo 9 -Mensaje 'gh: orden vacia.' }
  foreach ($a in $lista) {
    if ($null -eq $a -or $a -cnotmatch '^[A-Za-z0-9,._/-]+\z') { New-ErrorKit -Codigo 9 -Mensaje ('gh: argumento no permitido: ' + (($a -replace '[\r\n]', '?'))) }
  }
  $resto = @()
  $conR = $false
  for ($i = 0; $i -lt $lista.Count; $i++) {
    if ($lista[$i] -ceq '-R') {
      if ($conR) { New-ErrorKit -Codigo 9 -Mensaje 'gh: -R solo puede ir una vez.' }
      $conR = $true
      if ($i -ne $lista.Count - 2) { New-ErrorKit -Codigo 9 -Mensaje 'gh: -R va al final de la orden, con un valor dueno/repo.' }
      if ($lista[$i + 1] -cnotmatch '^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+\z') { New-ErrorKit -Codigo 9 -Mensaje ('gh: -R pide dueno/repo y llego ' + $lista[$i + 1]) }
      break
    }
    $resto += $lista[$i]
  }
  $forma = $resto -join ' '
  foreach ($permitida in $script:GhPermitidas) {
    if ($forma -cmatch $permitida.Patron) {
      if ($conR -and -not $permitida.ConR) { New-ErrorKit -Codigo 9 -Mensaje ('gh: esta orden no admite -R: gh ' + ($lista -join ' ')) }
      return
    }
  }
  New-ErrorKit -Codigo 9 -Mensaje ('gh: orden fuera de la lista blanca: gh ' + ($lista -join ' '))
}

# Lanza gh (el de GhExe) con una orden de lectura de la lista blanca. Devuelve { Codigo; Salida; Errores; Texto; Agotado; Segundos }.
# Un codigo distinto de 0 no lanza: lo devuelve. Una orden fuera de la lista da el codigo 9 sin lanzar nada.
function Invoke-Gh([string[]]$Argumentos, [string]$Dir = '') {
  Assert-OrdenGh -Argumentos $Argumentos
  $exe = (Get-ConfigActiva).GhExe
  return (Invoke-Proceso -Exe $exe -Argumentos @($Argumentos) -Dir $Dir -Segundos 120)
}

# El estado de los checks de una PR: { Estado; Checks; Texto }. Estado es 'rojo' (alguno en fail o cancel), 'pendiente'
# (alguno sin pasar, tambien uno sin bucket), 'verde' (todos en pass o skipping) o 'sin-checks'. Checks son los objetos de gh
# (name, state, bucket, link, workflow). Manda siempre el campo bucket de una lista JSON, sea cual sea el codigo de gh (0, 1 u 8) y diga lo que diga
# un nombre. 'sin-checks' sale con una lista vacia o con el codigo 1 y el texto 'no checks reported'. Lo demas que no sea una lista JSON
# (un JSON de error, texto suelto, nada) da el codigo 3 con el texto de gh.
# -Pr es el numero y -RepoGh es 'dueno/repo' (si falta, gh usa el repo de la carpeta). Datos mal puestos dan el codigo 2.
function Get-ChecksPr([string]$Pr, [string]$RepoGh = '', [string]$Dir = '') {
  if ($Pr -cnotmatch '^\d+$') { New-ErrorKit -Codigo 2 -Mensaje ('La PR tiene que ser un numero y llego: ' + $Pr) }
  $args1 = @('pr', 'checks', $Pr, '--json', 'name,state,bucket,link,workflow')
  if ($RepoGh -ne '') {
    if ($RepoGh -cnotmatch '^[\w.-]+/[\w.-]+$') { New-ErrorKit -Codigo 2 -Mensaje ('El repo de GitHub tiene que ser dueno/repo y llego: ' + $RepoGh) }
    $args1 += @('-R', $RepoGh)
  }
  $r = Invoke-Gh -Argumentos $args1 -Dir $Dir
  $vacio = [pscustomobject]@{ Estado = 'sin-checks'; Checks = @(); Texto = $r.Texto }
  $salida = ([string]$r.Salida).Trim()
  $datos = $null
  $legible = $false
  if ($salida.StartsWith('[')) {
    try { $datos = ConvertFrom-Json -InputObject $salida; $legible = $true } catch { $legible = $false }
  }
  if (-not $legible) {
    if ($r.Codigo -eq 1 -and $r.Texto -match 'no checks reported') { return $vacio }
    $quien = $r.Texto.Trim()
    if ($quien -eq '') { $quien = 'gh salio con el codigo ' + $r.Codigo + ' sin decir nada.' }
    New-ErrorKit -Codigo 3 -Mensaje ('gh no pudo dar los checks de la PR ' + $Pr + ': ' + $quien)
  }
  $checks = @(@($datos) | Where-Object { $null -ne $_ })
  if ($checks.Count -eq 0) { return $vacio }
  $estado = 'verde'
  foreach ($c in $checks) {
    $bucket = ([string]$c.bucket).ToLowerInvariant()
    if ($bucket -eq 'fail' -or $bucket -eq 'cancel') { $estado = 'rojo'; break }
    if ($bucket -ne 'pass' -and $bucket -ne 'skipping') { $estado = 'pendiente' }
  }
  return [pscustomobject]@{ Estado = $estado; Checks = $checks; Texto = $r.Texto }
}
