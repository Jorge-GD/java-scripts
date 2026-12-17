# Muestra de la regla 23: lanzar programas sin pasar por lib/proceso.ps1. No se ejecuta.
Start-Process -FilePath 'x' # MALO
git status # MALO
& git log # MALO
mvn -v # MALO
gh pr list # MALO
copilot --help # MALO
java -version # MALO
cmd /c dir # MALO
powershell -Command 1 # MALO
pwsh -Command 1 # MALO
taskkill /F /PID 1 # MALO
$exe = 'git'
& $exe status # MALO
