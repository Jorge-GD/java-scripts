# Muestra de la regla 15: Get-Date con -AsUTC o -UnixTimeSeconds. No se ejecuta.
Get-Date -AsUTC # MALO
Get-Date -UnixTimeSeconds 5 # MALO
