# proceso.ps1 - Lanzar programas: el unico fichero del kit que usa ProcessStartInfo, taskkill y Kill. Solo ASCII.
# Los demas llaman a Invoke-Proceso, Invoke-Git, Invoke-Maven, etc.

function Test-EsWindows { return ($env:OS -eq 'Windows_NT') }

# El PowerShell que corre ahora. Si el proceso es dotnet (pwsh instalado como herramienta), busca pwsh o powershell.
function Get-PowerShellExe {
  $actual = (Get-Process -Id $PID).Path
  $nombre = [System.IO.Path]::GetFileNameWithoutExtension($actual)
  if ($nombre -eq 'pwsh' -or $nombre -eq 'powershell') { return $actual }
  foreach ($f in @('pwsh', 'pwsh.exe', 'powershell.exe')) {
    $enHome = Join-Path $PSHOME $f
    if (Test-Path -LiteralPath $enHome -PathType Leaf) { return $enHome }
  }
  foreach ($c in @('pwsh', 'powershell')) {
    $ruta = Find-EnPath $c
    if ($ruta -ne '') { return $ruta }
  }
  New-ErrorKit -Codigo 3 -Mensaje 'No encuentro PowerShell (pwsh ni powershell) para lanzar un script .ps1.'
}

# Las carpetas de $env:PATH, en orden, sin las vacias ni las que no existen.
function Get-CarpetasPath {
  $carpetas = @()
  foreach ($c in @(([string]$env:PATH) -split [regex]::Escape([string][System.IO.Path]::PathSeparator))) {
    $limpia = $c.Trim().Trim('"')
    if ($limpia -ne '' -and [System.IO.Directory]::Exists($limpia)) { $carpetas += $limpia }
  }
  return @($carpetas)
}

# Se puede lanzar este fichero? Tiene que existir y, fuera de Windows, tener algun permiso de ejecucion (73 es 0111 en octal), si este
# .NET sabe leerlo (GetUnixFileMode llega con .NET 7); si no, vale con que exista.
function Test-FicheroEjecutable([string]$Ruta) {
  if (-not [System.IO.File]::Exists($Ruta)) { return $false }
  if (Test-EsWindows) { return $true }
  if ($null -eq [System.IO.File].GetMethod('GetUnixFileMode', [type[]]@([string]))) { return $true }
  return (([int][System.IO.File]::GetUnixFileMode($Ruta) -band 73) -ne 0)
}

# Las extensiones que Windows puede lanzar, en el orden de PATHEXT (las que no estan ahi van detras, en el orden de siempre).
function Get-ExtensionesLanzables {
  $lanzables = @('.exe', '.com', '.cmd', '.bat', '.ps1')
  $orden = @()
  foreach ($e in @(([string]$env:PATHEXT) -split ';')) {
    $minus = $e.Trim().ToLowerInvariant()
    if ($lanzables -contains $minus -and $orden -notcontains $minus) { $orden += $minus }
  }
  foreach ($e in $lanzables) { if ($orden -notcontains $e) { $orden += $e } }
  return @($orden)
}

# La primera ruta del PATH donde se puede lanzar -Nombre, o ''. No usa Get-Command: al listar las carpetas del PATH, .NET ha llegado a
# morir con AccessViolation. En Windows, un nombre sin extension lanzable prueba las de Get-ExtensionesLanzables.
function Find-EnPath([string]$Nombre) {
  $nombres = @($Nombre)
  if (Test-EsWindows) {
    $extensiones = @(Get-ExtensionesLanzables)
    if ($extensiones -notcontains [System.IO.Path]::GetExtension($Nombre).ToLowerInvariant()) { $nombres = @($extensiones | ForEach-Object { $Nombre + $_ }) }
  }
  foreach ($carpeta in @(Get-CarpetasPath)) {
    foreach ($n in $nombres) {
      $ruta = Join-Path $carpeta $n
      if (Test-FicheroEjecutable $ruta) { return $ruta }
    }
  }
  return ''
}

