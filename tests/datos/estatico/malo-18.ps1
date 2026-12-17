# Muestra de la regla 18: -replace con un bloque de script. No se ejecuta.
$r = 'abc' -replace '[a-z]', { $_.Value.ToUpper() } # MALO
