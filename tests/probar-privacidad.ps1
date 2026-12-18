<#
.SYNOPSIS
Comprueba que el repo del kit no lleva datos privados: correos, rutas de usuario, ids de modelo ni nada de tu fichero de patrones.

.DESCRIPTION
Revisa todos los ficheros de "git ls-files -co --exclude-standard" (los binarios, con un byte NUL, se saltan).
Si existe <git-common-dir>/info/privado-patrones.txt, cada linea es una regex que no distingue mayusculas; el hallazgo se
escribe como fichero:linea:patron #n, nunca con el texto que encontro. Si no existe, escribe SIN MEDIR y no falla.
Las comprobaciones fijas corren siempre: correos (menos noreply, example.invalid y git@github.com), rutas de usuario de
Linux, macOS y Windows (con barras normales, invertidas o escapadas) y textos con forma de id de modelo. Una sola excepcion
por fichero: en guias/modelos-copilot.html la comprobacion de id de modelo deja pasar los 10 nombres de la lista cerrada
(tests/modelos-lista.ps1) y marca todo lo demas; correos, rutas y patrones propios se comprueban igual. Los ficheros UTF-16
y UTF-32 con BOM se decodifican. Tambien se revisa el NOMBRE de cada fichero: el hallazgo
sale con la linea 0 y el nombre con lo hallado cambiado por *.

.PARAMETER Dir
Carpeta de las pruebas. Por defecto, <kit>/.trabajo/pruebas/<fecha>-<pid>.

.PARAMETER Solo
Solo corren los casos cuyo nombre lleva este texto.

.PARAMETER Conservar
Deja la carpeta de las pruebas al terminar.

.PARAMETER Revisar
Ruta de un repo. Con ella no corren las pruebas: solo se revisa ese repo y se escriben los hallazgos.

.EXAMPLE
pwsh -NoProfile -File tests/probar-privacidad.ps1 -Revisar .

.NOTES
Codigos de salida: 0 sin hallazgos; 1 con hallazgos o algun caso mal.
#>
param([string]$Dir = '', [string]$Solo = '', [switch]$Conservar, [string]$Revisar = '')
$ErrorActionPreference = 'Stop'
. (Join-Path (Join-Path (Split-Path -Parent $PSScriptRoot) 'lib') 'comun.ps1')
. (Join-Path $PSScriptRoot 'modelos-lista.ps1')

# ============================== EL COMPROBADOR ==============================
# Las comprobaciones fijas. Los textos de las rutas van partidos para que este fichero no se encuentre a si mismo.
# La ruta de Linux o de macOS (/ho-me/<usuario> o /Us-ers/<usuario>, con la mayuscula exacta) vale aunque acabe la linea.
# La de Windows lleva cualquier unidad, una o dos barras (de las dos clases, tambien la JSON escapada) y no distingue mayusculas.
$script:Fijas = @(
  @{ Que = 'correo'; Regex = '[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)*\.[A-Za-z]{2,}' },
  @{ Que = 'ruta de usuario'; Regex = ('(?-i:/ho' + 'me/|/Us' + 'ers/)[A-Za-z0-9_.-]+') },
  @{ Que = 'ruta de usuario'; Regex = ('[A-Za-z]:[\\/]{1,2}Us' + 'ers[\\/]{1,2}[A-Za-z0-9_.-]+') },
  @{ Que = 'id de modelo'; Regex = '\b(gpt|claude|gemini|mai|grok|llama|o[1-9])-[a-z0-9.]+' })

# Un correo de verdad: no vale ni uno noreply ni uno de example.invalid, ni la direccion ssh de GitHub.
# Otro usuario git@ (un servidor propio) si es un correo.
function Test-CorreoReal([string]$Texto) {
  $baja = $Texto.ToLowerInvariant()
  if ($baja.Contains('noreply')) { return $false }
  if ($baja.EndsWith('example.invalid')) { return $false }
  if ($baja -eq 'git@github.com') { return $false }
  return $true
}

