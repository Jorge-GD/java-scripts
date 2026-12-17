# Muestra de la regla 20: .Kill( fuera de lib/proceso.ps1. No se ejecuta.
$p = Get-Process -Id $PID
$p.Kill() # MALO
$p.Kill($true) # MALO
