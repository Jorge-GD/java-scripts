# arbol.ps1 - Rutas, manifiesto de un arbol de trabajo y su huella. Solo ASCII.

# La ruta absoluta y normalizada (sin .. ni .) de una ruta, sin que exista.
function Get-RutaAbsoluta([string]$Ruta) {
  return [System.IO.Path]::GetFullPath($ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Ruta))
}

# Une una base y una ruta relativa con / (en Windows las pasa a \).
function Join-Ruta([string]$Base, [string]$Rel) {
  $sep = [string][System.IO.Path]::DirectorySeparatorChar
  return (Join-Path $Base $Rel.Replace('/', $sep))
}

# Esta Ruta estrictamente dentro de Base? Una ruta igual a la base no cuenta. En Windows no distingue mayusculas.
function Test-RutaDentro([string]$Ruta, [string]$Base) {
  $sep = [string][System.IO.Path]::DirectorySeparatorChar
  $r = (Get-RutaAbsoluta $Ruta).TrimEnd('/', '\')
  $b = (Get-RutaAbsoluta $Base).TrimEnd('/', '\')
  $modo = [System.StringComparison]::Ordinal
  if (Test-EsWindows) { $modo = [System.StringComparison]::OrdinalIgnoreCase }
  return $r.StartsWith($b + $sep, $modo)
}

# El SHA-256 de un texto en UTF-8, en 64 hex en minusculas.
function Get-Sha256Texto([string]$Texto) {
  $sha = [System.Security.Cryptography.SHA256]::Create()
  try { $bytes = $sha.ComputeHash([System.Text.Encoding]::UTF8.GetBytes($Texto)) }
  finally { $sha.Dispose() }
  return ((@($bytes | ForEach-Object { $_.ToString('x2') })) -join '')
}

# Un diccionario ordinal de ruta relativa (con /) a SHA-256 de todo lo que git ve en el arbol: lo que sigue y lo nuevo no ignorado.
# Salta lo que ya no existe y lo que no es un fichero. -Excluir son prefijos de ruta que quedan fuera.
function Get-ManifiestoArbol([string]$Repo, [string[]]$Excluir = @()) {
  $raizRepo = Get-RaizRepo -Repo $Repo
  $r = Invoke-Git -Repo $raizRepo -Argumentos @('ls-files', '-co', '--exclude-standard', '-z')
  if ($r.Codigo -ne 0) { New-ErrorKit -Codigo 3 -Mensaje ('git no pudo listar los ficheros de ' + $raizRepo + ': ' + $r.Errores.Trim()) }
  $manifiesto = New-Object 'System.Collections.Generic.SortedDictionary[string,string]' ([System.StringComparer]::Ordinal)
  foreach ($ruta in @($r.Salida -split [string][char]0)) {
    if ($ruta -eq '') { continue }
    $fuera = $false
    foreach ($e in $Excluir) { if ($e -ne '' -and $ruta.StartsWith($e, [System.StringComparison]::Ordinal)) { $fuera = $true } }
    if ($fuera) { continue }
    $abs = Join-Ruta $raizRepo $ruta
    if (-not (Test-Path -LiteralPath $abs -PathType Leaf)) { continue }
    $manifiesto[$ruta] = (Get-FileHash -LiteralPath $abs -Algorithm SHA256).Hash.ToLowerInvariant()
  }
  return $manifiesto
}

# La huella de un manifiesto: SHA-256 de las lineas ruta<TAB>sha en orden ordinal, unidas con \n.
function Get-HuellaArbol($Manifiesto) {
  $claves = [string[]]@($Manifiesto.Keys)
  [System.Array]::Sort($claves, [System.StringComparer]::Ordinal)
  $lineas = @()
  foreach ($k in $claves) { $lineas += ($k + "`t" + $Manifiesto[$k]) }
  return (Get-Sha256Texto ($lineas -join "`n"))
}

# Que cambia entre dos manifiestos: { Nuevos; Cambiados; Borrados }, cada lista en orden ordinal.
function Compare-Manifiesto($Antes, $Despues) {
  $nuevos = @()
  $cambiados = @()
  $borrados = @()
  foreach ($k in $Despues.Keys) {
    if (-not $Antes.ContainsKey($k)) { $nuevos += $k }
    elseif ($Antes[$k] -ne $Despues[$k]) { $cambiados += $k }
  }
  foreach ($k in $Antes.Keys) {
    if (-not $Despues.ContainsKey($k)) { $borrados += $k }
  }
  return [pscustomobject]@{ Nuevos = @($nuevos); Cambiados = @($cambiados); Borrados = @($borrados) }
}
