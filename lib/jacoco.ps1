# jacoco.ps1 - Lee los informes de cobertura de JaCoCo (target/site/jacoco/jacoco.csv) de un repo (contrato 5.8). Solo ASCII.
# Suma todos los CSV por el nombre de sus columnas LINE_* y BRANCH_*, y dice si estan viejos frente a src/main.

# La hora UTC del fichero mas reciente de git (rastreado o nuevo y no ignorado) cuya ruta lleva el prefijo, por ejemplo 'src/main'
# o 'src', en la raiz del repo o en un modulo. Sin ninguno, [DateTime]::MinValue. Lo usan cobertura y tests de antes-del-push.
function Get-UltimoCambioSrc([string]$Repo, [string]$Prefijo) {
  $raiz = Get-RaizRepo -Repo $Repo
  $r = Invoke-Git -Repo $raiz -Argumentos @('ls-files', '-co', '--exclude-standard', '-z')
  if ($r.Codigo -ne 0) { New-ErrorKit -Codigo 3 -Mensaje ('git no pudo listar los ficheros de ' + $raiz + ': ' + $r.Errores.Trim()) }
  $patron = '(^|/)' + [regex]::Escape($Prefijo) + '/'
  $ultimo = [DateTime]::MinValue
  foreach ($ruta in @($r.Salida -split [string][char]0)) {
    if ($ruta -eq '' -or $ruta -cnotmatch $patron) { continue }
    $abs = Join-Ruta $raiz $ruta
    if (-not (Test-Path -LiteralPath $abs -PathType Leaf)) { continue }
    $hora = [System.IO.File]::GetLastWriteTimeUtc($abs)
    if ($hora -gt $ultimo) { $ultimo = $hora }
  }
  return $ultimo
}

