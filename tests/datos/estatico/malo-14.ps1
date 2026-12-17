# Muestra de la regla 14: codificaciones nuevas y el escape u{}. No se ejecuta.
Get-Content 'a.txt' -Encoding utf8NoBOM # MALO
Get-Content 'a.txt' -Encoding utf8BOM # MALO
$s = "caracter `u{41}" # MALO
