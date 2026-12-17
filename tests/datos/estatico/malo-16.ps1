# Muestra de la regla 16: parametros que no existen en 5.1. No se ejecuta.
1, 2 | Measure-Object -StandardDeviation # MALO
1, 2 | Measure-Object -AllStats # MALO
1, 2 | Sort-Object -Top 1 # MALO
1, 2 | Sort-Object -Bottom 1 # MALO
1, 2 | Sort-Object -Stable # MALO
'a' | Select-String -Pattern 'a' -Raw # MALO
'a' | Out-String -NoNewline # MALO
Import-PowerShellDataFile -Path 'a.psd1' -SkipLimitCheck # MALO
