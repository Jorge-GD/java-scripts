# java.ps1 - Java de mentira para las pruebas. Nunca usa la red. Solo ASCII.
#
# Variables:
#   FALSO_REGISTRO  fichero donde cada llamada anade una linea JSON: programa, argumentos, dir y hora.
#
# Escribe siempre el mismo '-version', por la salida de errores, como el java de verdad.
$ErrorActionPreference = 'Stop'
$utf8 = New-Object System.Text.UTF8Encoding($false)

if ($env:FALSO_REGISTRO) {
  $linea = ConvertTo-Json -Compress -Depth 3 ([pscustomobject]@{ programa = 'java'; argumentos = @($args | ForEach-Object { "$_" }); dir = (Get-Location).Path; hora = [DateTime]::UtcNow.ToString('o') })
  [System.IO.File]::AppendAllText($env:FALSO_REGISTRO, $linea + "`n", $utf8)
}
[Console]::Error.WriteLine('openjdk version "17.0.9" 2023-10-17')
[Console]::Error.WriteLine('OpenJDK Runtime Environment (build 17.0.9+9) (de mentira)')
[Console]::Error.WriteLine('OpenJDK 64-Bit Server VM (build 17.0.9+9, mixed mode) (de mentira)')
exit 0
