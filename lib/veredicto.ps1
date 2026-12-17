# veredicto.ps1 - El ultimo veredicto del build de un repo, guardado con la huella del arbol sobre el que se dio (contrato 5.8). Solo ASCII.
# Vive en <DirTrabajo>/repos/<id>/veredicto.txt, con lineas clave=valor: huella, estado, fecha (ISO UTC) y resumen.
# La huella son 64 hex: los 48 primeros son los de la huella del arbol (sin lo que cuelga de target/) y los 16 ultimos, los de los
# argumentos de Maven y MAVEN_OPTS. Sigue siendo un SHA de 64 hex, y asi se puede decir si lo que cambio fue el arbol o el contexto.

# El manifiesto del arbol sin nada que cuelgue de una carpeta target/ (en cualquier nivel): lo que escribe el build ahi no cuenta como
# un cambio del arbol, aunque git no ignore target/.
function Get-ManifiestoBuild([string]$Repo) {
  $todo = Get-ManifiestoArbol -Repo $Repo
  $manifiesto = New-Object 'System.Collections.Generic.SortedDictionary[string,string]' ([System.StringComparer]::Ordinal)
  foreach ($ruta in $todo.Keys) {
    if ($ruta -cnotmatch '(^|/)target/') { $manifiesto[$ruta] = $todo[$ruta] }
  }
  return $manifiesto
}

# La huella de un veredicto: 48 hex del arbol y 16 hex del contexto (los argumentos de Maven, uno por linea, y MAVEN_OPTS).
# Asi un veredicto no sigue vigente con otros argumentos ni con otro MAVEN_OPTS.
function Get-HuellaVeredicto($Manifiesto, [string[]]$ArgsMaven, [string]$MavenOpts) {
  $contexto = Get-Sha256Texto ((@($ArgsMaven) -join "`n") + "`n--`n" + $MavenOpts)
  return ((Get-HuellaArbol $Manifiesto).Substring(0, 48) + $contexto.Substring(0, 16))
}

# Dos huellas de veredicto tienen la misma parte del arbol? (Una huella corta o rota no es de ningun arbol.)
function Test-MismoArbolHuella([string]$A, [string]$B) {
  return ($A.Length -ge 48 -and $B.Length -ge 48 -and $A.Substring(0, 48) -ceq $B.Substring(0, 48))
}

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
