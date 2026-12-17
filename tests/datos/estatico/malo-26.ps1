# Muestra de la regla 26: carpeta temporal del sistema. No se ejecuta.
$f = New-TemporaryFile # MALO
$t = [System.IO.Path]::GetTempPath() # MALO