# Donde esta un programa: { Ruta; Mensaje }. Ruta vale '' si no se puede lanzar, y Mensaje dice por que, con el nombre.
# Un nombre sin ruta se busca en el PATH con Find-EnPath. En Windows solo vale un fichero con extension lanzable:
# el 'copilot' sin extension que deja npm no.
function Get-Lanzable([string]$Exe) {
  if ([string]::IsNullOrWhiteSpace($Exe)) { return [pscustomobject]@{ Ruta = ''; Mensaje = 'No se indico el programa que hay que lanzar.' } }
  $lanzables = @(Get-ExtensionesLanzables)
  $esRuta = ($Exe.Contains('/') -or $Exe.Contains('\') -or [System.IO.Path]::IsPathRooted($Exe))
  if ($esRuta) {
    $abs = Get-RutaAbsoluta $Exe
    if (-not (Test-Path -LiteralPath $abs -PathType Leaf)) { return [pscustomobject]@{ Ruta = ''; Mensaje = ('No existe el programa ' + $Exe + '.') } }
    if ((Test-EsWindows) -and ($lanzables -notcontains [System.IO.Path]::GetExtension($abs).ToLowerInvariant())) {
      return [pscustomobject]@{ Ruta = ''; Mensaje = ('El programa ' + $Exe + ' no tiene una extension que Windows pueda lanzar (.exe, .cmd, .bat o .ps1).') }
    }
    return [pscustomobject]@{ Ruta = $abs; Mensaje = '' }
  }
  $ruta = Find-EnPath $Exe
  if ($ruta -ne '') { return [pscustomobject]@{ Ruta = $ruta; Mensaje = '' } }
  $mensaje = 'No encuentro el programa ' + $Exe + ' en el PATH.'
  if (Test-EsWindows) {
    foreach ($carpeta in @(Get-CarpetasPath)) {
      if ([System.IO.File]::Exists((Join-Path $carpeta $Exe))) {
        $mensaje = 'El programa ' + $Exe + ' esta en el PATH pero sin una extension que Windows pueda lanzar (.exe, .cmd, .bat o .ps1).'
        break
      }
    }
  }
  return [pscustomobject]@{ Ruta = ''; Mensaje = $mensaje }
}

# Un argumento como lo lee CommandLineToArgvW: entre comillas si lleva espacio o comilla, con \ delante de cada comilla y las barras finales dobladas.
# Con -ParaCmd entrecomilla tambien si lleva & | < > ^ ( ) , ; =, que cmd tomaria como separadores u operadores.
function ConvertTo-ArgWin([string]$Arg, [switch]$ParaCmd) {
  if ($Arg -eq '') { return '""' }
  $necesita = '[\s"]'
  if ($ParaCmd) { $necesita = '[\s"&|<>^(),;=]' }
  if ($Arg -notmatch $necesita) { return $Arg }
  $sb = New-Object System.Text.StringBuilder
  [void]$sb.Append([char]34)
  $barras = 0
  foreach ($c in $Arg.ToCharArray()) {
    if ($c -eq [char]92) { $barras++; continue }
    if ($c -eq [char]34) {
      [void]$sb.Append([char]92, ($barras * 2 + 1))
      [void]$sb.Append([char]34)
    }
    else {
      if ($barras -gt 0) { [void]$sb.Append([char]92, $barras) }
      [void]$sb.Append($c)
    }
    $barras = 0
  }
  if ($barras -gt 0) { [void]$sb.Append([char]92, ($barras * 2)) }
  [void]$sb.Append([char]34)
  return $sb.ToString()
}

# Como se lanza un programa: { Exe; Argumentos (un texto) }. Un .ps1 va por el PowerShell que corre; un .cmd o .bat, por %ComSpec% /d /s /c.
function Get-Lanzador([string]$Ruta, [string[]]$Argumentos = @()) {
  $ext = [System.IO.Path]::GetExtension($Ruta).ToLowerInvariant()
  if ($ext -eq '.ps1') {
    $partes = @('-NoProfile', '-NonInteractive', '-ExecutionPolicy', 'Bypass', '-File', (ConvertTo-ArgWin $Ruta))
    foreach ($a in $Argumentos) { $partes += (ConvertTo-ArgWin $a) }
    return [pscustomobject]@{ Exe = (Get-PowerShellExe); Argumentos = ($partes -join ' ') }
  }
  if ($ext -eq '.cmd' -or $ext -eq '.bat') {
    $partes = @((ConvertTo-ArgWin $Ruta -ParaCmd))
    foreach ($a in $Argumentos) { $partes += (ConvertTo-ArgWin $a -ParaCmd) }
    $comspec = $env:ComSpec
    if (-not $comspec) { $comspec = 'cmd.exe' }
    return [pscustomobject]@{ Exe = $comspec; Argumentos = ('/d /s /c "' + ($partes -join ' ') + '"') }
  }
  $partes = @()
  foreach ($a in $Argumentos) { $partes += (ConvertTo-ArgWin $a) }
  return [pscustomobject]@{ Exe = $Ruta; Argumentos = ($partes -join ' ') }
}

# Para un proceso y todos sus hijos: taskkill /F /T en Windows, Kill($true) fuera.
function Stop-ArbolProceso($Proceso) {
  try {
    if ($Proceso.HasExited) { return }
    if (Test-EsWindows) { $null = & taskkill.exe /F /T /PID $Proceso.Id 2>&1 }
    else { $Proceso.Kill($true) }
  }
  catch { $null = $_ }
}

# Un lector de pipe que no se queda colgado: lee a trozos con BeginRead/EndRead y guarda lo leido, asi que si un nieto
# mantiene el pipe abierto no se pierde lo que ya escribio el padre. Devuelve la tabla con el estado de la lectura.
function New-LectorPipe($Flujo) {
  return @{ Flujo = $Flujo; Buffer = (New-Object 'byte[]' 65536); Datos = (New-Object System.IO.MemoryStream); Pendiente = $null; Fin = $false }
}

# Recoge lo que ya llego del pipe, sin esperar. Un error de lectura (tuberia rota) cuenta como el final.
function Update-LectorPipe($Lector) {
  while (-not $Lector.Fin) {
    try {
      if ($null -eq $Lector.Pendiente) { $Lector.Pendiente = $Lector.Flujo.BeginRead($Lector.Buffer, 0, $Lector.Buffer.Length, $null, $null) }
      if (-not $Lector.Pendiente.IsCompleted) { return }
      $n = $Lector.Flujo.EndRead($Lector.Pendiente)
      $Lector.Pendiente = $null
      if ($n -le 0) { $Lector.Fin = $true } else { $Lector.Datos.Write($Lector.Buffer, 0, $n) }
    }
    catch { $Lector.Fin = $true }
  }
}

# Lo leido hasta ahora, como texto UTF-8 y sin BOM.
function Get-TextoLector($Lector) {
  $bytes = $Lector.Datos.ToArray()
  $desde = 0
  if ($bytes.Length -ge 3 -and $bytes[0] -eq 239 -and $bytes[1] -eq 187 -and $bytes[2] -eq 191) { $desde = 3 }
  return (New-Object System.Text.UTF8Encoding($false)).GetString($bytes, $desde, $bytes.Length - $desde)
}

# Espera hasta -Milis a que llegue algo a alguno de los lectores que siguen abiertos, o a que acabe el proceso.
function Wait-Lectores($Lectores, $Proceso, [int]$Milis) {
  $esperas = @()
  foreach ($l in $Lectores) { if (-not $l.Fin -and $null -ne $l.Pendiente) { $esperas += $l.Pendiente.AsyncWaitHandle } }
  if ($esperas.Count -gt 0) { [void][System.Threading.WaitHandle]::WaitAny([System.Threading.WaitHandle[]]$esperas, $Milis) }
  else { [void]$Proceso.WaitForExit($Milis) }
}

# Sigue leyendo hasta que los dos pipes lleguen al final o pasen -Milis. Devuelve $true si llegaron los dos.
function Wait-FinLectores($Lectores, $Proceso, [int]$Milis) {
  $limite = [DateTime]::UtcNow.AddMilliseconds($Milis)
  while ($true) {
    foreach ($l in $Lectores) { Update-LectorPipe $l }
    if (@($Lectores | Where-Object { -not $_.Fin }).Count -eq 0) { return $true }
    $falta = [int][Math]::Ceiling(($limite - [DateTime]::UtcNow).TotalMilliseconds)
    if ($falta -le 0) { return $false }
    Wait-Lectores $Lectores $Proceso ([Math]::Min($falta, 50))
  }
}

# Para los procesos que siguen con abierto uno de estos pipes (hijos o nietos del programa que ya acabo). Solo se sabe en Linux:
# se busca en /proc/<pid>/fd quien tiene el mismo pipe que nosotros. En Windows no hay forma de saber quien es: no se hace nada.
function Stop-ProcesosDelPipe($Lectores) {
  if (Test-EsWindows) { return }
  $objetivos = @()
  foreach ($l in $Lectores) {
    try {
      $fd = $l.Flujo.SafePipeHandle.DangerousGetHandle().ToInt64()
      $objetivos += [string](Get-Item -LiteralPath ('/proc/self/fd/' + $fd) -Force).Target
    }
    catch { $null = $_ }
  }
  if ($objetivos.Count -eq 0) { return }
  foreach ($carpeta in @([System.IO.Directory]::GetDirectories('/proc'))) {
    $num = [System.IO.Path]::GetFileName($carpeta)
    if ($num -cnotmatch '^[0-9]+$' -or [int]$num -eq $PID) { continue }
    try {
      foreach ($fd in @([System.IO.Directory]::GetFileSystemEntries($carpeta + '/fd'))) {
        $destino = [string](New-Object System.IO.FileInfo($fd)).LinkTarget
        if ($destino -eq '') { $destino = [string](Get-Item -LiteralPath $fd -Force).Target }
        if ($objetivos -ccontains $destino) {
          try { [System.Diagnostics.Process]::GetProcessById([int]$num).Kill($true) } catch { $null = $_ }
          break
        }
      }
    }
    catch { $null = $_ }
  }
}

# Lanza un programa y espera a que acabe, con tope de tiempo. Devuelve { Codigo; Salida; Errores; Texto; Agotado; Segundos }.
# Cierra la entrada estandar. Si pasa de -Segundos, para el arbol entero y devuelve Agotado=$true y Codigo=-1.
# Un programa que no existe, o una carpeta que no existe, dan el codigo 3 con un mensaje que nombra lo que falta.
# -QuitarEntorno: nombres de variables de entorno (admiten comodines de -like) que el hijo no hereda. Las del proceso que llama no cambian.
# Si el programa acaba y deja un hijo con la tuberia abierta, no se pierde lo que escribio: se espera 1 s al final de la tuberia, en
# Linux se paran los procesos que la mantienen y se sigue con lo leido (en Windows el hijo se queda vivo: no se puede saber cual es).
function Invoke-Proceso([string]$Exe, [string[]]$Argumentos = @(), [string]$Dir = '', [double]$Segundos = 600, [string]$Log = '', [string[]]$QuitarEntorno = @()) {
  $lanzable = Get-Lanzable $Exe
  if ($lanzable.Ruta -eq '') { New-ErrorKit -Codigo 3 -Mensaje $lanzable.Mensaje }
  if ($Dir -ne '' -and -not (Test-Path -LiteralPath $Dir -PathType Container)) { New-ErrorKit -Codigo 3 -Mensaje ('No existe la carpeta ' + $Dir + ' desde la que lanzar ' + $Exe + '.') }
  $lanzador = Get-Lanzador -Ruta $lanzable.Ruta -Argumentos $Argumentos

  $psi = New-Object System.Diagnostics.ProcessStartInfo
  $psi.FileName = $lanzador.Exe
  $psi.Arguments = $lanzador.Argumentos
  if ($Dir -ne '') { $psi.WorkingDirectory = (Get-RutaAbsoluta $Dir) }
  $psi.UseShellExecute = $false
  $psi.CreateNoWindow = $true
  $psi.RedirectStandardInput = $true
  $psi.RedirectStandardOutput = $true
  $psi.RedirectStandardError = $true
  foreach ($nombre in @($psi.EnvironmentVariables.Keys)) {
    foreach ($patron in $QuitarEntorno) {
      if ([string]$nombre -like $patron) { $psi.EnvironmentVariables.Remove([string]$nombre); break }
    }
  }

  $proceso = New-Object System.Diagnostics.Process
  $proceso.StartInfo = $psi
  $reloj = [System.Diagnostics.Stopwatch]::StartNew()
  $agotado = $false
  $salida = ''
  $errores = ''
  $codigo = -1
  $arrancado = $false
  try {
    try { [void]$proceso.Start(); $arrancado = $true }
    catch {
      $causa = $_.Exception
      if ($null -ne $causa.InnerException) { $causa = $causa.InnerException }
      New-ErrorKit -Codigo 3 -Mensaje ('No pude lanzar ' + $Exe + ': ' + $causa.Message)
    }
    $proceso.StandardInput.Close()
    $lectores = @((New-LectorPipe $proceso.StandardOutput.BaseStream), (New-LectorPipe $proceso.StandardError.BaseStream))
    $plazo = [DateTime]::UtcNow.AddSeconds($Segundos)
    while (-not $proceso.WaitForExit(0)) {
      foreach ($l in $lectores) { Update-LectorPipe $l }
      if ([DateTime]::UtcNow -ge $plazo) {
        Stop-ArbolProceso $proceso
        $agotado = $true
        [void]$proceso.WaitForExit(5000)
        break
      }
      Wait-Lectores $lectores $proceso 20
    }
    if (-not (Wait-FinLectores $lectores $proceso 1000)) {
      Stop-ProcesosDelPipe $lectores
      [void](Wait-FinLectores $lectores $proceso 500)
    }
    $salida = Get-TextoLector $lectores[0]
    $errores = Get-TextoLector $lectores[1]
    if (-not $agotado) { $codigo = $proceso.ExitCode }
  }
  finally {
    if ($arrancado -and -not $proceso.HasExited) { Stop-ArbolProceso $proceso }
    $proceso.Dispose()
  }
  $reloj.Stop()
  $texto = $salida
  if ($errores -ne '') {
    if ($texto -ne '' -and -not $texto.EndsWith("`n")) { $texto += "`n" }
    $texto += $errores
  }
  if ($Log -ne '') { Write-TextoUtf8 -Ruta $Log -Texto $texto }
  return [pscustomobject]@{ Codigo = $codigo; Salida = $salida; Errores = $errores; Texto = $texto; Agotado = $agotado; Segundos = [Math]::Round($reloj.Elapsed.TotalSeconds, 3) }
}
