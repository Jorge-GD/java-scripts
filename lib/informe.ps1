# informe.ps1 - El informe de la VDI (contrato 5.11): el filtro que quita lo privado del texto y las ayudas que leen
# la salida de otras ordenes. Solo ASCII.

# Nombres de usuario o de equipo tan comunes que no identifican a nadie: se dejan, porque quitarlos estropea el informe.
$script:NombresGenericos = @('root', 'user', 'users', 'admin', 'administrator', 'test', 'git', 'java', 'maven', 'mvn', 'kit', 'copilot', 'default', 'localhost', 'runner', 'ubuntu', 'debian', 'pwsh', 'powershell')

# Las marcas que pone el propio kit. Pasan el filtro de palabras tal cual.
$script:MarcasKit = @('<kit>', '<trabajo>', '<modelo>', '<redactado>', '<x>', '%USERPROFILE%')

# Los unicos nombres de fichero que pasan el filtro: los de siempre de un proyecto Maven.
$script:FicherosConocidos = @('pom.xml', 'settings.xml', 'mvnw', 'mvnw.cmd')

# El principio de una ruta: unidad (C:\), UNC (\\ o //), Linux con dos carpetas (/a/b), ~/ y %USERPROFILE%\, con comillas o parentesis delante.
$script:PatronInicioRuta = '^["''(\[]*(?:[A-Za-z]:[\\/]|\\\\|//|/[^/\s]+/|~[\\/]|%USERPROFILE%[\\/])'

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

# Pasa una palabra? Solo si, sin los signos [ ] ( ) , ; : . ! ? ' " de los extremos, es vacia, son letras ASCII con guiones sueltos dentro
# (non-resolvable), es un numero o una version (21.0.2, pero no una IP salvo 127.0.0.1) o es un fichero de build de siempre (pom.xml).
function Test-PalabraSegura([string]$Palabra) {
  $nucleo = $Palabra.Trim([char[]]'[](),;:.!?''"')
  if ($nucleo -eq '') { return $true }
  if ($nucleo -cmatch '^[A-Za-z]+(?:-[A-Za-z]+)*$') { return $true }
  if ($nucleo -cmatch '^[0-9]{1,9}(?:\.[0-9]{1,9})*$') {
    $ip = '^(?:(?:25[0-5]|2[0-4][0-9]|1?[0-9]{1,2})\.){3}(?:25[0-5]|2[0-4][0-9]|1?[0-9]{1,2})$'
    return ($nucleo -ceq '127.0.0.1' -or $nucleo -cnotmatch $ip)
  }
  return (@($script:FicherosConocidos) -ccontains $nucleo)
}

# Una palabra (sin blancos). Lo que ya es una marca se queda; lo que no pasa va a <x>, y las <x> seguidas se juntan en una.
function Protect-Palabra([string]$Palabra, [string]$PatronMarcas) {
  $partes = New-Object System.Collections.ArrayList
  foreach ($trozo in @([regex]::Split($Palabra, '(' + $PatronMarcas + ')'))) {
    if ($trozo -eq '') { continue }
    if ($trozo -cmatch ('^(?:' + $PatronMarcas + ')$') -or (Test-PalabraSegura $trozo)) { [void]$partes.Add($trozo) }
    else { [void]$partes.Add('<x>') }
  }
  return ([string]::Join('', @($partes)) -creplace '(?:<x>){2,}', '<x>')
}

