# Muestra de la regla 4: ?. y ?[]. No se ejecuta.
$o = $null
$n = ${o}?.Name # MALO
$m = ${o}?[0] # MALO
