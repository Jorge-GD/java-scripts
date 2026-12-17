# dormido.ps1 - Programa de mentira que se cuelga, para probar el tope de tiempo.
# Lanza un hijo que hereda las tuberias (como la JVM de los tests de Maven), apunta su PID y el del hijo en
# $env:FALSO_ESTADO/pids.txt (un PID por linea), anota su llamada en $env:FALSO_REGISTRO como los demas falsos y duerme 40 s. Si quien lo lanza no para el arbol entero, la prueba lo ve.
# Solo ASCII.
$ErrorActionPreference = 'Stop'
$segundos = 40
if ($env:FALSO_REGISTRO) {
  $linea = ConvertTo-Json -Compress -Depth 3 ([pscustomobject]@{ programa = 'dormido'; argumentos = @($args | ForEach-Object { "$_" }); dir = (Get-Location).Path; hora = [DateTime]::UtcNow.ToString('o') })
  [System.IO.File]::AppendAllText($env:FALSO_REGISTRO, $linea + "`n", (New-Object System.Text.UTF8Encoding($false)))
}
$ps = (Get-Process -Id $PID).Path
if ([System.IO.Path]::GetFileNameWithoutExtension($ps) -notmatch '^(pwsh|powershell)') {
  $ps = (@(Get-Command pwsh, powershell -ErrorAction SilentlyContinue)[0]).Source
}
$hijo = Start-Process -FilePath $ps -ArgumentList @('-NoProfile', '-Command', "Start-Sleep -Seconds $segundos") -NoNewWindow -PassThru
if ($env:FALSO_ESTADO) {
  [void](New-Item -ItemType Directory -Path $env:FALSO_ESTADO -Force)
  [System.IO.File]::AppendAllText((Join-Path $env:FALSO_ESTADO 'pids.txt'), "$PID`n$($hijo.Id)`n")
}
Start-Sleep -Seconds $segundos
exit 0
