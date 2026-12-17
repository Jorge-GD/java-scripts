# Muestra de la regla 22: la red. No se ejecuta.
Invoke-WebRequest -Uri 'http://example.invalid' # MALO
Invoke-RestMethod -Uri 'http://example.invalid' # MALO
Test-Connection 'example.invalid' # MALO
$w = New-Object Net.WebClient # MALO
$h = New-Object System.Net.Http.HttpClient # MALO
