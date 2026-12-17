# Un fichero que cumple todas las reglas. No se ejecuta.
$ErrorActionPreference = 'Stop'
$x = $null
if ($null -eq $x) { $x = 5 }
$partes = 'a,b' -split ','
$ruta = Join-Path (Join-Path 'a' 'b') 'c'
$texto = [System.IO.File]::ReadAllText($ruta, (New-Object System.Text.UTF8Encoding($false)))
$otro = Get-Content -LiteralPath $ruta -Encoding UTF8
$json = ConvertTo-Json -InputObject @{ a = 1 } -Depth 3
$mayus = [regex]::Replace('abc', '[a-z]', { param($m) $m.Value.ToUpper() })
$cambio = 'abc' -replace 'b', 'x'
$hoy = [DateTime]::UtcNow
$leaf = [System.IO.Path]::GetFileNameWithoutExtension($ruta)
$psi = New-Object System.Diagnostics.ProcessStartInfo
$psi.Arguments = '-v'
$espera = $psi.GetType().Name
if ($env:OS -eq 'Windows_NT') { Write-Host 'windows' }
$lista = Get-ChildItem -Path . -ErrorAction SilentlyContinue
Write-Host 'listo' 2>$null
$r = Invoke-Proceso -Exe 'git' -Argumentos @('--version') -Dir '' -Segundos 5
try { $w = $psi.GetType().GetMethod('Name') } catch { $w = $null }
if ($espera) { $leida = $psi.GetType().GetMethod('ReadToEndAsync') }
