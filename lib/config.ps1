# config.ps1 - Los ajustes locales del kit y del repo, con sus valores por defecto (contrato, seccion 4). Solo ASCII.
# Orden de prioridad: el parametro, despues el fichero y por ultimo el valor por defecto.
# El modelo y el tope solo salen del parametro o del fichero del kit, nunca del fichero del repo.

# Los ajustes del kit con sus valores por defecto. Cada llamada da una tabla nueva.
function Get-DefectosKit {
  return @{
    Modelo = ''
    ModeloFuerte = ''
    TopeCreditos = 0
    TopePorLlamada = 0
    Esfuerzo = ''
    FlagEsfuerzo = '--reasoning-effort'
    InstruccionesRepo = $true
    CopilotExe = 'copilot'
    GhExe = 'gh'
    GitExe = 'git'
    JavaExe = 'java'
    MvnExe = ''
    MinutosCopilot = 20
    MinutosMaven = 30
    MavenOffline = $false
    MavenArgsExtra = @()
    CopilotArgsExtra = @()
    ModelosBaratos = @()
    DirTrabajo = ''
  }
}

# Los ajustes del repo con sus valores por defecto.
function Get-DefectosRepo {
  return @{
    RamaBase = ''
    RamasProtegidas = @()
    TituloPatron = ''
    CoberturaMinimaLineas = $null
    CoberturaMinimaRamas = $null
    MarcadoresProhibidos = ''
    MarcadoresCarpetas = @()
    PomParentArtefacto = ''
    PomParentMinimo = ''
    ArgsConstruir = @('-B', 'verify')
    ChecksEsperados = @()
    LogLineasClave = ''
  }
}

function Test-Numero($Valor) {
  return ($Valor -is [int] -or $Valor -is [long] -or $Valor -is [double] -or $Valor -is [decimal] -or $Valor -is [single])
}

# Vale el tipo de un valor leido del fichero, segun el de su valor por defecto?
function Test-TipoAjuste($Defecto, $Valor) {
  if ($Defecto -is [bool]) { return ($Valor -is [bool]) }
  if ($Defecto -is [string]) { return ($Valor -is [string]) }
  if ($Defecto -is [array]) {
    if ($Valor -isnot [array]) { return $false }
    foreach ($e in $Valor) { if ($e -isnot [string]) { return $false } }
    return $true
  }
  if ($null -eq $Defecto) { return ($null -eq $Valor -or (Test-Numero $Valor)) }
  return (Test-Numero $Valor)
}

# Lee un .psd1 y lo mezcla con los valores por defecto. Un fichero que no existe da los valores por defecto.
# Un fichero ilegible o un tipo que no vale dan el codigo 2 y el mensaje nombra el fichero. Una clave desconocida da un aviso.
function Read-AjustesPsd1([string]$Ruta, $Defectos) {
  $cfg = @{}
  foreach ($k in $Defectos.Keys) { $cfg[$k] = $Defectos[$k] }
  if (-not (Test-Path -LiteralPath $Ruta -PathType Leaf)) { return $cfg }
  $leido = $null
  try { $leido = Import-PowerShellDataFile -Path ([System.Management.Automation.WildcardPattern]::Escape($Ruta)) }
  catch { New-ErrorKit -Codigo 2 -Mensaje ('No puedo leer los ajustes de ' + $Ruta + ': ' + $_.Exception.Message) }
  if ($leido -isnot [hashtable]) { New-ErrorKit -Codigo 2 -Mensaje ('Los ajustes de ' + $Ruta + ' no son una tabla @{ ... }.') }
  foreach ($k in $leido.Keys) {
    $nombre = @($Defectos.Keys | Where-Object { $_ -eq $k })[0]
    if ($null -eq $nombre) {
      Write-Aviso ('Ajuste desconocido en ' + $Ruta + ': ' + $k + '. Se ignora.')
      continue
    }
    if (-not (Test-TipoAjuste $Defectos[$nombre] $leido[$k])) {
      New-ErrorKit -Codigo 2 -Mensaje ('El ajuste ' + $nombre + ' de ' + $Ruta + ' no tiene un valor del tipo que toca.')
    }
    $cfg[$nombre] = $leido[$k]
  }
  return $cfg
}

