# Muestra de la regla 8: ConvertFrom-Json con parametros nuevos. No se ejecuta.
$j = '{}'
$j | ConvertFrom-Json -AsHashtable # MALO
$j | ConvertFrom-Json -Depth 5 # MALO
$j | ConvertFrom-Json -NoEnumerate # MALO
