# comun-pruebas.ps1 - El banco de pruebas del kit. Cada tests/probar-*.ps1 lo carga con
# '. (Join-Path $PSScriptRoot 'comun-pruebas.ps1')' despues de su bloque param, que define $Dir, $Solo y $Conservar.
# Un banco define sus casos en una hashtable ordenada (el nombre de cada caso empieza por su ID) y termina con
# 'Invoke-Banco $casos "<fichero>"'. Dentro de un caso, Comprueba e Igual apuntan los fallos y no cortan el caso.
# Solo ASCII.
$ErrorActionPreference = 'Stop'
. (Join-Path (Join-Path (Split-Path -Parent $PSScriptRoot) 'lib') 'comun.ps1')

$script:DirPruebas = $PSScriptRoot
$script:Pasan = 0
$script:Fallan = 0
$script:Omitidas = 0
$script:FallosCaso = @()
$script:NumEscenario = 0

# La carpeta de la tanda: si -Dir ya existe, una subcarpeta nueva dentro. Al acabar solo se borra esa carpeta, nunca lo que ya habia.
$Dir = New-DirPruebas $Dir

# ============================== UTILIDADES ==============================
function Escribe([string]$Raiz, [string]$Rel, [string]$Texto) { Write-TextoUtf8 -Ruta (Join-Ruta $Raiz $Rel) -Texto $Texto }

function Lee([string]$Raiz, [string]$Rel) { return [System.IO.File]::ReadAllText((Join-Ruta $Raiz $Rel), (New-Object System.Text.UTF8Encoding($false))) }

# Apunta un fallo del caso en curso. No corta el caso: el banco los junta al final.
function Comprueba([string]$Que, [bool]$Ok, [string]$Detalle = '') {
  if ($Ok) { return }
  $texto = $Que
  if ($Detalle) { $texto = $Que + ': ' + $Detalle }
  $script:FallosCaso += $texto
}

function Igual([string]$Que, $Esperado, $Real) {
  Comprueba $Que ("$Esperado" -ceq "$Real") "esperaba '$Esperado' y hay '$Real'"
}

# Un caso que solo vale en Windows lo llama el primero: fuera de Windows se omite.
function Omitir-SiNoWindows { if (-not (Test-EsWindows)) { throw 'OMITIR-CASO' } }

# Un caso que necesita quitar el permiso de lectura a un fichero o a una carpeta: en Windows y como root no se puede, y se omite.
function Omitir-SiLeeTodo {
  if ((Test-EsWindows) -or [System.Environment]::UserName -ceq 'root') { throw 'OMITIR-CASO:aqui no se puede quitar el permiso de lectura (Windows o root)' }
}

# Crea un enlace simbolico en $Ruta que apunta a $Destino. Si el sistema no deja crearlo (Windows sin permiso), el caso se omite.
function Nuevo-Enlace([string]$Ruta, [string]$Destino) {
  try { [void](New-Item -ItemType SymbolicLink -Path $Ruta -Value $Destino -ErrorAction Stop) }
  catch { throw 'OMITIR-CASO:aqui no se pueden crear enlaces simbolicos' }
}

# Es $Ruta un enlace (tambien roto o a una carpeta)? No lo sigue.
function Es-Enlace([string]$Ruta) {
  try { return (([int][System.IO.File]::GetAttributes($Ruta) -band [int][System.IO.FileAttributes]::ReparsePoint) -ne 0) }
  catch { return $false }
}

# Hay algo en $Ruta: fichero, carpeta o un enlace, aunque este roto?
function Hay-Entrada([string]$Ruta) {
  return ([System.IO.File]::Exists($Ruta) -or [System.IO.Directory]::Exists($Ruta) -or (Es-Enlace $Ruta))
}

# Lanza un script (o un programa) en otro proceso, con la misma PowerShell que corre las pruebas. Devuelve lo de Invoke-Proceso:
# Codigo, Salida, Errores, Texto (todo junto), Agotado y Segundos.
function Lanzar([string]$Ruta, [string[]]$A = @(), [double]$Segundos = 120, [string]$DirTrabajo = '') {
  return Invoke-Proceso -Exe $Ruta -Argumentos $A -Dir $DirTrabajo -Segundos $Segundos
}

