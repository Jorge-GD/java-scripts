# gh.ps1 - gh de mentira para las pruebas. Nunca usa la red. Solo ASCII.
#
# Variables:
#   FALSO_GH        lista de guiones separada por comas: la llamada n usa el elemento n y repite el ultimo (por defecto 'sesion').
#   FALSO_ESTADO    carpeta del contador (gh.n).
#   FALSO_REGISTRO  fichero donde cada llamada anade una linea JSON: programa, argumentos, dir y hora.
#
# Guiones:
#   version         cualquier orden contesta una version y sale con 0.
#   sesion          'auth status' dice que hay sesion; las demas ordenes contestan {} y salen con 0.
#   sin-sesion      cualquier orden dice que no hay sesion y sale con 1.
#   checks:<fichero>   'pr checks' escribe el JSON de ese fichero y sale con 0; las demas contestan {}.
#   checks-cod:<codigo>:<fichero>   como checks, pero sale con ese codigo (gh sale con 1 si hay un rojo y con 8 si hay uno pendiente).
#   sin-checks      'pr checks' dice 'no checks reported' y sale con 1; las demas contestan {}.
#   log:<fichero>   'run view' escribe el texto de ese fichero y sale con 0; las demas contestan {}.
# '--version' contesta una version y no cuenta como llamada de guion. Un guion desconocido sale con 99.
$ErrorActionPreference = 'Stop'
$utf8 = New-Object System.Text.UTF8Encoding($false)
$aqui = (Get-Location).Path

if ($env:FALSO_REGISTRO) {
  $linea = ConvertTo-Json -Compress -Depth 3 ([pscustomobject]@{ programa = 'gh'; argumentos = @($args | ForEach-Object { "$_" }); dir = $aqui; hora = [DateTime]::UtcNow.ToString('o') })
  [System.IO.File]::AppendAllText($env:FALSO_REGISTRO, $linea + "`n", $utf8)
}
if ($args -contains '--version') { 'gh version 2.0.0 (de mentira)'; exit 0 }

$n = 1
if ($env:FALSO_ESTADO) {
  [void](New-Item -ItemType Directory -Path $env:FALSO_ESTADO -Force)
  $contador = Join-Path $env:FALSO_ESTADO 'gh.n'
  if (Test-Path -LiteralPath $contador) { $n = [int][System.IO.File]::ReadAllText($contador).Trim() + 1 }
  [System.IO.File]::WriteAllText($contador, "$n", $utf8)
}
$lista = @(("$env:FALSO_GH" -split ',') | Where-Object { $_.Trim() -ne '' } | ForEach-Object { $_.Trim() })
if ($lista.Count -eq 0) { $lista = @('sesion') }
$guion = $lista[[Math]::Min($n, $lista.Count) - 1]

$orden = ''
if (@($args).Count -ge 2) { $orden = "$($args[0]) $($args[1])" }

if ($guion -eq 'version') { 'gh version 2.0.0 (de mentira)'; exit 0 }
if ($guion -eq 'sin-sesion') {
  [Console]::Error.WriteLine('You are not logged into any GitHub hosts. To log in, run: gh auth login')
  exit 1
}
if ($guion -eq 'sesion') {
  if ($orden -eq 'auth status') { 'Logged in to github.com account usuario-prueba'; exit 0 }
  '{}'
  exit 0
}
if ($guion -eq 'sin-checks') {
  if ($orden -eq 'pr checks') { [Console]::Error.WriteLine("no checks reported on the 'prueba' branch"); exit 1 }
  '{}'
  exit 0
}
if ($guion.StartsWith('checks:')) {
  if ($orden -eq 'pr checks') { [System.IO.File]::ReadAllText($guion.Substring(7), $utf8); exit 0 }
  '{}'
  exit 0
}
if ($guion.StartsWith('checks-cod:')) {
  $resto = $guion.Substring(11)
  $corte = $resto.IndexOf(':')
  $codigo = [int]$resto.Substring(0, $corte)
  if ($orden -eq 'pr checks') { [System.IO.File]::ReadAllText($resto.Substring($corte + 1), $utf8); exit $codigo }
  '{}'
  exit 0
}
if ($guion.StartsWith('log:')) {
  if ($orden -eq 'run view') { [System.IO.File]::ReadAllText($guion.Substring(4), $utf8); exit 0 }
  '{}'
  exit 0
}
"[ERROR] guion desconocido del falso: $guion"
exit 99
