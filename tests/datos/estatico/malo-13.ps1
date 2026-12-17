# Muestra de la regla 13: escribir a un fichero con cmdlets o con redirecciones. No se ejecuta.
Set-Content -LiteralPath 'a.txt' -Value 'x' -Encoding UTF8 # MALO
Add-Content -LiteralPath 'a.txt' -Value 'x' -Encoding UTF8 # MALO
'x' | Out-File 'a.txt' -Encoding UTF8 # MALO
'x' > 'a.txt' # MALO
'x' >> 'a.txt' # MALO
Get-Item 'a' *> 'log.txt' # MALO