# Los PID que ha apuntado un falso colgado (dormido.ps1) en <estado>/pids.txt.
function Get-PidsFalso($Esc) {
  $f = Join-Path $Esc.Estado 'pids.txt'
  if (-not (Test-Path -LiteralPath $f)) { return @() }
  return @([System.IO.File]::ReadAllLines($f) | Where-Object { $_ } | ForEach-Object { [int]$_ })
}

# Esta el proceso? Un zombi (estado Z en /proc/<pid>/stat) ya no corre: solo espera a su padre, y cuenta como muerto.
function Proceso-Vivo([int]$Num) {
  if (-not (Get-Process -Id $Num -ErrorAction SilentlyContinue)) { return $false }
  if (-not (Test-Path -LiteralPath "/proc/$Num/stat")) { return $true }
  try { return (([System.IO.File]::ReadAllText("/proc/$Num/stat") -replace '^.*\) ', '')[0] -ne 'Z') }
  catch { return $false }
}

# Espera hasta $Segundos a que mueran los procesos y devuelve los que siguen vivos.
function Espera-Muertos([int[]]$Pids, [double]$Segundos = 10) {
  $plazo = [DateTime]::UtcNow.AddSeconds($Segundos)
  do {
    $vivos = @($Pids | Where-Object { Proceso-Vivo $_ })
    if ($vivos.Count -eq 0) { break }
    Start-Sleep -Milliseconds 200
  } while ([DateTime]::UtcNow -lt $plazo)
  return $vivos
}

# ============================== TEXTOS ==============================
# Sin acentos y en minusculas, para comparar textos en castellano.
function Sin-Acentos([string]$Texto) {
  $d = $Texto.Normalize([System.Text.NormalizationForm]::FormD)
  $sb = New-Object System.Text.StringBuilder
  foreach ($c in $d.ToCharArray()) {
    if ([System.Globalization.CharUnicodeInfo]::GetUnicodeCategory($c) -ne [System.Globalization.UnicodeCategory]::NonSpacingMark) { [void]$sb.Append($c) }
  }
  return $sb.ToString().Normalize([System.Text.NormalizationForm]::FormC).ToLowerInvariant()
}

# Los -Parametros de los ejemplos de un texto que no existen en el param de su script. Un ejemplo es una linea de un bloque de codigo
# o un trozo entre comillas invertidas con '<script>.ps1' y despues sus argumentos. Devuelve textos 'script: -Parametro' o 'script: no existe'.
function Get-ParametrosInventados([string]$Texto, [string]$Kit) {
  $fragmentos = @()
  $dentro = $false
  foreach ($linea in @($Texto -split "`r?`n")) {
    if ($linea -match '^\s*```') { $dentro = -not $dentro; continue }
    if ($dentro) { $fragmentos += $linea }
    else { foreach ($m in [regex]::Matches($linea, '`([^`]+)`')) { $fragmentos += $m.Groups[1].Value } }
  }
  $malos = @()
  foreach ($f in $fragmentos) {
    $ocurrencias = @([regex]::Matches($f, '(?<![\w-])([A-Za-z][\w-]*)\.ps1\b'))
    for ($i = 0; $i -lt $ocurrencias.Count; $i++) {
      $m = $ocurrencias[$i]
      $fin = $f.Length
      if ($i + 1 -lt $ocurrencias.Count) { $fin = $ocurrencias[$i + 1].Index }
      $resto = $f.Substring($m.Index + $m.Length, $fin - $m.Index - $m.Length)
      $resto = [regex]::Replace($resto, '"[^"]*"|''[^'']*''', ' ')
      $nombres = @([regex]::Matches($resto, '(?<![\w-])-([A-Za-z][A-Za-z0-9]*)') | ForEach-Object { $_.Groups[1].Value })
      if ($nombres.Count -eq 0) { continue }
      $script = $null
      foreach ($rel in @(($m.Groups[1].Value + '.ps1'), ('tests/' + $m.Groups[1].Value + '.ps1'))) {
        $ruta = Join-Ruta $Kit $rel
        if (Test-Path -LiteralPath $ruta -PathType Leaf) { $script = $ruta; break }
      }
      if ($null -eq $script) { $malos += ($m.Groups[1].Value + '.ps1: no existe'); continue }
      $validos = @((Get-Command -Name $script).Parameters.Keys)
      foreach ($n in $nombres) {
        if ($validos -notcontains $n) { $malos += ($m.Groups[1].Value + '.ps1: -' + $n) }
      }
    }
  }
  return @($malos)
}

