# Muestra de la regla 3: ?? y ??=. No se ejecuta.
$a = $null
$b = $a ?? 5 # MALO
$a ??= 7 # MALO
