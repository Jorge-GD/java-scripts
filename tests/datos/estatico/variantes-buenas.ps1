# Variantes que parecen prohibidas y no lo son (EST-09). No se ejecuta. Ninguna linea se marca.
$a = 'base'
$x = 1
$lista = @(1, 2)
$r = Join-Path $a 'x' -Resolve -ErrorAction SilentlyContinue
$r = Join-Path -Path $a -ChildPath 'x'
$r = Join-Path $a -ChildPath 'x' -Resolve
$r = Join-Path $a 'x' -ErrorAction Stop
$r = Join-Path (Join-Path 'a' 'b') 'c'
$m = "valor: $($x -eq 1)"
$m = "tiene $($lista.Count) elementos y $(1 + 2)"
$m = "ruta $env:PATH"
Start-Sleep -Milliseconds 1
$h = @{ start = 1; curl = 2 }
$v = $h.start
$n = 'Range'
Write-Host 'git status'
$q = 'a,b' -split ','