# ============================== ESCENARIOS ==============================
function ConvertTo-Psd1Valor($V) {
  if ($null -eq $V) { return '$null' }
  if ($V -is [bool]) { if ($V) { return '$true' } else { return '$false' } }
  if ($V -is [array]) { return '@(' + ((@($V) | ForEach-Object { ConvertTo-Psd1Valor $_ }) -join ', ') + ')' }
  if ($V -is [string]) { return "'" + ($V -replace "'", "''") + "'" }
  return ([System.Convert]::ToString($V, [System.Globalization.CultureInfo]::InvariantCulture))
}

function Write-Psd1([string]$Ruta, $Ajustes) {
  $lineas = @('@{')
  foreach ($k in $Ajustes.Keys) { $lineas += ('  ' + $k + ' = ' + (ConvertTo-Psd1Valor $Ajustes[$k])) }
  $lineas += '}'
  Write-TextoUtf8 -Ruta $Ruta -Texto (($lineas -join "`n") + "`n")
}

# Copia el kit en <Dir>/esc<n>/kit, escribe su config.local.psd1 con los falsos que existan, y pone JSKIT_CONFIG, FALSO_REGISTRO
# y FALSO_ESTADO. Deja los ajustes activos en este proceso. Devuelve {Raiz; Kit; Trabajo; Estado; Registro; Config; Ajustes}.
# -Config pisa o anade ajustes. -ConTests copia tambien tests/ (no copia nunca .git, .trabajo ni config.local.psd1).
function Nuevo-Escenario([hashtable]$Config = @{}, [switch]$ConTests) {
  $script:NumEscenario++
  $raiz = Join-Path $Dir ('esc' + $script:NumEscenario)
  $kit = Join-Path $raiz 'kit'
  $trabajo = Join-Path $raiz 'trabajo'
  $estado = Join-Path $raiz 'estado'
  foreach ($d in @($kit, $trabajo, $estado)) { [void](New-Item -ItemType Directory -Path $d -Force) }
  foreach ($item in Get-ChildItem -LiteralPath $script:KitRaiz -Force) {
    if (@('.git', '.trabajo', 'config.local.psd1') -contains $item.Name) { continue }
    if ($item.Name -eq 'tests' -and -not $ConTests) { continue }
    Copy-Item -LiteralPath $item.FullName -Destination $kit -Recurse -Force
  }
  $ajustes = [ordered]@{ Modelo = 'modelo-prueba'; ModeloFuerte = 'modelo-fuerte-prueba'; TopeCreditos = 10; MinutosCopilot = 1; MinutosMaven = 1; DirTrabajo = $trabajo }
  foreach ($par in @(@('MvnExe', 'mvn.ps1'), @('CopilotExe', 'copilot.ps1'), @('GhExe', 'gh.ps1'), @('JavaExe', 'java.ps1'))) {
    $f = Join-Path (Join-Path $script:DirPruebas 'falsos') $par[1]
    if (Test-Path -LiteralPath $f) { $ajustes[$par[0]] = $f }
  }
  foreach ($k in $Config.Keys) { $ajustes[$k] = $Config[$k] }
  $ruta = Join-Path $kit 'config.local.psd1'
  Write-Psd1 $ruta $ajustes
  foreach ($v in @(Get-ChildItem Env: | Where-Object { $_.Name -like 'FALSO_*' })) { Remove-Item -LiteralPath ('Env:' + $v.Name) }
  $env:JSKIT_CONFIG = $ruta
  $env:FALSO_REGISTRO = Join-Path $raiz 'registro.jsonl'
  $env:FALSO_ESTADO = $estado
  $esc = [pscustomobject]@{ Raiz = $raiz; Kit = $kit; Trabajo = $trabajo; Estado = $estado; Registro = $env:FALSO_REGISTRO; Config = $ruta; Ajustes = $ajustes }
  [void](Get-ConfigKit)
  return $esc
}

# Cambia ajustes del escenario: reescribe su config.local.psd1 y los vuelve a activar en este proceso.
function Actualiza-Config($Esc, [hashtable]$Cambios) {
  foreach ($k in $Cambios.Keys) { $Esc.Ajustes[$k] = $Cambios[$k] }
  Write-Psd1 $Esc.Config $Esc.Ajustes
  [void](Get-ConfigKit)
}

