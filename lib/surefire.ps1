# surefire.ps1 - Leer los informes de Surefire y Failsafe y sacar las lineas clave de un resultado de Maven. Solo ASCII.

# Quita de una linea la ruta del repo (con / o con \), para que quede relativa.
function ConvertTo-LineaRelativa([string]$Linea, [string]$Repo) {
  $raiz = (Get-RutaAbsoluta $Repo).TrimEnd('/', '\')
  $adelante = $raiz.Replace('\', '/')
  $modo = [System.StringComparison]::Ordinal
  if (Test-EsWindows) { $modo = [System.StringComparison]::OrdinalIgnoreCase }
  foreach ($prefijo in @(('/' + $adelante + '/'), ($adelante + '/'), ($raiz + '/'), ($raiz + '\'))) {
    $linea2 = $Linea
    $i = $linea2.IndexOf($prefijo, $modo)
    while ($i -ge 0) {
      $linea2 = $linea2.Remove($i, $prefijo.Length)
      $i = $linea2.IndexOf($prefijo, $modo)
    }
    $Linea = $linea2
  }
  return $Linea
}

# Las carpetas target/surefire-reports y target/failsafe-reports de un repo, hasta 6 niveles.
# Salta .git, node_modules y la carpeta de trabajo. No baja dentro de target ni sigue enlaces simbolicos a carpetas.
# Una carpeta que no se puede listar se apunta en -Ilegibles (si se da) y se sigue.
function Find-CarpetasInforme([string]$Carpeta, [int]$Nivel, [string]$Trabajo, $Ilegibles = $null) {
  $hallazgos = @()
  $modo = [System.StringComparison]::Ordinal
  if (Test-EsWindows) { $modo = [System.StringComparison]::OrdinalIgnoreCase }
  $estoyEnTarget = ([System.IO.Path]::GetFileName($Carpeta) -ceq 'target')
  $hijas = @()
  try { $hijas = @([System.IO.Directory]::GetDirectories($Carpeta)) }
  catch {
    if ($null -ne $Ilegibles) { [void]$Ilegibles.Add($Carpeta) }
    return $hallazgos
  }
  foreach ($d in $hijas) {
    $nombre = [System.IO.Path]::GetFileName($d)
    if ($nombre -ceq '.git' -or $nombre -ceq 'node_modules') { continue }
    if ($Trabajo -ne '' -and [string]::Equals($d.TrimEnd('/', '\'), $Trabajo, $modo)) { continue }
    $esEnlace = $false
    try { $esEnlace = (([System.IO.File]::GetAttributes($d) -band [System.IO.FileAttributes]::ReparsePoint) -ne 0) } catch { $esEnlace = $true }
    if ($esEnlace) { continue }
    if ($estoyEnTarget) {
      if ($nombre -ceq 'surefire-reports' -or $nombre -ceq 'failsafe-reports') { $hallazgos += $d }
      continue
    }
    if ($Nivel -lt 6) { $hallazgos += @(Find-CarpetasInforme -Carpeta $d -Nivel ($Nivel + 1) -Trabajo $Trabajo -Ilegibles $Ilegibles) }
  }
  return $hallazgos
}

# Los casos y las suites de un fichero TEST-*.xml: { Casos; Suites }. Cada suite da su nombre y sus atributos errors y failures
# (0 si faltan): un @BeforeAll o un @AfterAll que falla sube esos numeros sin dejar un caso rojo.
# Lanza una excepcion si el XML no se puede leer (sin DTD y sin resolutor externo).
function Read-CasosXml([string]$Ruta) {
  $ajustes = New-Object System.Xml.XmlReaderSettings
  $ajustes.DtdProcessing = [System.Xml.DtdProcessing]::Prohibit
  $ajustes.XmlResolver = $null
  $flujo = [System.IO.File]::OpenRead($Ruta)
  try {
    $lector = [System.Xml.XmlReader]::Create($flujo, $ajustes)
    try {
      $doc = New-Object System.Xml.XmlDocument
      $doc.XmlResolver = $null
      $doc.Load($lector)
    }
    finally { $lector.Dispose() }
  }
  finally { $flujo.Dispose() }
  $casos = @()
  foreach ($nodo in @($doc.SelectNodes('//testcase'))) {
    $estado = 'pasa'
    $mensaje = ''
    $traza = ''
    $rojo = $nodo.SelectSingleNode('failure')
    if ($null -ne $rojo) { $estado = 'falla' }
    else {
      $rojo = $nodo.SelectSingleNode('error')
      if ($null -ne $rojo) { $estado = 'error' }
      elseif ($null -ne $nodo.SelectSingleNode('skipped')) { $estado = 'saltado' }
    }
    if ($null -ne $rojo) {
      $mensaje = [string]$rojo.GetAttribute('message')
      $texto = ([string]$rojo.InnerText).Trim()
      $lineas = @(($texto -split "`r?`n") | Select-Object -First 20 | ForEach-Object { $_.TrimEnd() })
      $traza = $lineas -join "`n"
      if ($mensaje -eq '' -and $lineas.Count -gt 0) { $mensaje = $lineas[0] }
    }
    $clase = [string]$nodo.GetAttribute('classname')
    if ($clase -eq '') { $clase = [string]$doc.DocumentElement.GetAttribute('name') }
    $casos += [pscustomobject]@{ Clase = $clase; Nombre = [string]$nodo.GetAttribute('name'); Estado = $estado; Mensaje = $mensaje; Traza = $traza }
  }
  $suites = @()
  foreach ($nodo in @($doc.SelectNodes('//testsuite'))) {
    $errores = 0
    $fallos = 0
    [void][int]::TryParse([string]$nodo.GetAttribute('errors'), [ref]$errores)
    [void][int]::TryParse([string]$nodo.GetAttribute('failures'), [ref]$fallos)
    $suites += [pscustomobject]@{ Clase = [string]$nodo.GetAttribute('name'); Errores = $errores; Fallos = $fallos }
  }
  return [pscustomobject]@{ Casos = @($casos); Suites = @($suites) }
}

# Lee los informes de Surefire y Failsafe del repo: { Total; Ejecutados; Fallos; Errores; Saltados; Casos; Suites; Ilegibles }.
# Suites son las de Read-CasosXml ({ Clase; Errores; Fallos }), de todos los informes leidos.
# Con -Desde (UTC), solo cuentan los ficheros escritos desde 2 s antes de esa hora.
function Read-Surefire([string]$Repo, [DateTime]$Desde = [DateTime]::MinValue) {
  $raiz = Get-RutaAbsoluta $Repo
  $trabajo = ''
  $cfg = Get-ConfigActiva
  if ($cfg.DirTrabajo -ne '') { $trabajo = (Get-RutaAbsoluta $cfg.DirTrabajo).TrimEnd('/', '\') }
  $corte = [DateTime]::MinValue
  if ($Desde -ne [DateTime]::MinValue) { $corte = $Desde.ToUniversalTime().AddSeconds(-2) }
  $casos = @()
  $suites = @()
  $ilegibles = @()
  $carpetasCerradas = New-Object System.Collections.ArrayList
  $carpetas = @(Find-CarpetasInforme -Carpeta $raiz -Nivel 1 -Trabajo $trabajo -Ilegibles $carpetasCerradas)
  foreach ($cerrada in $carpetasCerradas) { $ilegibles += ((ConvertTo-LineaRelativa $cerrada $raiz) + '/') }
  foreach ($carpeta in $carpetas) {
    $ficheros = @()
    try { $ficheros = @([System.IO.Directory]::GetFiles($carpeta, 'TEST-*.xml')) }
    catch { $ilegibles += ((ConvertTo-LineaRelativa $carpeta $raiz) + '/'); continue }
    foreach ($fichero in $ficheros) {
      if ($corte -ne [DateTime]::MinValue -and [System.IO.File]::GetLastWriteTimeUtc($fichero) -lt $corte) { continue }
      try {
        $leido = Read-CasosXml -Ruta $fichero
        $casos += @($leido.Casos)
        $suites += @($leido.Suites)
      }
      catch { $ilegibles += (ConvertTo-LineaRelativa $fichero $raiz) }
    }
  }
  $fallos = @($casos | Where-Object { $_.Estado -eq 'falla' }).Count
  $errores = @($casos | Where-Object { $_.Estado -eq 'error' }).Count
  $saltados = @($casos | Where-Object { $_.Estado -eq 'saltado' }).Count
  return [pscustomobject]@{
    Total = @($casos).Count
    Ejecutados = @($casos).Count - $saltados
    Fallos = $fallos
    Errores = $errores
    Saltados = $saltados
    Casos = @($casos)
    Suites = @($suites)
    Ilegibles = @($ilegibles)
  }
}

# Las lineas que explican un resultado de Maven, como mucho -Max, con las rutas relativas al repo.
function Get-LineasClave($Resultado, [string]$Repo, [int]$Max = 40) {
  $lineas = @()
  $texto = [string]$Resultado.Texto
  if ($Resultado.Estado -eq 'TIEMPO') {
    $lineas += ('Maven no termino en ' + (Format-Num (Get-ConfigActiva).MinutosMaven) + ' min')
  }
  elseif ($Resultado.Estado -eq 'NO_COMPILA') {
    $todas = @($texto -split "`r?`n")
    for ($i = 0; $i -lt $todas.Count; $i++) {
      if ($todas[$i] -notmatch '^\[ERROR\]\s.*\.java:\[\d+,\d+\]') { continue }
      $lineas += (ConvertTo-LineaRelativa $todas[$i].TrimEnd() $Repo)
      $j = $i + 1
      while ($j -lt $todas.Count -and $todas[$j] -match '^\[ERROR\]\s+(symbol|location):') {
        $lineas += (ConvertTo-LineaRelativa $todas[$j].TrimEnd() $Repo)
        $j++
      }
      $i = $j - 1
    }
  }
  elseif ($Resultado.Estado -eq 'FALLA') {
    $ajenos = @('org.junit', 'junit.', 'org.opentest4j', 'java.', 'jdk.', 'sun.', 'org.apache.maven', 'org.assertj', 'org.mockito', 'org.springframework.test')
    foreach ($c in @($Resultado.Informe.Casos | Where-Object { $_.Estado -eq 'falla' -or $_.Estado -eq 'error' })) {
      $primera = ''
      $partes = @(([string]$c.Mensaje -split "`r?`n") | Where-Object { $_.Trim() -ne '' })
      if ($partes.Count -gt 0) { $primera = $partes[0].Trim() }
      if ($primera.Length -gt 300) { $primera = $primera.Substring(0, 300) }
      $lineas += (ConvertTo-LineaRelativa ($c.Clase + '#' + $c.Nombre + ': ' + $primera) $Repo)
      $marcos = 0
      foreach ($t in @(([string]$c.Traza -split "`r?`n"))) {
        if ($marcos -ge 3) { break }
        $m = [regex]::Match($t, '^\s*at\s+(\S.*)$')
        if (-not $m.Success) { continue }
        $cuerpo = $m.Groups[1].Value.Trim()
        $ajeno = $false
        foreach ($p in $ajenos) { if ($cuerpo.StartsWith($p, [System.StringComparison]::Ordinal)) { $ajeno = $true } }
        if ($ajeno) { continue }
        $lineas += (ConvertTo-LineaRelativa ('at ' + $cuerpo) $Repo)
        $marcos++
      }
    }
  }
  elseif ($Resultado.Estado -eq 'FALLO_BUILD') {
    $lineas += ('categoria: ' + $Resultado.Categoria)
    $errores = @(($texto -split "`r?`n") | Where-Object { $_ -match '^\[ERROR\]' } | Select-Object -First 10 | ForEach-Object { ConvertTo-LineaRelativa $_.TrimEnd() $Repo })
    if ($errores.Count -eq 0) { $errores = @(($texto -split "`r?`n") | Where-Object { $_.Trim() -ne '' } | Select-Object -Last 5 | ForEach-Object { ConvertTo-LineaRelativa $_.TrimEnd() $Repo }) }
    $lineas += $errores
  }
  return @($lineas | Select-Object -First $Max)
}
