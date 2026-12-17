# informe.ps1 - El informe de la VDI (contrato 5.11): el filtro que quita lo privado del texto y las ayudas que leen
# la salida de otras ordenes. Solo ASCII.

# Nombres de usuario o de equipo tan comunes que no identifican a nadie: se dejan, porque quitarlos estropea el informe.
$script:NombresGenericos = @('root', 'user', 'users', 'admin', 'administrator', 'test', 'git', 'java', 'maven', 'mvn', 'kit', 'copilot', 'default', 'localhost', 'runner', 'ubuntu', 'debian', 'pwsh', 'powershell')

# Un texto y sus variantes con las barras de las dos formas y con las barras dobladas del JSON, de la mas larga a la mas corta.
function Get-VariantesRuta([string]$Texto) {
  $t = $Texto.Trim().TrimEnd('\', '/')
  $variantes = @($t, $t.Replace('\', '/'), $t.Replace('/', '\'), $t.Replace('\', '\\')) | Select-Object -Unique
  return @($variantes | Sort-Object { $_.Length } -Descending)
}

# Los nombres del usuario, el equipo y el dominio de esta sesion, sin los genericos y sin repetir.
function Get-NombresSesion {
  $crudos = @($env:USERNAME, $env:USER, $env:COMPUTERNAME, $env:HOSTNAME, $env:USERDOMAIN)
  try { $crudos += @([System.Environment]::UserName, [System.Environment]::MachineName, [System.Environment]::UserDomainName) }
  catch { $null = $_ }
  return @($crudos | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
}

# Quita de un texto lo que no puede salir de la maquina. Primero pasa Protect-Secretos. Despues, en este orden:
# 1. Los textos que se conocen, en -Exactos (texto -> marca), y el perfil del usuario: la mas larga primero.
# 2. Remotos (ssh://, git://, file://, git@host:dueno/repo.git), correos y URLs web (salvo las locales).
# 3. Cualquier otra ruta absoluta: de unidad, UNC o de Linux con dos carpetas o mas.
# 4. Los servidores sueltos: tres etiquetas o mas con un final que no es de fichero, o dos con un final de red conocido.
# 5. Los nombres: el usuario, el equipo y el dominio de esta sesion y los de -Nombres. Los de 5 letras o mas, en cualquier sitio; los cortos,
#    solo como palabra entera.
# Las versiones (2.91.0) y los nombres de fichero (pom.xml) no se tocan.
function Protect-Informe {
  param(
    [string]$Texto,
    [hashtable]$Exactos = @{},
    [string[]]$Nombres = @()
  )
  if ([string]::IsNullOrEmpty($Texto)) { return '' }
  $ic = [System.Text.RegularExpressions.RegexOptions]::IgnoreCase
  $fuera = $Texto
  $fuera = [string](Protect-Secretos -Texto $fuera).Texto

  # 1. Lo que se conoce.
  $conocidos = New-Object System.Collections.ArrayList
  foreach ($k in $Exactos.Keys) { [void]$conocidos.Add([pscustomobject]@{ Texto = [string]$k; Marca = [string]$Exactos[$k] }) }
  foreach ($perfil in @($env:USERPROFILE, $env:HOME)) { [void]$conocidos.Add([pscustomobject]@{ Texto = [string]$perfil; Marca = '%USERPROFILE%' }) }
  $variantes = New-Object System.Collections.ArrayList
  foreach ($c in $conocidos) {
    if ([string]::IsNullOrWhiteSpace($c.Texto) -or $c.Texto.Trim().Length -lt 2) { continue }
    foreach ($v in @(Get-VariantesRuta $c.Texto)) { if ($v.Length -ge 2) { [void]$variantes.Add([pscustomobject]@{ Texto = $v; Marca = $c.Marca }) } }
  }
  foreach ($v in @($variantes | Sort-Object { $_.Texto.Length } -Descending)) {
    $fuera = [regex]::Replace($fuera, '(?<![A-Za-z0-9])' + [regex]::Escape($v.Texto) + '(?![A-Za-z0-9])', $v.Marca.Replace('$', '$$'), $ic)
  }
  $fuera = [regex]::Replace($fuera, '(?i)(?<![A-Za-z0-9])[A-Z]:[\\/]+Users[\\/]+[^\\/\s"''<>|:*?]+', '%USERPROFILE%')

  # 2. Remotos, correos y URLs.
  $fuera = [regex]::Replace($fuera, '(?i)\b(?:ssh|git|file|git\+ssh|ssh\+git)://[^\s"''<>)]+', '<remoto>')
  $fuera = [regex]::Replace($fuera, '(?<![\w.%+\-])[\w.\-]+@[\w.\-]+:(?![\\/]{2})[^\s"''<>)]+', '<remoto>')
  $fuera = [regex]::Replace($fuera, '[A-Za-z0-9._%+\-]+@[A-Za-z0-9\-]+(?:\.[A-Za-z0-9\-]+)+', '<redactado>')
  $fuera = [regex]::Replace($fuera, '(?i)\bhttps?://(?!(?:127\.0\.0\.1|localhost)(?:[:/]|$))[^\s"''<>)]+', '<url>')
  $fuera = [regex]::Replace($fuera, '(?i)(token=)[0-9a-f]+', '${1}<oculto>')

  # 3. Otras rutas absolutas. Las carpetas de en medio de una ruta de unidad pueden llevar espacios; la ultima, no.
  $carpeta = '[^\\/:*?"<>|\r\n]+'
  $fuera = [regex]::Replace($fuera, '(?<![A-Za-z0-9<])[A-Za-z]:[\\/](?:' + $carpeta + '[\\/])*[^\\/:*?"<>|\s]*', '<ruta>')
  $fuera = [regex]::Replace($fuera, '(?<![\\\w])\\\\[^\\/:*?"<>|\s]+(?:[\\/](?:' + $carpeta + '[\\/])*[^\\/:*?"<>|\s]*)?', '<ruta>')
  $fuera = [regex]::Replace($fuera, '(?<![\w.:/<>%~\-])/(?:[A-Za-z0-9._@+~\-]+/)+[A-Za-z0-9._@+~\-]*', '<ruta>')

  # 4. Servidores sueltos.
  $ficheros = 'java|xml|txt|json|jar|class|properties|md|log|out|err|cmd|bat|exe|ps1|psd1|sh|xlsx|xls|yml|yaml|html|css|js|zip|gz|lock|sql|csv|tmp|bak|git|ini|cfg|conf|tsv'
  $redes = 'com|net|org|io|dev|local|lan|corp|internal|intranet|example|invalid|test|es|eu|gov|edu|int|cloud|app'
  $fuera = [regex]::Replace($fuera, '(?i)(?<![\w.\-@/\\%<])(?:[a-z][a-z0-9\-]*\.){2,}(?!(?:' + $ficheros + ')\b)[a-z]{2,24}(?![\w\-]|\.\w)', '<host>')
  $fuera = [regex]::Replace($fuera, '(?i)(?<![\w.\-@/\\%<])[a-z][a-z0-9\-]*\.(?:' + $redes + ')(?![\w\-]|\.\w)', '<host>')

  # 5. Nombres.
  $conjunto = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)
  foreach ($crudo in (@(Get-NombresSesion) + @($Nombres))) {
    if ([string]::IsNullOrWhiteSpace($crudo)) { continue }
    $limpio = $crudo.Trim().TrimStart('\')
    $candidatos = @($limpio)
    if ($limpio.Contains('.')) { $candidatos += @(($limpio -split '\.', 2)[0]) }
    foreach ($n in $candidatos) {
      if ($n.Length -lt 2 -or @($script:NombresGenericos) -contains $n.ToLowerInvariant()) { continue }
      [void]$conjunto.Add($n)
    }
  }
  foreach ($n in @($conjunto | Sort-Object { $_.Length } -Descending)) {
    if ($n.Length -ge 5) { $patron = [regex]::Escape($n) }
    else { $patron = '(?<![A-Za-z])' + [regex]::Escape($n) + '(?![A-Za-z])' }
    $fuera = [regex]::Replace($fuera, $patron, '<redactado>', $ic)
  }
  return $fuera
}

# La version mayor de Java que dice la salida de 'java -version': 17 en "17.0.9", 8 en "1.8.0_392". 0 si no se lee.
function Get-VersionJavaMayor([string]$Texto) {
  $m = [regex]::Match($Texto, '(?m)\bversion\s+"(\d+)(?:\.(\d+))?')
  if (-not $m.Success) { $m = [regex]::Match($Texto, '(?m)^(?:openjdk|java)\s+(\d+)(?:\.(\d+))?') }
  if (-not $m.Success) { return 0 }
  $mayor = [int]$m.Groups[1].Value
  if ($mayor -eq 1 -and $m.Groups[2].Success) { return [int]$m.Groups[2].Value }
  return $mayor
}

# Las opciones de Copilot que usa el kit, sacadas de los argumentos que monta Get-ArgsCopilot en sus dos perfiles.
function Get-OpcionesDelKit {
  $lista = New-Object System.Collections.ArrayList
  foreach ($perfil in @('edita', 'lee')) {
    $montado = Get-ArgsCopilot -Perfil $perfil -Modelo 'modelo' -Cap 1 -FicheroPrompt 'prompt.md' -FicheroUso 'uso.json' -Repo '.'
    foreach ($a in @($montado.Argumentos)) {
      if ($a -cnotmatch '^--?[A-Za-z]') { continue }
      $nombre = ($a -split '=', 2)[0]
      if (-not $lista.Contains($nombre)) { [void]$lista.Add($nombre) }
    }
  }
  return @($lista)
}

# Sale -Opcion en el texto de 'copilot --help'? Ha de ir despues de un blanco o una coma y antes de un blanco, una coma, = o [.
function Test-OpcionEnAyuda([string]$Ayuda, [string]$Opcion) {
  return [regex]::IsMatch($Ayuda, '(?m)(?:^|[\s,])' + [regex]::Escape($Opcion) + '(?=$|[\s,=\[])')
}

# Que opciones de las que usa el kit tiene este Copilot, y cual es la de esfuerzo: { Opciones = @({Opcion; Esta}); Esfuerzo }.
# Esfuerzo es '' si no hay ninguna de las conocidas.
function Get-OpcionesCopilot([string]$Ayuda) {
  $opciones = @(Get-OpcionesDelKit | ForEach-Object { [pscustomobject]@{ Opcion = $_; Esta = (Test-OpcionEnAyuda -Ayuda $Ayuda -Opcion $_) } })
  $esfuerzo = ''
  foreach ($candidata in @('--reasoning-effort', '--effort')) {
    if (Test-OpcionEnAyuda -Ayuda $Ayuda -Opcion $candidata) { $esfuerzo = $candidata; break }
  }
  return [pscustomobject]@{ Opciones = $opciones; Esfuerzo = $esfuerzo }
}

# Los IDs (o el nombre del banco) de las lineas 'FALLA ...' que escribe tests/probar-todo.ps1: sin repetir y hasta 30.
function Get-IdsFallidos([string]$Texto) {
  $ids = New-Object System.Collections.ArrayList
  foreach ($linea in @($Texto -split "`r?`n")) {
    $m = [regex]::Match($linea, '^FALLA (\S+)')
    if (-not $m.Success) { continue }
    $id = $m.Groups[1].Value.TrimEnd(':')
    if ($ids.Contains($id)) { continue }
    [void]$ids.Add($id)
    if ($ids.Count -ge 30) { break }
  }
  return @($ids)
}

# Lee la ultima linea 'CREDITOS: ...' de la salida de una orden: { Hay; Gastado; Llamadas; SinDato }.
function Read-LineaCreditos([string]$Texto) {
  $r = [pscustomobject]@{ Hay = $false; Gastado = [double]0; Llamadas = 0; SinDato = 0 }
  $patron = '^CREDITOS: gastados ([0-9]+(?:\.[0-9]+)?)(?: de [0-9]+(?:\.[0-9]+)?)? en ([0-9]+) llamadas?(?: \(([0-9]+) sin dato, contadas a su tope\))?\s*$'
  foreach ($linea in @($Texto -split "`r?`n")) {
    $m = [regex]::Match($linea, $patron)
    if (-not $m.Success) { continue }
    $r.Hay = $true
    $r.Gastado = [double]::Parse($m.Groups[1].Value, [System.Globalization.CultureInfo]::InvariantCulture)
    $r.Llamadas = [int]$m.Groups[2].Value
    $r.SinDato = 0
    if ($m.Groups[3].Success) { $r.SinDato = [int]$m.Groups[3].Value }
  }
  return $r
}
