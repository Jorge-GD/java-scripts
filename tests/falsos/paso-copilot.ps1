# paso-copilot.ps1 - Copilot CLI de mentira del banco tests/probar-paso.ps1. Apunta cada llamada (sus argumentos y su carpeta de trabajo) y
# escribe una respuesta fija de diez lineas. Nunca toca otro fichero. Variables:
#   PASO_LLAMADAS        fichero: cada llamada anade una linea de JSON {"cwd": "<carpeta de trabajo>", "args": ["-p", "<texto>", ...]}
#   PASO_COPILOT_CODIGO  codigo de salida (sin ella, 0)
#   PASO_COPILOT_SALIDA  si esta, la respuesta es ese texto y no las diez lineas
if ($env:PASO_LLAMADAS) {
  $llamada = ConvertTo-Json -Compress -InputObject ([ordered]@{ cwd = (Get-Location).Path; args = @($args | ForEach-Object { "$_" }) })
  [System.IO.File]::AppendAllText($env:PASO_LLAMADAS, $llamada + "`n")
}
if ($env:PASO_COPILOT_SALIDA) { $env:PASO_COPILOT_SALIDA } else { 1..10 | ForEach-Object { 'Respuesta de mentira ' + $_ } }
$codigo = 0
if ($env:PASO_COPILOT_CODIGO) { $codigo = [int]$env:PASO_COPILOT_CODIGO }
exit $codigo
