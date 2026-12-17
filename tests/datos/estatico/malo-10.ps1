# Muestra de la regla 10: Split-Path con -LeafBase o -Extension. No se ejecuta.
$p = 'a/b.txt'
Split-Path $p -LeafBase # MALO
Split-Path $p -Extension # MALO