# El ultimo trozo (indice) que se lleva una ruta que empieza en $Partes[$Desde]. Las carpetas pueden llevar blancos, asi que se sigue:
# hasta la comilla que cierra, si abrio una; si no, hasta la primera palabra que acaba en , ; . ! ? ) ] o :, y si no la hay, hasta el final.
function Get-FinRuta($Partes, [int]$Desde) {
  $inicio = [string]$Partes[$Desde]
  $comilla = ''
  $lead = [regex]::Match($inicio, '^["''(\[]*').Value
  if ($lead.Contains('"')) { $comilla = '"' }
  elseif ($lead.Contains([string][char]39)) { $comilla = [string][char]39 }
  $resto = $inicio.Substring($lead.Length)
  if ($comilla -ne '' -and $resto.Contains($comilla)) { return $Desde }
  if ($comilla -eq '' -and $inicio -cmatch '[,;.!?)\]:]$') { return $Desde }
  $fin = $Desde
  for ($j = $Desde + 1; $j -lt $Partes.Count; $j++) {
    $t = [string]$Partes[$j]
    if ($t -match '^\s') { continue }
    $fin = $j
    if ($comilla -ne '' -and $t.Contains($comilla)) { break }
    if ($comilla -eq '' -and $t -cmatch '[,;.!?)\]:]$') { break }
  }
  return $fin
}

# Una linea: palabra por palabra, por defecto no. Los blancos se dejan como estaban.
function Protect-Linea([string]$Linea, [string]$PatronMarcas) {
  $partes = @([regex]::Matches($Linea, '\S+|\s+') | ForEach-Object { $_.Value })
  $salida = New-Object System.Text.StringBuilder
  $pendiente = ''
  $ultimaX = $false
  $i = 0
  while ($i -lt $partes.Count) {
    $p = [string]$partes[$i]
    if ($p -match '^\s') { $pendiente = $p; $i++; continue }
    if ([regex]::IsMatch($p, $script:PatronInicioRuta)) {
      $nuevo = '<x>'
      if ($p -cmatch '^["''(\[]*%USERPROFILE%') { $nuevo = '%USERPROFILE%<x>' }
      $i = (Get-FinRuta $partes $i) + 1
    }
    else { $nuevo = Protect-Palabra $p $PatronMarcas; $i++ }
    if ($nuevo -ceq '<x>' -and $ultimaX) { $pendiente = ''; continue }
    [void]$salida.Append($pendiente).Append($nuevo)
    $pendiente = ''
    $ultimaX = ($nuevo -ceq '<x>')
  }
  [void]$salida.Append($pendiente)
  return $salida.ToString()
}

# Quita de un texto que viene de fuera lo que no puede salir de la maquina. En este orden:
# 1. Los NUL (un texto en UTF-16 leido como UTF-8) y los secretos (Protect-Secretos).
# 2. Lo que se conoce: los textos de -Exactos (texto -> marca), el perfil del usuario y los nombres de esta sesion y de -Nombres.
# 3. Palabra por palabra, y por defecto no: pasa solo una palabra de letras ASCII con guiones sueltos, un numero o una version.
#    Todo lo demas (rutas, correos, servidores, ids, hashes, letras con tilde) va a <x>. Una ruta que empieza por unidad, UNC, /a/b,
#    ~/ o %USERPROFILE%\ se lleva tambien lo que sigue hasta donde acaba, porque una carpeta puede llevar blancos.
# Con -SoloConocidos hace solo los pasos 1 y 2: es para un texto que ya escribio el kit, que no se tacha por palabras.
# El corte a 160 o 200 caracteres va despues, nunca antes: un corte a medias podria dejar media ruta.
function Protect-Informe {
  param(
    [string]$Texto,
    [hashtable]$Exactos = @{},
    [string[]]$Nombres = @(),
    [switch]$SoloConocidos
  )
  if ([string]::IsNullOrEmpty($Texto)) { return '' }
  $ic = [System.Text.RegularExpressions.RegexOptions]::IgnoreCase
  $fuera = $Texto.Replace([string][char]0, '')
  $fuera = [string](Protect-Secretos -Texto $fuera).Texto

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
  if ($SoloConocidos) { return $fuera }

  $marcas = @($script:MarcasKit | ForEach-Object { [regex]::Escape($_) })
  foreach ($m in @($Exactos.Values)) { if (-not [string]::IsNullOrWhiteSpace([string]$m)) { $marcas += [regex]::Escape([string]$m) } }
  $patronMarcas = ([string]::Join('|', @($marcas | Select-Object -Unique))) + '|\[REDACTED_[A-Z0-9_]+\]'
  $lineas = @($fuera -split "`r?`n" | ForEach-Object { Protect-Linea $_ $patronMarcas })
  return [string]::Join("`n", $lineas)
}

