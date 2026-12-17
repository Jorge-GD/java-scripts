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
    $cmd = Get-Command -Name $c -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($null -ne $cmd) { return $cmd.Source }
  }
  New-ErrorKit -Codigo 3 -Mensaje 'No encuentro PowerShell (pwsh ni powershell) para lanzar un script .ps1.'
}

# Donde esta un programa: { Ruta; Mensaje }. Ruta vale '' si no se puede lanzar, y Mensaje dice por que, con el nombre.
# Un nombre sin ruta se busca con Get-Command -All. En Windows solo vale un fichero con extension lanzable:
# el 'copilot' sin extension que deja npm no.
function Get-Lanzable([string]$Exe) {
  if ([string]::IsNullOrWhiteSpace($Exe)) { return [pscustomobject]@{ Ruta = ''; Mensaje = 'No se indico el programa que hay que lanzar.' } }
  $lanzables = @('.exe', '.com', '.cmd', '.bat', '.ps1')
  $esRuta = ($Exe.Contains('/') -or $Exe.Contains('\') -or [System.IO.Path]::IsPathRooted($Exe))
  if ($esRuta) {
    $abs = Get-RutaAbsoluta $Exe
    if (-not (Test-Path -LiteralPath $abs -PathType Leaf)) { return [pscustomobject]@{ Ruta = ''; Mensaje = ('No existe el programa ' + $Exe + '.') } }
    if ((Test-EsWindows) -and ($lanzables -notcontains [System.IO.Path]::GetExtension($abs).ToLowerInvariant())) {
      return [pscustomobject]@{ Ruta = ''; Mensaje = ('El programa ' + $Exe + ' no tiene una extension que Windows pueda lanzar (.exe, .cmd, .bat o .ps1).') }
    }
    return [pscustomobject]@{ Ruta = $abs; Mensaje = '' }
  }
  $hallados = @(Get-Command -Name $Exe -All -CommandType Application, ExternalScript -ErrorAction SilentlyContinue)
  foreach ($h in $hallados) {
    $ruta = [string]$h.Source
    if ($ruta -eq '' -or -not (Test-Path -LiteralPath $ruta -PathType Leaf)) { continue }
    if ((Test-EsWindows) -and ($lanzables -notcontains [System.IO.Path]::GetExtension($ruta).ToLowerInvariant())) { continue }
    return [pscustomobject]@{ Ruta = $ruta; Mensaje = '' }
  }
  $mensaje = 'No encuentro el programa ' + $Exe + ' en el PATH.'
  if ((Test-EsWindows) -and $hallados.Count -gt 0) { $mensaje = 'El programa ' + $Exe + ' esta en el PATH pero sin una extension que Windows pueda lanzar (.exe, .cmd, .bat o .ps1).' }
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

# El texto de un pipe leido en asincrono. Si un hijo se queda con el pipe abierto, no esperamos mas de $Milis.
function Get-TextoPipe($Tarea, [int]$Milis) {
  try { if ($Tarea.Wait($Milis)) { return [string]$Tarea.Result } }
  catch { $null = $_ }
  return ''
}

# Lanza un programa y espera a que acabe, con tope de tiempo. Devuelve { Codigo; Salida; Errores; Texto; Agotado; Segundos }.
# Cierra la entrada estandar. Si pasa de -Segundos, para el arbol entero y devuelve Agotado=$true y Codigo=-1.
# Un programa que no existe, o una carpeta que no existe, dan el codigo 3 con un mensaje que nombra lo que falta.
function Invoke-Proceso([string]$Exe, [string[]]$Argumentos = @(), [string]$Dir = '', [double]$Segundos = 600, [string]$Log = '') {
  $lanzable = Get-Lanzable $Exe
  if ($lanzable.Ruta -eq '') { New-ErrorKit -Codigo 3 -Mensaje $lanzable.Mensaje }
  if ($Dir -ne '' -and -not (Test-Path -LiteralPath $Dir -PathType Container)) { New-ErrorKit -Codigo 3 -Mensaje ('No existe la carpeta ' + $Dir + ' desde la que lanzar ' + $Exe + '.') }
  $lanzador = Get-Lanzador -Ruta $lanzable.Ruta -Argumentos $Argumentos

  $utf8 = New-Object System.Text.UTF8Encoding($false)
  $psi = New-Object System.Diagnostics.ProcessStartInfo
  $psi.FileName = $lanzador.Exe
  $psi.Arguments = $lanzador.Argumentos
  if ($Dir -ne '') { $psi.WorkingDirectory = (Get-RutaAbsoluta $Dir) }
  $psi.UseShellExecute = $false
  $psi.CreateNoWindow = $true
  $psi.RedirectStandardInput = $true
  $psi.RedirectStandardOutput = $true
  $psi.RedirectStandardError = $true
  $psi.StandardOutputEncoding = $utf8
  $psi.StandardErrorEncoding = $utf8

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
    catch { New-ErrorKit -Codigo 3 -Mensaje ('No pude lanzar ' + $Exe + ': ' + $_.Exception.Message) }
    $proceso.StandardInput.Close()
    $tareaSalida = $proceso.StandardOutput.ReadToEndAsync()
    $tareaErrores = $proceso.StandardError.ReadToEndAsync()
    $plazo = [DateTime]::UtcNow.AddSeconds($Segundos)
    while (-not $proceso.WaitForExit(100)) {
      if ([DateTime]::UtcNow -ge $plazo) {
        Stop-ArbolProceso $proceso
        $agotado = $true
        [void]$proceso.WaitForExit(5000)
        break
      }
    }
    $salida = Get-TextoPipe $tareaSalida 3000
    $errores = Get-TextoPipe $tareaErrores 3000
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
