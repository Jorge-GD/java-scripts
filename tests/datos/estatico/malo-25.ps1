# Muestra de la regla 25: nombres de parametro abreviados. No se ejecuta.
Get-Content 'a.txt' -Enc UTF8 # MALO
Get-ChildItem -Path . -EA SilentlyContinue # MALO
Get-ChildItem -Path . -Rec # MALO