# Los ajustes del kit: -Ruta, o la variable JSKIT_CONFIG, o config.local.psd1 en la raiz del kit.
# Un JSKIT_CONFIG que no apunta a un fichero da el codigo 2; un -Ruta o un config.local.psd1 que no existen dan los valores por defecto.
# Resuelve DirTrabajo (vacio es <kit>/.trabajo) y deja los ajustes activos, salvo con -Ruta.
function Get-ConfigKit([string]$Ruta = '') {
  $explicita = ($Ruta -ne '')
  if (-not $explicita) {
    $Ruta = [string]$env:JSKIT_CONFIG
    if ($Ruta -ne '' -and -not (Test-Path -LiteralPath $Ruta -PathType Leaf)) {
      New-ErrorKit -Codigo 2 -Mensaje ('JSKIT_CONFIG apunta a ' + $Ruta + ', que no existe o es una carpeta. Apunta a un fichero .psd1 o quita la variable.')
    }
  }
  if ($Ruta -eq '') { $Ruta = Join-Ruta $script:KitRaiz 'config.local.psd1' }
  $cfg = Read-AjustesPsd1 -Ruta $Ruta -Defectos (Get-DefectosKit)

  if ($cfg.Esfuerzo -ne '') {
    $esfuerzo = $cfg.Esfuerzo.ToLowerInvariant()
    if (@('low', 'medium', 'high', 'xhigh') -notcontains $esfuerzo) { New-ErrorKit -Codigo 2 -Mensaje ('Esfuerzo debe ser low, medium, high o xhigh (' + $Ruta + ').') }
    $cfg.Esfuerzo = $esfuerzo
  }
  foreach ($k in @('MinutosCopilot', 'MinutosMaven')) {
    if ($cfg[$k] -le 0) { New-ErrorKit -Codigo 2 -Mensaje ($k + ' debe ser mayor que 0 (' + $Ruta + ').') }
  }
  if ($cfg.TopePorLlamada -lt 0) { New-ErrorKit -Codigo 2 -Mensaje ('TopePorLlamada no puede ser negativo (' + $Ruta + ').') }
  if ($cfg.TopeCreditos -lt 0) { New-ErrorKit -Codigo 2 -Mensaje ('TopeCreditos no puede ser negativo (' + $Ruta + ').') }
  foreach ($id in @($cfg.ModelosBaratos)) {
    if (-not (Test-FormaIdModelo $id)) { New-ErrorKit -Codigo 2 -Mensaje ('Cada ModelosBaratos debe tener la forma de un id: letras, numeros y . _ : - hasta 80 caracteres, sin espacios (' + $Ruta + ').') }
  }

  $trabajo = $cfg.DirTrabajo
  if ($trabajo -eq '') { $trabajo = Join-Ruta $script:KitRaiz '.trabajo' }
  elseif (-not [System.IO.Path]::IsPathRooted($trabajo)) { $trabajo = Join-Path $script:KitRaiz $trabajo }
  if ($trabajo.Contains('%') -or $trabajo.Contains('!')) {
    New-ErrorKit -Codigo 2 -Mensaje ('DirTrabajo no puede llevar % ni ! porque cmd los interpreta (' + $trabajo + '). Cambialo en config.local.psd1.')
  }
  $cfg.DirTrabajo = Get-RutaAbsoluta $trabajo

  if (-not $explicita) { $script:ConfigActiva = $cfg }
  return $cfg
}

# Los ajustes activos: los ultimos que dejo Get-ConfigKit, o los de por defecto si aun no se leyeron.
function Get-ConfigActiva {
  if ($null -eq $script:ConfigActiva) { [void](Get-ConfigKit) }
  return $script:ConfigActiva
}

# Los ajustes del repo: <git-common-dir>/info/java-scripts.psd1. Vale tambien en un worktree.
function Get-ConfigRepo([string]$Repo) {
  $ruta = Join-Ruta (Get-GitComun -Repo $Repo) 'info/java-scripts.psd1'
  return (Read-AjustesPsd1 -Ruta $ruta -Defectos (Get-DefectosRepo))
}

# Tiene un texto la forma de un id de modelo? Letras, numeros y . _ : - hasta 80 caracteres, sin espacios.
function Test-FormaIdModelo([string]$Valor) {
  return ($Valor -cmatch '^[A-Za-z0-9][A-Za-z0-9._:-]{0,79}\z')
}

