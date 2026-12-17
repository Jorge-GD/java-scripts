# Muestra de la regla 7: cmdlets que no existen en 5.1. No se ejecuta.
1..3 | ForEach-Object -Parallel { $_ } # MALO
Start-ThreadJob { 1 } # MALO
'a', 'b' | Join-String # MALO
Get-Error # MALO
'{}' | Test-Json # MALO
'x' | ConvertFrom-Markdown # MALO
