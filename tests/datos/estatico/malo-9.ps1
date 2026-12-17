# Muestra de la regla 9: ConvertTo-Json sin -Depth o con parametros nuevos. No se ejecuta.
$o = @{ a = 1 }
$o | ConvertTo-Json # MALO
$o | ConvertTo-Json -Depth 3 -EnumsAsStrings # MALO
$o | ConvertTo-Json -Depth 3 -AsArray # MALO