# Las llamadas que han registrado los falsos (una por linea de FALSO_REGISTRO), con -Programa solo las de ese programa.
function Lee-Registro($Esc, [string]$Programa = '') {
  if (-not (Test-Path -LiteralPath $Esc.Registro)) { return @() }
  $r = @([System.IO.File]::ReadAllLines($Esc.Registro) | Where-Object { $_ } | ForEach-Object { $_ | ConvertFrom-Json })
  if ($Programa) { $r = @($r | Where-Object { $_.programa -eq $Programa }) }
  return $r
}

# Un repo de juguete nuevo dentro del escenario. Devuelve su ruta.
function Nuevo-Juguete($Esc, [string]$Nombre = 'repo', [int]$Java = 17) {
  $d = Join-Path $Esc.Raiz $Nombre
  New-RepoJuguete -Dir $d -Raiz $Esc.Raiz -Java $Java
  return $d
}

# Una carpeta que git no toma por repo: su .git es un fichero que apunta a un gitdir que no existe. Git no sigue buscando hacia arriba.
function Nuevo-SinRepo($Esc, [string]$Nombre = 'sin-repo') {
  $d = Join-Ruta $Esc.Raiz $Nombre
  [void](New-Item -ItemType Directory -Path $d -Force)
  Escribe $d '.git' ('gitdir: ' + (Join-Ruta $Esc.Raiz 'no-hay-gitdir').Replace('\', '/') + "`n")
  return $d
}

# Pone en el juguete el arreglo bueno de Calculadora.java (sin commit).
function Arregla-Juguete([string]$Repo) {
  $rel = 'src/main/java/com/ejemplo/Calculadora.java'
  Escribe $Repo $rel ((Lee $Repo $rel).Replace('return a - b;', 'return a + b;'))
}

# ================================ LANZADOR ================================
# Corre los casos de $Casos (nombre -> bloque), cuenta y sale con 0 o con 1. Un caso es bueno si no apunta ningun fallo y no
# lanza ninguna excepcion. Entre caso y caso borra los FALSO_* y JSKIT_CONFIG del entorno y los ajustes activos.
function Invoke-Banco($Casos, [string]$Fichero = '') {
  if ($Fichero -eq '') { $Fichero = [System.IO.Path]::GetFileName((Get-PSCallStack)[1].ScriptName) }
  Write-Host ('Banco: ' + $Fichero)
  Write-Host ('Carpeta de pruebas: ' + $Dir)
  foreach ($nombre in $Casos.Keys) {
    if ($Solo -and $nombre -notlike ('*' + $Solo + '*')) { continue }
    foreach ($v in @(Get-ChildItem Env: | Where-Object { $_.Name -like 'FALSO_*' })) { Remove-Item -LiteralPath ('Env:' + $v.Name) }
    [Environment]::SetEnvironmentVariable('JSKIT_CONFIG', $null)
    $script:ConfigActiva = $null
    $script:FallosCaso = @()
    $omitido = $false
    $motivo = 'solo Windows'
    try { & $Casos[$nombre] }
    catch {
      if ($_.Exception.Message -cmatch '^OMITIR-CASO(?::(.*))?$') {
        $omitido = $true
        if ($Matches[1]) { $motivo = $Matches[1] }
      }
      else {
        $pila = (($_.ScriptStackTrace -split "`n") | Select-Object -First 3) -join ' / '
        $script:FallosCaso += ('excepcion: ' + $_.Exception.Message + ' (' + $pila + ')')
      }
    }
    if ($omitido) {
      $script:Omitidas++
      Write-Host ('omitida ' + $nombre + ' (' + $motivo + ')') -ForegroundColor Yellow
    }
    elseif ($script:FallosCaso.Count -eq 0) {
      $script:Pasan++
      Write-Host ('ok    ' + $nombre) -ForegroundColor Green
    }
    else {
      $script:Fallan++
      Write-Host ('FALLA ' + $nombre) -ForegroundColor Red
      foreach ($f in $script:FallosCaso) { Write-Host ('        ' + $f) }
    }
  }
  Write-Host ''
  Write-Host ('RESUMEN ' + $Fichero + ': ' + $script:Pasan + ' bien, ' + $script:Fallan + ' mal, ' + $script:Omitidas + ' omitidas')
  if (-not $Conservar) {
    try { Remove-Item -LiteralPath $Dir -Recurse -Force } catch { Write-Host ('No pude borrar ' + $Dir + ': ' + $_.Exception.Message) }
  }
  if ($script:Fallan -gt 0) { exit 1 }
  exit 0
}
