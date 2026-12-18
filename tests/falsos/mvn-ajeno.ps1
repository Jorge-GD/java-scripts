# mvn-ajeno.ps1 - Maven de mentira que dice lo que se le pida, para probar que el informe no copia lo que viene de fuera.
# Nunca usa la red. Solo ASCII.
#
# Variables:
#   FALSO_MVN_VERSION  lineas (separadas por |) que contesta 'mvn --version'.
#   FALSO_MVN_ERROR    lineas (separadas por |) que escribe cualquier otra llamada; sale con 1.
#   FALSO_REGISTRO     como en los demas falsos: una linea JSON por llamada.
#
# Sin esas variables es el falso de siempre (mvn.ps1, que esta en esta misma carpeta).
$utf8 = New-Object System.Text.UTF8Encoding($false)
$todos = @($args | ForEach-Object { "$_" })
if ($todos -contains '--version') {
  if ($env:FALSO_MVN_VERSION) { $env:FALSO_MVN_VERSION -split '\|' | ForEach-Object { $_ }; exit 0 }
}
elseif ($env:FALSO_MVN_ERROR) {
  if ($env:FALSO_REGISTRO) {
    $linea = ConvertTo-Json -Compress -Depth 3 ([pscustomobject]@{ programa = 'mvn'; argumentos = @($todos); dir = (Get-Location).Path; hora = [DateTime]::UtcNow.ToString('o') })
    [System.IO.File]::AppendAllText($env:FALSO_REGISTRO, $linea + "`n", $utf8)
  }
  $env:FALSO_MVN_ERROR -split '\|' | ForEach-Object { $_ }
  exit 1
}
& (Join-Path $PSScriptRoot 'mvn.ps1') @args
exit $LASTEXITCODE
