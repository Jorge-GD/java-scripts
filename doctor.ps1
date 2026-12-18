<#
.SYNOPSIS
Dice en una tabla donde gastan de mas la configuracion y las sesiones de Copilot, sin llamar a ningun modelo.

.DESCRIPTION
Es el /doctor de Copilot CLI sin modelo. Lee la configuracion de -CopilotHome (settings.json, mcp-config.json y skills) y las
sesiones de los ultimos -Dias dias (session-state/*/events.jsonl), cuenta, compara con umbrales fijos y escribe una tabla de trece
reglas (DR-01 a DR-13): Id, Estado (AVISO, BIEN u OMITIDA), el dato medido y que hacer. No llama a Copilot, no usa la red y no gasta
creditos. Solo lee: no escribe nada en -CopilotHome ni en -Repo. Nunca guarda ni escribe prompts, respuestas, argumentos ni rutas.
Las reglas de modelo (DR-02 y DR-04) piden la clave ModelosBaratos de config.local.psd1; sin ella salen OMITIDA.
Para recomendaciones con modelo (gastan creditos) usa /chronicle cost-tips y /chronicle improve.

.PARAMETER Dias
Cuantos dias de sesiones mira, de 1 a 90. Por defecto, 7.

.PARAMETER Repo
La carpeta del repo, para sumar el tamano de sus ficheros de instrucciones en DR-05. Por defecto, ninguna.

.PARAMETER CopilotHome
La carpeta de Copilot. Por defecto, la variable COPILOT_HOME y, si no existe, .copilot en tu carpeta de usuario.

.PARAMETER Salida
El fichero donde se guarda el informe. Por defecto, doctor.txt en una carpeta nueva de doctor, dentro de la carpeta de trabajo del kit.
No puede estar dentro de -CopilotHome ni de -Repo, ni por la ruta escrita ni por la real (un enlace). Lo mismo vale para la carpeta de trabajo por defecto.

.PARAMETER Sobrantes
No se usa: recoge lo que no es un parametro de este script para dar el codigo 2 y no el 1 de PowerShell.

.EXAMPLE
.\doctor.ps1

.EXAMPLE
.\doctor.ps1 -Dias 30 -Repo C:\repos\mi-proyecto -Salida C:\trabajo\doctor.txt

.NOTES
Codigos de salida:
  0  sin avisos.
  1  algun aviso.
  2  uso: un parametro o un ajuste de config.local.psd1 que no vale, o -Salida dentro de -CopilotHome o de -Repo.
  3  entorno: -CopilotHome no existe o no tiene session-state, no se pudo leer ninguna sesion o no se pudo escribir el informe.
  5  ninguna sesion en el plazo: no hay nada que contar.
  9  defecto del kit: un error inesperado. El mensaje dice donde esta el log.
Al final escribe la linea DOCTOR con los avisos, los bien y las omitidas, y la ruta del informe.
#>
[CmdletBinding(PositionalBinding = $false)]
param(
  [string]$Dias = '7',
  [string]$Repo = '',
  [string]$CopilotHome = '',
  [string]$Salida = '',
  [Parameter(ValueFromRemainingArguments = $true)][string[]]$Sobrantes = @()
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'lib/comun.ps1')

# La carpeta de Copilot: el parametro, si no COPILOT_HOME y, si no, .copilot en la carpeta del usuario.
function Get-CasaCopilot([string]$CopilotHome) {
  if ($CopilotHome -eq '') { $CopilotHome = [string]$env:COPILOT_HOME }
  if ($CopilotHome -eq '') { $CopilotHome = Join-Ruta ([Environment]::GetFolderPath('UserProfile')) '.copilot' }
  return (Get-RutaAbsoluta $CopilotHome)
}

# Los parametros de uso: lanza un error de uso (codigo 2) si alguno no vale.
function Confirm-UsoDoctor([string]$Dias, [string]$Repo, [string]$Salida) {
  if ($Dias -cnotmatch '^[0-9]{1,3}$' -or [int]$Dias -lt 1 -or [int]$Dias -gt 90) {
    New-ErrorKit -Codigo 2 -Mensaje ('-Dias debe ser un numero entero de 1 a 90 (era ' + $Dias + ').')
  }
  if ($Repo -ne '' -and -not (Test-Path -LiteralPath (Get-RutaAbsoluta $Repo) -PathType Container)) {
    New-ErrorKit -Codigo 2 -Mensaje ('-Repo no es una carpeta que existe: ' + $Repo)
  }
  if ($Salida -ne '' -and (Test-Path -LiteralPath (Get-RutaAbsoluta $Salida) -PathType Container)) {
    New-ErrorKit -Codigo 2 -Mensaje ('-Salida debe ser un fichero, no una carpeta: ' + $Salida)
  }
}

# Lanza un error de uso (codigo 2) si el informe se escribiria dentro de lo que el doctor solo lee. Cuenta la ruta escrita y la real
# (un enlace puede llevar una a otro sitio).
function Confirm-SalidaFuera([string]$Salida, [string[]]$Protegidas) {
  foreach ($protegida in @($Protegidas)) {
    $escrita = Test-RutaEscritaDentro (Get-RutaAbsoluta $Salida) (Get-RutaAbsoluta $protegida)
    $real = Test-RutaEscritaDentro (Get-RutaReal $Salida) (Get-RutaReal $protegida)
    if ($escrita -or $real) { New-ErrorKit -Codigo 2 -Mensaje '-Salida no puede estar dentro de -CopilotHome ni de -Repo, ni la ruta escrita ni la real: el doctor solo lee ahi.' }
  }
}

# El doctor entero. Devuelve el codigo de salida (0, 1 o 5); los demas los lanza New-ErrorKit.
function Invoke-FlujoDoctor([string]$Dias, [string]$Repo, [string]$CopilotHome, [string]$Salida) {
  if (@($Sobrantes).Count -gt 0) {
    New-ErrorKit -Codigo 2 -Mensaje ('Parametro desconocido: ' + (@($Sobrantes) -join ' ') + '. Mira los parametros con Get-Help .\doctor.ps1.')
  }
  $casa = Get-CasaCopilot $CopilotHome
  Confirm-UsoDoctor $Dias $Repo $Salida
  $config = Get-ConfigKit
  $repoAbsoluto = ''
  if ($Repo -ne '') { $repoAbsoluto = Get-RutaAbsoluta $Repo }
  # Sin -Salida, el informe iria a una carpeta nueva de <DirTrabajo>/doctor: se mira antes de crearla.
  $destino = $Salida
  if ($destino -eq '') { $destino = Join-Ruta (Join-Ruta $config.DirTrabajo 'doctor') 'doctor.txt' }
  Confirm-SalidaFuera $destino @($casa, $repoAbsoluto | Where-Object { $_ -ne '' })

  $dirSesiones = Join-Ruta $casa 'session-state'
  if (-not (Test-Path -LiteralPath $dirSesiones -PathType Container)) {
    New-ErrorKit -Codigo 3 -Mensaje ('-CopilotHome no existe o no tiene la carpeta session-state: ' + $casa)
  }
  $resumen = Get-ResumenSesiones -Dir $dirSesiones -Dias ([int]$Dias)
  if (@($resumen.Sesiones).Count -eq 0 -and $resumen.SesionesSinLeer -gt 0) {
    New-ErrorKit -Codigo 3 -Mensaje ('No se pudieron leer ' + $resumen.SesionesSinLeer + ' ficheros events.jsonl y no hay ninguna otra sesion de los ultimos ' + $Dias + ' dias. Mira si Copilot los tiene bloqueados o si falta permiso de lectura.')
  }
  if (@($resumen.Sesiones).Count -eq 0) {
    Write-Info ('No hay ninguna sesion de los ultimos ' + $Dias + ' dias en ' + $dirSesiones + '. Prueba con un -Dias mayor.')
    return 5
  }
  $ajustes = Get-ConfigCopilot -CopilotHome $casa -Repo $repoAbsoluto -ModelosBaratos @($config.ModelosBaratos)
  $filas = @(Get-Diagnostico -Resumen $resumen -Config $ajustes)
  $lineas = @(Format-InformeDoctor -Filas $filas -Resumen $resumen)

  if ($Salida -eq '') { $Salida = Join-Ruta (New-DirOrden 'doctor') 'doctor.txt' }
  else { $Salida = Get-RutaAbsoluta $Salida }
  try { Write-TextoUtf8 -Ruta $Salida -Texto (($lineas -join "`n") + "`n") }
  catch { New-ErrorKit -Codigo 3 -Mensaje ('No pude escribir el informe: ' + $_.Exception.Message) }
  foreach ($linea in $lineas) { Write-Info $linea }
  Write-Info ('Informe en ' + $Salida)
  if (@($filas | Where-Object { $_.Estado -eq 'AVISO' }).Count -gt 0) { return 1 }
  return 0
}

$codigo = 9
try {
  $devuelto = @(Invoke-FlujoDoctor -Dias $Dias -Repo $Repo -CopilotHome $CopilotHome -Salida $Salida)
  $codigo = [int]$devuelto[$devuelto.Count - 1]
}
catch {
  $codigo = Get-CodigoKit $_
  Write-Fallo $_.Exception.Message
  if ($codigo -eq 9) {
    try {
      $rutaLog = Join-Ruta (New-DirOrden 'doctor') 'error.log'
      Write-TextoUtf8 -Ruta $rutaLog -Texto ($_.Exception.ToString() + "`n" + $_.ScriptStackTrace + "`n")
      Write-Info ('Defecto del kit: el detalle esta en ' + $rutaLog)
    }
    catch { Write-Info 'Defecto del kit: no pude escribir el log.' }
  }
}
exit $codigo