# El texto de un fichero, o $null si es binario. Un UTF-16 o UTF-32 con BOM se decodifica (lleva bytes NUL y no es binario).
function Get-TextoFichero([byte[]]$Bytes) {
  $n = $Bytes.Length
  if ($n -ge 4 -and $Bytes[0] -eq 0xFF -and $Bytes[1] -eq 0xFE -and $Bytes[2] -eq 0 -and $Bytes[3] -eq 0) { return [System.Text.Encoding]::UTF32.GetString($Bytes, 4, $n - 4) }
  if ($n -ge 4 -and $Bytes[0] -eq 0 -and $Bytes[1] -eq 0 -and $Bytes[2] -eq 0xFE -and $Bytes[3] -eq 0xFF) { return (New-Object System.Text.UTF32Encoding($true, $false)).GetString($Bytes, 4, $n - 4) }
  if ($n -ge 2 -and $Bytes[0] -eq 0xFF -and $Bytes[1] -eq 0xFE) { return [System.Text.Encoding]::Unicode.GetString($Bytes, 2, $n - 2) }
  if ($n -ge 2 -and $Bytes[0] -eq 0xFE -and $Bytes[1] -eq 0xFF) { return [System.Text.Encoding]::BigEndianUnicode.GetString($Bytes, 2, $n - 2) }
  if ([System.Array]::IndexOf($Bytes, [byte]0) -ge 0) { return $null }
  return [System.Text.Encoding]::UTF8.GetString($Bytes)
}

# El nombre de un fichero con lo que coincide cambiado por *, y que comprobaciones saltaron en el nombre: { Mostrar; Que }.
# El nombre privado no se escribe nunca: lo que se muestra es el enmascarado, tambien en los hallazgos del contenido.
function Get-NombreEnmascarado([string]$Rel, $Fijas, $Privados) {
  $mostrar = $Rel
  $que = @()
  $reglas = @()
  foreach ($f in $Fijas) { $reglas += [pscustomobject]@{ Que = $f.Que; Regex = $f.Regex } }
  foreach ($p in $Privados) { if ($null -ne $p.Regex) { $reglas += [pscustomobject]@{ Que = ('patron #' + $p.N); Regex = $p.Regex } } }
  foreach ($r in $reglas) {
    $hallado = $false
    $coincidencias = @($r.Regex.Matches($mostrar) | Where-Object { $r.Que -ne 'correo' -or (Test-CorreoReal $_.Value) })
    for ($i = $coincidencias.Count - 1; $i -ge 0; $i--) {
      $mostrar = $mostrar.Substring(0, $coincidencias[$i].Index) + '*' + $mostrar.Substring($coincidencias[$i].Index + $coincidencias[$i].Length)
      $hallado = $true
    }
    if ($hallado) { $que += $r.Que }
  }
  return [pscustomobject]@{ Mostrar = $mostrar; Que = $que }
}

# Los patrones del fichero privado del repo: { Existe; Patrones = lista de { N; Regex } }.
function Get-PatronesPrivados([string]$Repo) {
  $ruta = Join-Ruta (Get-GitComun -Repo $Repo) 'info/privado-patrones.txt'
  if (-not (Test-Path -LiteralPath $ruta -PathType Leaf)) { return [pscustomobject]@{ Existe = $false; Patrones = @() } }
  $lista = @()
  $lineas = [System.IO.File]::ReadAllLines($ruta)
  for ($i = 0; $i -lt $lineas.Count; $i++) {
    if ($lineas[$i].Trim() -eq '') { continue }
    $regex = $null
    try { $regex = New-Object System.Text.RegularExpressions.Regex($lineas[$i], [System.Text.RegularExpressions.RegexOptions]::IgnoreCase) }
    catch { $regex = $null }
    $lista += [pscustomobject]@{ N = ($i + 1); Regex = $regex }
  }
  return [pscustomobject]@{ Existe = $true; Patrones = $lista }
}

# Un fichero con permiso para nombrar los modelos de la lista cerrada (contrato 3). Solo uno, y solo para el id de modelo.
$script:FicheroConModelos = 'guias/modelos-copilot.html'