# El modelo: el parametro, o si falta el del fichero. Nunca auto, y siempre con la forma de un id.
function Resolve-Modelo($Valor, $Config) {
  $m = ''
  if ($null -ne $Valor -and [string]$Valor -ne '') { $m = [string]$Valor }
  elseif ($null -ne $Config -and $null -ne $Config.Modelo) { $m = [string]$Config.Modelo }
  if ($m -eq '') {
    New-ErrorKit -Codigo 2 -Mensaje 'Falta el modelo. Ponlo con el parametro -Modelo o en la clave Modelo de config.local.psd1. No hay modelo por defecto.'
  }
  if ($m.Trim().ToLowerInvariant() -eq 'auto') {
    New-ErrorKit -Codigo 2 -Mensaje 'El modelo no puede ser auto. Pon el id de un modelo en -Modelo o en la clave Modelo de config.local.psd1.'
  }
  if (-not (Test-FormaIdModelo $m)) {
    New-ErrorKit -Codigo 2 -Mensaje 'El modelo no tiene la forma de un id: letras, numeros y . _ : - hasta 80 caracteres, sin espacios. Corrige -Modelo o la clave Modelo de config.local.psd1.'
  }
  return $m
}

# El tope de creditos: el parametro, o si falta el del fichero. Un entero entre 1 y 10000.
function Resolve-Tope($Valor, $Config) {
  $t = $null
  if ($null -ne $Valor -and [string]$Valor -ne '') { $t = $Valor }
  elseif ($null -ne $Config) { $t = $Config.TopeCreditos }
  $mensaje = 'Falta el tope de creditos, o no vale: debe ser un entero entre 1 y 10000. Ponlo con el parametro -TopeCreditos o en la clave TopeCreditos de config.local.psd1.'
  $n = 0
  if ($t -is [string]) {
    if ($t.Trim() -cnotmatch '^[0-9]{1,9}$') { New-ErrorKit -Codigo 2 -Mensaje $mensaje }
    $n = [int]$t.Trim()
  }
  elseif (Test-Numero $t) {
    if ([double]$t -ne [Math]::Floor([double]$t) -or [double]$t -gt 1000000) { New-ErrorKit -Codigo 2 -Mensaje $mensaje }
    $n = [int]$t
  }
  else { New-ErrorKit -Codigo 2 -Mensaje $mensaje }
  if ($n -lt 1 -or $n -gt 10000) { New-ErrorKit -Codigo 2 -Mensaje $mensaje }
  return $n
}

# La carpeta de una orden: <DirTrabajo>/<script>/<aaaaMMdd-HHmmss>. Si ya existe (dos ordenes en el mismo segundo), se le anade -2, -3...
function New-DirOrden([string]$Script) {
  $base = Join-Ruta (Get-ConfigActiva).DirTrabajo $Script
  $sello = [DateTime]::Now.ToString('yyyyMMdd-HHmmss', [System.Globalization.CultureInfo]::InvariantCulture)
  $dir = Join-Path $base $sello
  $n = 1
  while (Test-Path -LiteralPath $dir) {
    $n++
    $dir = Join-Path $base ($sello + '-' + $n)
  }
  [void][System.IO.Directory]::CreateDirectory($dir)
  return $dir
}

# La carpeta de lo que dura entre ordenes de un repo: <DirTrabajo>/repos/<id>, con id los 12 primeros hex del SHA-256 de su ruta en minusculas.
function Get-DirRepoTrabajo([string]$Repo) {
  $raizRepo = Get-RutaAbsoluta (Get-RaizRepo -Repo $Repo)
  $id = (Get-Sha256Texto $raizRepo.ToLowerInvariant()).Substring(0, 12)
  $dir = Join-Ruta (Get-ConfigActiva).DirTrabajo ('repos/' + $id)
  [void][System.IO.Directory]::CreateDirectory($dir)
  return $dir
}

# La carpeta de una tanda de pruebas. Sin -Dir, <kit>/.trabajo/pruebas/<fecha>-<pid>. Con un -Dir que no existe, esa carpeta.
# Con un -Dir que ya existe, una subcarpeta nueva dentro (pruebas-<fecha>-<pid>): el kit solo borra lo que creo el.
# La crea y devuelve su ruta absoluta.
function New-DirPruebas([string]$Dir = '') {
  $sello = (Get-Date -Format 'yyyyMMdd-HHmmss') + '-' + $PID
  if ($Dir -eq '') { $Dir = Join-Ruta (Join-Ruta (Join-Ruta $script:KitRaiz '.trabajo') 'pruebas') $sello }
  else {
    $Dir = Get-RutaAbsoluta $Dir
    if (Test-Path -LiteralPath $Dir -PathType Leaf) { New-ErrorKit -Codigo 2 -Mensaje ('-Dir apunta a un fichero, no a una carpeta: ' + $Dir) }
    if (Test-Path -LiteralPath $Dir -PathType Container) { $Dir = Join-Path $Dir ('pruebas-' + $sello) }
  }
  [void][System.IO.Directory]::CreateDirectory($Dir)
  return $Dir
}
