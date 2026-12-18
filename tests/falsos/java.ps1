# java.ps1 - Java de mentira para las pruebas. Nunca usa la red. Solo ASCII.
#
# Variables:
#   FALSO_REGISTRO    fichero donde cada llamada anade una linea JSON: programa, argumentos, dir y hora.
#   FALSO_JAVA_TEXTO  lineas separadas por | que se escriben en lugar del '-version' de siempre (para probar lo que viene de fuera).
#   FALSO_JAVA_UTF16  si existe, el texto sale en UTF-16 sin BOM, como un java con una opcion de la JVM puesta por el entorno.
#
# Escribe siempre el mismo '-version', por la salida de errores, como el java de verdad.
$ErrorActionPreference = 'Stop'
$utf8 = New-Object System.Text.UTF8Encoding($false)

if ($env:FALSO_REGISTRO) {
  $linea = ConvertTo-Json -Compress -Depth 3 ([pscustomobject]@{ programa = 'java'; argumentos = @($args | ForEach-Object { "$_" }); dir = (Get-Location).Path; hora = [DateTime]::UtcNow.ToString('o') })
  [System.IO.File]::AppendAllText($env:FALSO_REGISTRO, $linea + "`n", $utf8)
}
$lineas = @('openjdk version "17.0.9" 2023-10-17', 'OpenJDK Runtime Environment (build 17.0.9+9) (de mentira)', 'OpenJDK 64-Bit Server VM (build 17.0.9+9, mixed mode) (de mentira)')
if ($env:FALSO_JAVA_TEXTO) { $lineas = @($env:FALSO_JAVA_TEXTO -split '\|') }
if ($env:FALSO_JAVA_UTF16) {
  $bytes = [System.Text.Encoding]::Unicode.GetBytes((($lineas -join "`n") + "`n"))
  $flujo = [Console]::OpenStandardError()
  $flujo.Write($bytes, 0, $bytes.Length)
  $flujo.Flush()
  exit 0
}
foreach ($l in $lineas) { [Console]::Error.WriteLine($l) }
exit 0