# La linea sin los nombres de la lista cerrada (sin distinguir nada: la lista va con su mayuscula exacta).
function Remove-ModelosCerrados([string]$Linea) {
  foreach ($n in $script:ModelosCerrados) { $Linea = [regex]::Replace($Linea, $n, ' ') }
  return $Linea
}

# Revisa un repo. Devuelve { SinMedir; Hallazgos = lista de { Fichero; Linea; Que } }. Nunca lleva el texto encontrado.
function Invoke-RevisionPrivacidad([string]$Repo) {
  $raizRepo = Get-RaizRepo -Repo $Repo
  $privados = Get-PatronesPrivados $raizRepo
  $fijas = @()
  foreach ($f in $script:Fijas) { $fijas += [pscustomobject]@{ Que = $f.Que; Regex = (New-Object System.Text.RegularExpressions.Regex($f.Regex, [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)) } }
  $hallazgos = @()
  foreach ($p in $privados.Patrones) {
    if ($null -eq $p.Regex) { $hallazgos += [pscustomobject]@{ Fichero = 'privado-patrones.txt'; Linea = $p.N; Que = ('patron #' + $p.N + ' no es una regex valida') } }
  }
  $salida = (Invoke-Git -Repo $raizRepo -Argumentos @('ls-files', '-co', '--exclude-standard', '-z')).Salida
  $rutas = @($salida -split [string][char]0 | Where-Object { $_ -ne '' })
  foreach ($rel in $rutas) {
    $nombre = Get-NombreEnmascarado $rel $fijas $privados.Patrones
    foreach ($q in $nombre.Que) { $hallazgos += [pscustomobject]@{ Fichero = $nombre.Mostrar; Linea = 0; Que = ('nombre: ' + $q) } }
    $abs = Join-Ruta $raizRepo $rel
    if (-not (Test-Path -LiteralPath $abs -PathType Leaf)) { continue }
    $texto = Get-TextoFichero ([System.IO.File]::ReadAllBytes($abs))
    if ($null -eq $texto) { continue }
    $lineas = @($texto -split "`n")
    for ($i = 0; $i -lt $lineas.Count; $i++) {
      $l = $lineas[$i]
      foreach ($f in $fijas) {
        $visto = $l
        if ($f.Que -eq 'id de modelo' -and $rel -ceq $script:FicheroConModelos) { $visto = Remove-ModelosCerrados $l }
        foreach ($m in $f.Regex.Matches($visto)) {
          if ($f.Que -eq 'correo' -and -not (Test-CorreoReal $m.Value)) { continue }
          $hallazgos += [pscustomobject]@{ Fichero = $nombre.Mostrar; Linea = ($i + 1); Que = $f.Que }
          break
        }
      }
      foreach ($p in $privados.Patrones) {
        if ($null -ne $p.Regex -and $p.Regex.IsMatch($l)) { $hallazgos += [pscustomobject]@{ Fichero = $nombre.Mostrar; Linea = ($i + 1); Que = ('patron #' + $p.N) } }
      }
    }
  }
  return [pscustomobject]@{ SinMedir = (-not $privados.Existe); Hallazgos = $hallazgos }
}

if ($Revisar) {
  try {
    $r = Invoke-RevisionPrivacidad -Repo $Revisar
    if ($r.SinMedir) { Write-Host 'SIN MEDIR: no hay patrones privados' }
    foreach ($h in $r.Hallazgos) { Write-Host ($h.Fichero + ':' + $h.Linea + ':' + $h.Que) }
    Write-Host ('HALLAZGOS: ' + @($r.Hallazgos).Count)
    if (@($r.Hallazgos).Count -gt 0) { exit 1 }
    exit 0
  }
  catch {
    Write-Host ('Error: ' + $_.Exception.Message)
    exit (Get-CodigoKit $_)
  }
}

. (Join-Path $PSScriptRoot 'comun-pruebas.ps1')
$yo = Join-Ruta $PSScriptRoot 'probar-privacidad.ps1'

# ================================== CASOS ==================================
$casos = [ordered]@{
  'PRI-01 el repo da 0 coincidencias con el fichero de patrones' = {
    $privados = Get-PatronesPrivados $script:KitRaiz
    $r = Invoke-RevisionPrivacidad -Repo $script:KitRaiz
    Comprueba 'mide con el fichero de patrones si existe' ($r.SinMedir -eq (-not $privados.Existe))
    foreach ($h in @($r.Hallazgos)) { Comprueba ($h.Fichero + ':' + $h.Linea + ':' + $h.Que) $false 'dato privado' }
    foreach ($p in @($privados.Patrones)) { Comprueba ('el patron #' + $p.N + ' es una regex valida') ($null -ne $p.Regex) }
  }

  'PRI-02 sin el fichero de patrones escribe SIN MEDIR y no falla' = {
    $esc = Nuevo-Escenario
    $copia = Nuevo-Juguete $esc 'copia'
    Comprueba 'la copia no tiene fichero de patrones' (-not (Test-Path -LiteralPath (Join-Ruta $copia '.git/info/privado-patrones.txt')))
    $r = Lanzar $yo @('-Revisar', $copia) 120
    Igual 'sale con 0' 0 $r.Codigo
    Comprueba 'escribe SIN MEDIR: no hay patrones privados' ($r.Texto -match 'SIN MEDIR: no hay patrones privados') $r.Texto
    Comprueba 'no hay hallazgos' ($r.Texto -match 'HALLAZGOS: 0') $r.Texto
  }

  'PRI-03 un correo, una ruta de usuario y un id de modelo plantados se encuentran y sale 1' = {
    $esc = Nuevo-Escenario
    $copia = Nuevo-Juguete $esc 'copia'
    $correo = 'alguien' + '@' + 'empresa-ficticia.com'
    $rutaLinux = '/ho' + 'me/' + 'persona/proyecto/x'
    $rutaWin = 'C:\Us' + 'ers\' + 'persona\x'
    $modelo = 'gem' + 'ini-' + 'x1'
    $texto = @('linea uno', ('contacto ' + $correo), 'linea tres', ('ruta ' + $rutaLinux), ('ruta ' + $rutaWin), ('uso ' + $modelo), 'linea siete') -join "`n"
    Escribe $copia 'src/notas.txt' ($texto + "`n")
    $ok = @('kit@example.invalid', '12345+persona@users.noreply.github.com', 'git@github.com:dueno/proyecto.git') -join ' '
    Escribe $copia 'src/permitidos.txt' ($ok + "`n")
    [System.IO.File]::WriteAllBytes((Join-Ruta $copia 'src/binario.bin'), [System.Text.Encoding]::UTF8.GetBytes($correo + [string][char]0 + $modelo))
    $r = Lanzar $yo @('-Revisar', $copia) 120
    Igual 'sale con 1' 1 $r.Codigo
    Comprueba 'encuentra el correo' ($r.Texto -match 'src/notas\.txt:2:correo') $r.Texto
    Comprueba 'encuentra la ruta de Linux' ($r.Texto -match 'src/notas\.txt:4:ruta de usuario') $r.Texto
    Comprueba 'encuentra la ruta de Windows' ($r.Texto -match 'src/notas\.txt:5:ruta de usuario') $r.Texto
    Comprueba 'encuentra el id de modelo' ($r.Texto -match 'src/notas\.txt:6:id de modelo') $r.Texto
    Comprueba 'no marca noreply, example.invalid ni la direccion ssh' ($r.Texto -notmatch 'permitidos\.txt') $r.Texto
    Comprueba 'salta el binario' ($r.Texto -notmatch 'binario\.bin') $r.Texto
    Comprueba 'no escribe el texto encontrado' ($r.Texto -notmatch 'empresa-ficticia' -and $r.Texto -notmatch 'persona') $r.Texto
    Comprueba 'cuenta 4 hallazgos' ($r.Texto -match 'HALLAZGOS: 4') $r.Texto
  }

  'PRI-04 un patron propio plantado sale como fichero:linea:patron #1 sin el texto' = {
    $esc = Nuevo-Escenario
    $copia = Nuevo-Juguete $esc 'copia'
    Escribe $copia '.git/info/privado-patrones.txt' "zq9xk[a-z]+w`nnada-que-coincida-xyz`n"
    Escribe $copia 'src/notas.txt' "uno`ndos`nel secreto es Zq9XkabcW de verdad`n"
    $r = Lanzar $yo @('-Revisar', $copia) 120
    Igual 'sale con 1' 1 $r.Codigo
    Comprueba 'escribe fichero:linea:patron #1' ($r.Texto -match 'src/notas\.txt:3:patron #1') $r.Texto
    Comprueba 'no escribe el texto encontrado' ($r.Texto -notmatch 'Zq9Xk') $r.Texto
    Comprueba 'el patron #2 no sale' ($r.Texto -notmatch 'patron #2') $r.Texto
    Comprueba 'ya no dice SIN MEDIR' ($r.Texto -notmatch 'SIN MEDIR') $r.Texto
    Comprueba 'cuenta 1 hallazgo' ($r.Texto -match 'HALLAZGOS: 1') $r.Texto
  }

  'PRI-05 una ruta de usuario al final de la linea, de macOS, con barras de Windows, escapada o con la unidad en minuscula se encuentra' = {
    $esc = Nuevo-Escenario
    $copia = Nuevo-Juguete $esc 'copia'
    $linux = '/ho' + 'me/' + 'persona'
    $mac = '/Us' + 'ers/' + 'persona/proyecto'
    $winBarras = 'C:/Us' + 'ers/' + 'persona/x'
    $winEscapada = 'C:\\Us' + 'ers\\' + 'persona\\x'
    $winMinuscula = 'd:\Us' + 'ers\' + 'persona'
    $texto = @('uno', ('al final ' + $linux), ('mac ' + $mac), ('barras ' + $winBarras), ('json "' + $winEscapada + '"'), ('minuscula ' + $winMinuscula), 'siete') -join "`n"
    Escribe $copia 'src/rutas.txt' ($texto + "`n")
    $r = Lanzar $yo @('-Revisar', $copia) 120
    Igual 'sale con 1' 1 $r.Codigo
    Comprueba 'encuentra la ruta de Linux al final de la linea' ($r.Texto -match 'src/rutas\.txt:2:ruta de usuario') $r.Texto
    Comprueba 'encuentra la ruta de macOS' ($r.Texto -match 'src/rutas\.txt:3:ruta de usuario') $r.Texto
    Comprueba 'encuentra la ruta de Windows con barras' ($r.Texto -match 'src/rutas\.txt:4:ruta de usuario') $r.Texto
    Comprueba 'encuentra la ruta de Windows escapada' ($r.Texto -match 'src/rutas\.txt:5:ruta de usuario') $r.Texto
    Comprueba 'encuentra la ruta de Windows con la unidad en minuscula' ($r.Texto -match 'src/rutas\.txt:6:ruta de usuario') $r.Texto
    Comprueba 'no escribe el nombre de usuario' ($r.Texto -notmatch 'persona') $r.Texto
  }

  'PRI-06 solo git@github.com queda exento; otro usuario git@ de un servidor propio es un correo' = {
    $esc = Nuevo-Escenario
    $copia = Nuevo-Juguete $esc 'copia'
    $texto = @('git@github.com:dueno/proyecto.git', ('git@' + 'git.empresa-ficticia.com:equipo/proyecto.git')) -join "`n"
    Escribe $copia 'src/remotos.txt' ($texto + "`n")
    $r = Lanzar $yo @('-Revisar', $copia) 120
    Igual 'sale con 1' 1 $r.Codigo
    Comprueba 'no marca git@github.com' ($r.Texto -notmatch 'remotos\.txt:1:') $r.Texto
    Comprueba 'marca el servidor propio' ($r.Texto -match 'src/remotos\.txt:2:correo') $r.Texto
  }

  'PRI-07 un fichero UTF-16 con BOM se lee: un correo y un patron propio dentro se encuentran' = {
    $esc = Nuevo-Escenario
    $copia = Nuevo-Juguete $esc 'copia'
    Escribe $copia '.git/info/privado-patrones.txt' "zq9xk[a-z]+w`n"
    $correo = 'alguien' + '@' + 'empresa-ficticia.com'
    $texto = "uno`r`ncontacto " + $correo + "`r`nel secreto es Zq9XkabcW`r`n"
    foreach ($par in @(@('utf16le.txt', [System.Text.Encoding]::Unicode), @('utf16be.txt', [System.Text.Encoding]::BigEndianUnicode))) {
      $bytes = @($par[1].GetPreamble()) + @($par[1].GetBytes($texto))
      [System.IO.File]::WriteAllBytes((Join-Ruta $copia ('src/' + $par[0])), [byte[]]$bytes)
    }
    $r = Lanzar $yo @('-Revisar', $copia) 120
    Igual 'sale con 1' 1 $r.Codigo
    foreach ($nombre in @('utf16le.txt', 'utf16be.txt')) {
      Comprueba ('encuentra el correo en ' + $nombre) ($r.Texto -match ('src/' + [regex]::Escape($nombre) + ':2:correo')) $r.Texto
      Comprueba ('encuentra el patron propio en ' + $nombre) ($r.Texto -match ('src/' + [regex]::Escape($nombre) + ':3:patron #1')) $r.Texto
    }
    Comprueba 'no escribe el texto encontrado' ($r.Texto -notmatch 'empresa-ficticia' -and $r.Texto -notmatch 'Zq9Xk') $r.Texto
  }

  'PRI-08 un patron propio o un correo en el NOMBRE de un fichero se encuentra, con el nombre enmascarado' = {
    $esc = Nuevo-Escenario
    $copia = Nuevo-Juguete $esc 'copia'
    Escribe $copia '.git/info/privado-patrones.txt' "zq9xk[a-z]+w`n"
    Escribe $copia 'src/zq9xkabcw-notas.txt' "contenido limpio`n"
    $correo = 'alguien' + '@' + 'empresa-ficticia.com'
    Escribe $copia ('docs/' + $correo + '.txt') "contenido limpio`n"
    Escribe $copia 'src/limpio.txt' "contenido limpio`n"
    $r = Lanzar $yo @('-Revisar', $copia) 120
    Igual 'sale con 1' 1 $r.Codigo
    Comprueba 'marca el nombre con el patron propio' ($r.Texto -match 'src/\*-notas\.txt:0:.*patron #1') $r.Texto
    Comprueba 'marca el correo del nombre' ($r.Texto -match 'docs/\*[^:]*:0:.*correo') $r.Texto
    Comprueba 'no marca el fichero limpio' ($r.Texto -notmatch 'limpio\.txt') $r.Texto
    Comprueba 'no escribe el nombre privado' ($r.Texto -notmatch 'Zq9Xk|zq9xk' -and $r.Texto -notmatch 'empresa-ficticia') $r.Texto
    Comprueba 'cuenta 2 hallazgos' ($r.Texto -match 'HALLAZGOS: 2') $r.Texto
  }

  'PRI-09 en guias/modelos-copilot.html un id de modelo que no esta en la lista cerrada se encuentra, y los de la lista no se marcan' = {
    $esc = Nuevo-Escenario
    $copia = Nuevo-Juguete $esc 'copia'
    $guia = Lee $script:KitRaiz 'guias/modelos-copilot.html'
    $lista = @($script:ModelosCerrados | ForEach-Object { Get-NombreModelo $_ })
    Igual 'la lista cerrada tiene 10 modelos' 10 $lista.Count
    $ajeno = 'gem' + 'ini-' + 'x1'
    $antes = $guia.TrimEnd() + "`n<p>" + ($lista -join ', ') + "</p>`n"
    $numLinea = @($antes -split "`n").Count
    Escribe $copia 'guias/modelos-copilot.html' ($antes + '<p>uso ' + $ajeno + "</p>`n")
    $r = Lanzar $yo @('-Revisar', $copia) 120
    Igual 'sale con 1' 1 $r.Codigo
    Comprueba 'encuentra el id que no es de la lista' ($r.Texto -match ('guias/modelos-copilot\.html:' + $numLinea + ':id de modelo')) $r.Texto
    Comprueba 'no marca ningun nombre de la lista (la guia copiada y la linea con los diez)' ($r.Texto -match 'HALLAZGOS: 1') $r.Texto
    Comprueba 'no escribe el texto encontrado' ($r.Texto -notmatch 'x1') $r.Texto
  }

  'PRI-10 en la misma copia un correo y una ruta de usuario plantados se encuentran: la excepcion solo cubre los ids de la lista' = {
    $esc = Nuevo-Escenario
    $copia = Nuevo-Juguete $esc 'copia'
    $guia = Lee $script:KitRaiz 'guias/modelos-copilot.html'
    $correo = 'alguien' + '@' + 'empresa-ficticia.com'
    $ruta = '/ho' + 'me/' + 'persona/proyecto'
    $antes = $guia.TrimEnd() + "`n"
    $numLinea = @($antes -split "`n").Count
    Escribe $copia 'guias/modelos-copilot.html' ($antes + '<p>escribe a ' + $correo + "</p>`n<p>mira " + $ruta + "</p>`n")
    $r = Lanzar $yo @('-Revisar', $copia) 120
    Igual 'sale con 1' 1 $r.Codigo
    Comprueba 'encuentra el correo' ($r.Texto -match ('guias/modelos-copilot\.html:' + $numLinea + ':correo')) $r.Texto
    Comprueba 'encuentra la ruta de usuario' ($r.Texto -match ('guias/modelos-copilot\.html:' + ($numLinea + 1) + ':ruta de usuario')) $r.Texto
    Comprueba 'cuenta 2 hallazgos' ($r.Texto -match 'HALLAZGOS: 2') $r.Texto
    Comprueba 'no escribe el texto encontrado' ($r.Texto -notmatch 'empresa-ficticia' -and $r.Texto -notmatch 'persona') $r.Texto
  }

  'PRI-11 en cualquier otro fichero un nombre de la lista cerrada se sigue marcando' = {
    $esc = Nuevo-Escenario
    $copia = Nuevo-Juguete $esc 'copia'
    $lista = @($script:ModelosCerrados | ForEach-Object { Get-NombreModelo $_ })
    $texto = ($lista -join "`n") + "`n"
    Escribe $copia 'src/otro.txt' $texto
    Escribe $copia 'guias/otra.html' $texto
    $regex = @($script:Fijas | Where-Object { $_.Que -eq 'id de modelo' })[0].Regex
    $esperadas = @()
    for ($i = 0; $i -lt $lista.Count; $i++) { if ([regex]::IsMatch($lista[$i], $regex, [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)) { $esperadas += ($i + 1) } }
    Comprueba 'al menos los tres GPT tienen forma de id de modelo' ($esperadas.Count -ge 3) ($esperadas -join ',')
    $r = Lanzar $yo @('-Revisar', $copia) 120
    Igual 'sale con 1' 1 $r.Codigo
    foreach ($n in $esperadas) {
      Comprueba ('marca la linea ' + $n + ' de src/otro.txt') ($r.Texto -match ('src/otro\.txt:' + $n + ':id de modelo')) $r.Texto
      Comprueba ('marca la linea ' + $n + ' de guias/otra.html') ($r.Texto -match ('guias/otra\.html:' + $n + ':id de modelo')) $r.Texto
    }
    Comprueba 'cuenta solo esos hallazgos' ($r.Texto -match ('HALLAZGOS: ' + (2 * $esperadas.Count) + '\b')) $r.Texto
  }
}

Invoke-Banco $casos
