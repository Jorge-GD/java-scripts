# Muestra de la regla 12: Get-Content sin -Encoding o con -AsByteStream. No se ejecuta.
Get-Content 'a.txt' # MALO
Get-Content 'a.bin' -AsByteStream # MALO
