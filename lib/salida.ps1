# salida.ps1 - Mensajes, numeros, errores con codigo y escritura de ficheros. Solo ASCII.
# Las funciones de lib/ no llaman a exit: lanzan New-ErrorKit y el script lo traduce con Get-CodigoKit.

function Write-Info([string]$Texto) { Write-Host $Texto }

function Write-Bien([string]$Texto) { Write-Host $Texto -ForegroundColor Green }

function Write-Aviso([string]$Texto) { Write-Host ('AVISO: ' + $Texto) -ForegroundColor Yellow }

function Write-Fallo([string]$Texto) { Write-Host ('FALLO: ' + $Texto) -ForegroundColor Red }

# Un numero en cultura invariante: punto decimal y hasta 3 decimales.
function Format-Num($Valor) {
  return ([double]$Valor).ToString('0.###', [System.Globalization.CultureInfo]::InvariantCulture)
}

# Lanza una excepcion que lleva el codigo de salida del kit en Data['CodigoKit'].
function New-ErrorKit([int]$Codigo, [string]$Mensaje) {
  $e = New-Object System.Exception($Mensaje)
  $e.Data['CodigoKit'] = $Codigo
  throw $e
}

# El codigo de un error del kit (de un ErrorRecord o de una excepcion). Sin codigo, 9: un defecto del kit.
function Get-CodigoKit($Registro) {
  $ex = $Registro
  if ($Registro -is [System.Management.Automation.ErrorRecord]) { $ex = $Registro.Exception }
  while ($null -ne $ex) {
    if ($ex.Data.Contains('CodigoKit')) { return [int]$ex.Data['CodigoKit'] }
    $ex = $ex.InnerException
  }
  return 9
}

# Escribe un texto en UTF-8 sin BOM, creando la carpeta si falta. Con -Anadir, lo pone al final del fichero.
# En 5.1, Set-Content y '>' no escriben asi: por eso el kit usa solo esta funcion.
function Write-TextoUtf8([string]$Ruta, [string]$Texto, [switch]$Anadir) {
  $completa = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Ruta)
  $dir = [System.IO.Path]::GetDirectoryName($completa)
  if ($dir) { [void][System.IO.Directory]::CreateDirectory($dir) }
  $utf8 = New-Object System.Text.UTF8Encoding($false)
  if ($Anadir) { [System.IO.File]::AppendAllText($completa, $Texto, $utf8) }
  else { [System.IO.File]::WriteAllText($completa, $Texto, $utf8) }
}