# Los jacoco.csv de un repo: target/site/jacoco/jacoco.csv de cada modulo, hasta 6 niveles. Salta .git, node_modules y la carpeta de trabajo.
function Find-CsvJacoco([string]$Carpeta, [int]$Nivel, [string]$Trabajo) {
  $hallazgos = @()
  $modo = [System.StringComparison]::Ordinal
  if (Test-EsWindows) { $modo = [System.StringComparison]::OrdinalIgnoreCase }
  foreach ($d in @([System.IO.Directory]::GetDirectories($Carpeta))) {
    $nombre = [System.IO.Path]::GetFileName($d)
    if ($nombre -ceq '.git' -or $nombre -ceq 'node_modules') { continue }
    if ($Trabajo -ne '' -and [string]::Equals($d.TrimEnd('/', '\'), $Trabajo, $modo)) { continue }
    if ($nombre -ceq 'target') {
      $csv = Join-Path (Join-Path (Join-Path $d 'site') 'jacoco') 'jacoco.csv'
      if (Test-Path -LiteralPath $csv -PathType Leaf) { $hallazgos += $csv }
      continue
    }
    if ($Nivel -lt 6) { $hallazgos += @(Find-CsvJacoco -Carpeta $d -Nivel ($Nivel + 1) -Trabajo $Trabajo) }
  }
  return $hallazgos
}

# El numero de un campo del CSV, o $null si falta o no es un entero.
function Get-CampoCsv([string[]]$Columnas, [int]$Indice) {
  $n = [long]0
  if ($Indice -lt 0 -or $Indice -ge @($Columnas).Count) { return $null }
  if ([long]::TryParse($Columnas[$Indice].Trim(), [System.Globalization.NumberStyles]::Integer, [System.Globalization.CultureInfo]::InvariantCulture, [ref]$n)) { return $n }
  return $null
}

# El indice de una columna por su nombre (sin distinguir mayusculas), o -1.
function Get-IndiceColumna([string[]]$Cabecera, [string]$Nombre) {
  for ($i = 0; $i -lt @($Cabecera).Count; $i++) { if ($Cabecera[$i].Trim() -ieq $Nombre) { return $i } }
  return -1
}

# El porcentaje de cubiertas sobre el total. Con total 0 es 100.
function Get-Porcentaje([long]$Cubiertas, [long]$Perdidas) {
  $total = $Cubiertas + $Perdidas
  if ($total -eq 0) { return [double]100 }
  return ([double]100 * $Cubiertas / $total)
}

# Suma los jacoco.csv del repo: { Presente; SinDatos; Viejo; LineasCubiertas; LineasPerdidas; RamasCubiertas; RamasPerdidas; PorcLineas; PorcRamas }.
# Un CSV sin las columnas LINE_* y BRANCH_* se salta. Una fila cuyas cuatro cifras no son numeros no suma (no cuenta como ceros), y un CSV
# sin ninguna fila con numeros se salta. Si todo lo leido suma 0 lineas, no hay medida: Presente es falso y SinDatos es cierto
# (hay informe, pero no mide nada). Es viejo si el CSV mas antiguo es anterior al ultimo cambio en src/main: entonces las cuentas valen 0.
# Sin ningun CSV valido, Presente es falso y SinDatos tambien.
function Read-Jacoco([string]$Repo) {
  $raiz = Get-RutaAbsoluta $Repo
  $trabajo = ''
  $cfg = Get-ConfigActiva
  if ($cfg.DirTrabajo -ne '') { $trabajo = (Get-RutaAbsoluta $cfg.DirTrabajo).TrimEnd('/', '\') }
  $lc = [long]0; $lp = [long]0; $rc = [long]0; $rp = [long]0
  $validos = @()
  $hayInforme = $false
  foreach ($csv in @(Find-CsvJacoco -Carpeta $raiz -Nivel 1 -Trabajo $trabajo)) {
    $lineas = @((Read-TextoFichero -Ruta $csv) -split '\r?\n' | Where-Object { $_.Trim() -ne '' })
    if ($lineas.Count -eq 0) { $hayInforme = $true; continue }
    $cabecera = @($lineas[0] -split ',')
    $iLp = Get-IndiceColumna $cabecera 'LINE_MISSED'
    $iLc = Get-IndiceColumna $cabecera 'LINE_COVERED'
    $iRp = Get-IndiceColumna $cabecera 'BRANCH_MISSED'
    $iRc = Get-IndiceColumna $cabecera 'BRANCH_COVERED'
    if ($iLp -lt 0 -or $iLc -lt 0 -or $iRp -lt 0 -or $iRc -lt 0) { continue }
    $hayInforme = $true
    $filas = 0
    for ($i = 1; $i -lt $lineas.Count; $i++) {
      $c = @($lineas[$i] -split ',')
      $filaLp = Get-CampoCsv $c $iLp
      $filaLc = Get-CampoCsv $c $iLc
      $filaRp = Get-CampoCsv $c $iRp
      $filaRc = Get-CampoCsv $c $iRc
      if ($null -eq $filaLp -or $null -eq $filaLc -or $null -eq $filaRp -or $null -eq $filaRc) { continue }
      $filas++
      $lp += $filaLp
      $lc += $filaLc
      $rp += $filaRp
      $rc += $filaRc
    }
    if ($filas -gt 0) { $validos += $csv }
  }
  if ($validos.Count -eq 0 -or ($lc + $lp) -eq 0) {
    return [pscustomobject]@{ Presente = $false; SinDatos = $hayInforme; Viejo = $false; LineasCubiertas = 0; LineasPerdidas = 0; RamasCubiertas = 0; RamasPerdidas = 0; PorcLineas = [double]0; PorcRamas = [double]0 }
  }
  $masAntiguo = [DateTime]::MaxValue
  foreach ($csv in $validos) {
    $hora = [System.IO.File]::GetLastWriteTimeUtc($csv)
    if ($hora -lt $masAntiguo) { $masAntiguo = $hora }
  }
  $ultimoMain = Get-UltimoCambioSrc -Repo $raiz -Prefijo 'src/main'
  if ($ultimoMain -ne [DateTime]::MinValue -and $masAntiguo -lt $ultimoMain) {
    return [pscustomobject]@{ Presente = $true; SinDatos = $false; Viejo = $true; LineasCubiertas = 0; LineasPerdidas = 0; RamasCubiertas = 0; RamasPerdidas = 0; PorcLineas = [double]0; PorcRamas = [double]0 }
  }
  return [pscustomobject]@{
    Presente = $true; SinDatos = $false; Viejo = $false
    LineasCubiertas = $lc; LineasPerdidas = $lp; RamasCubiertas = $rc; RamasPerdidas = $rp
    PorcLineas = (Get-Porcentaje $lc $lp); PorcRamas = (Get-Porcentaje $rc $rp)
  }
}
