# veredicto.ps1 - El ultimo veredicto del build de un repo, guardado con la huella del arbol sobre el que se dio (contrato 5.8). Solo ASCII.
# Vive en <DirTrabajo>/repos/<id>/veredicto.txt, con lineas clave=valor: huella, estado, fecha (ISO UTC) y resumen.

function Get-RutaVeredicto([string]$Repo) {
  return (Join-Path (Get-DirRepoTrabajo -Repo $Repo) 'veredicto.txt')
}

# Guarda el veredicto de un repo y pisa el anterior. El resumen se queda en una sola linea.
function Save-Veredicto([string]$Repo, [string]$Huella, [string]$Estado, [string]$Resumen) {
  $unaLinea = ($Resumen -replace '\s*[\r\n]+\s*', ' ').Trim()
  $fecha = [DateTime]::UtcNow.ToString("yyyy-MM-dd'T'HH:mm:ss'Z'", [System.Globalization.CultureInfo]::InvariantCulture)
  $texto = 'huella=' + $Huella + "`n" + 'estado=' + $Estado + "`n" + 'fecha=' + $fecha + "`n" + 'resumen=' + $unaLinea + "`n"
  Write-TextoUtf8 -Ruta (Get-RutaVeredicto -Repo $Repo) -Texto $texto
}

# El veredicto guardado de un repo: { Huella; Estado; Fecha; Resumen }, o $null si no hay o no se entiende.
function Get-Veredicto([string]$Repo) {
  $ruta = Get-RutaVeredicto -Repo $Repo
  if (-not (Test-Path -LiteralPath $ruta -PathType Leaf)) { return $null }
  $valores = @{}
  foreach ($linea in @((Read-TextoFichero -Ruta $ruta) -split '\r?\n')) {
    $i = $linea.IndexOf('=')
    if ($i -lt 1) { continue }
    $valores[$linea.Substring(0, $i)] = $linea.Substring($i + 1)
  }
  if (-not $valores.ContainsKey('huella') -or -not $valores.ContainsKey('estado')) { return $null }
  $fecha = ''
  if ($valores.ContainsKey('fecha')) { $fecha = [string]$valores['fecha'] }
  $resumen = ''
  if ($valores.ContainsKey('resumen')) { $resumen = [string]$valores['resumen'] }
  return [pscustomobject]@{ Huella = [string]$valores['huella']; Estado = [string]$valores['estado']; Fecha = $fecha; Resumen = $resumen }
}
