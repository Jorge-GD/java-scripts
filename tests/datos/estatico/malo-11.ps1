# Muestra de la regla 11: Join-Path con mas de 2 partes. No se ejecuta.
Join-Path 'a' 'b' 'c' # MALO
Join-Path 'a' 'b' -AdditionalChildPath 'c' # MALO