# Las primeras -N lineas que no estan vacias de un texto de fuera, ya filtradas y despues cortadas a -Max caracteres (160).
function Get-PrimerasLineas([string]$Texto, [int]$N, [hashtable]$Exactos = @{}, [int]$Max = 160) {
  $salida = New-Object System.Collections.ArrayList
  foreach ($l in @($Texto.Replace([string][char]0, '') -split "`r?`n")) {
    if ($l.Trim() -eq '') { continue }
    $limpia = Protect-Informe -Texto $l.Trim() -Exactos $Exactos
    if ($limpia.Length -gt $Max) { $limpia = $limpia.Substring(0, $Max) }
    [void]$salida.Add($limpia)
    if ($salida.Count -ge $N) { break }
  }
  return @($salida)
}

# Un texto de fuera en una sola linea (los blancos juntos pasan a uno), ya filtrado y despues cortado a -Max caracteres (200).
function Get-TextoUnaLinea([string]$Texto, [int]$Max = 200, [hashtable]$Exactos = @{}) {
  $uno = ($Texto.Replace([string][char]0, '') -replace '\s+', ' ').Trim()
  $limpio = Protect-Informe -Texto $uno -Exactos $Exactos
  if ($limpio.Length -gt $Max) { $limpio = $limpio.Substring(0, $Max) }
  return $limpio
}

# De la salida de '<programa> --version', solo el nombre del producto y el numero: git, gh, java, copilot o mvn. No se copia ninguna linea.
# Devuelve una lista de textos ('git 2.47.1'; con mvn, tambien 'Java version: 17.0.9'); vacia si no reconoce nada.
function Get-VersionesProducto([string]$Texto, [string]$Producto) {
  $t = $Texto.Replace([string][char]0, '')
  $salida = New-Object System.Collections.ArrayList
  if ($Producto -eq 'git' -or $Producto -eq 'gh') {
    $m = [regex]::Match($t, '(?mi)^\s*' + $Producto + ' version (\d+(?:\.\d+)+)')
    if ($m.Success) { [void]$salida.Add($Producto + ' ' + $m.Groups[1].Value) }
  }
  elseif ($Producto -eq 'java') {
    $m = [regex]::Match($t, '(?mi)^\s*(openjdk|java) version "(\d+(?:\.\d+)*(?:_\d+)?)"')
    if ($m.Success) { [void]$salida.Add($m.Groups[1].Value.ToLowerInvariant() + ' ' + $m.Groups[2].Value) }
  }
  elseif ($Producto -eq 'copilot') {
    $m = [regex]::Match($t, '(?i)copilot[^\r\n\d]{0,20}(\d+(?:\.\d+)+)')
    if (-not $m.Success) {
      $primera = ''
      foreach ($l in @($t -split "`r?`n")) { if ($l.Trim() -ne '') { $primera = $l; break } }
      $m = [regex]::Match($primera, '(\d+(?:\.\d+)+)')
    }
    if ($m.Success) { [void]$salida.Add('copilot ' + $m.Groups[1].Value) }
  }
  elseif ($Producto -eq 'mvn') {
    $m = [regex]::Match($t, '(?mi)^\s*Apache Maven (\d+(?:\.\d+)+)')
    if ($m.Success) { [void]$salida.Add('Apache Maven ' + $m.Groups[1].Value) }
    $j = [regex]::Match($t, '(?m)^\s*Java version: (\d+(?:\.\d+)*(?:_\d+)?)')
    if ($j.Success) { [void]$salida.Add('Java version: ' + $j.Groups[1].Value) }
  }
  return @($salida)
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
