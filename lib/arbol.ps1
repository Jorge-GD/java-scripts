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

# La ruta con los enlaces simbolicos resueltos, aunque no exista del todo: resuelve el tramo que existe y deja el resto como esta.
# Sigue como mucho 40 enlaces. En un ciclo, o si no se puede leer un enlace, deja la ruta absoluta tal cual.
function Get-RutaReal([string]$Ruta) {
  $actual = Get-RutaAbsoluta $Ruta
  $sep = [string][System.IO.Path]::DirectorySeparatorChar
  for ($vuelta = 0; $vuelta -lt 40; $vuelta++) {
    $raiz = [System.IO.Path]::GetPathRoot($actual)
    $partes = @($actual.Substring($raiz.Length) -split [regex]::Escape($sep) | Where-Object { $_ -ne '' })
    $acumulada = $raiz
    $seguir = $false
    for ($i = 0; $i -lt $partes.Count; $i++) {
      $siguiente = Join-Path $acumulada $partes[$i]
      $destino = ''
      try {
        if (([System.IO.File]::GetAttributes($siguiente) -band [System.IO.FileAttributes]::ReparsePoint) -ne 0) {
          $destino = [string]@((Get-Item -LiteralPath $siguiente -Force).Target)[0]
        }
      }
      catch { $destino = '' }
      if ($destino -ne '') {
        if (-not [System.IO.Path]::IsPathRooted($destino)) { $destino = Join-Path $acumulada $destino }
        $resto = @($partes | Select-Object -Skip ($i + 1))
        $actual = Get-RutaAbsoluta $destino
        foreach ($r in $resto) { $actual = Join-Path $actual $r }
        $actual = Get-RutaAbsoluta $actual
        $seguir = $true
        break
      }
      $acumulada = $siguiente
    }
    if (-not $seguir) { return $actual }
  }
  return $actual
}

# Esta Ruta, tal como esta escrita, estrictamente dentro de Base? Compara solo el texto de las dos rutas, sin resolver enlaces.
# Una ruta igual a la base no cuenta. En Windows no distingue mayusculas.
function Test-RutaEscritaDentro([string]$Ruta, [string]$Base) {
  $sep = [string][System.IO.Path]::DirectorySeparatorChar
  $modo = [System.StringComparison]::Ordinal
  if (Test-EsWindows) { $modo = [System.StringComparison]::OrdinalIgnoreCase }
  return $Ruta.TrimEnd('/', '\').StartsWith($Base.TrimEnd('/', '\') + $sep, $modo)
}

# Esta Ruta estrictamente dentro de Base? Una ruta igual a la base no cuenta. En Windows no distingue mayusculas.
# Cuenta el texto y tambien las rutas reales: una ruta que sale de Base por un enlace simbolico no esta dentro.
function Test-RutaDentro([string]$Ruta, [string]$Base) {
  foreach ($par in @(@((Get-RutaAbsoluta $Ruta), (Get-RutaAbsoluta $Base)), @((Get-RutaReal $Ruta), (Get-RutaReal $Base)))) {
    if (-not (Test-RutaEscritaDentro $par[0] $par[1])) { return $false }
  }
  return $true
}

# El SHA-256 de un texto en UTF-8, en 64 hex en minusculas.
function Get-Sha256Texto([string]$Texto) {
  $sha = [System.Security.Cryptography.SHA256]::Create()
  try { $bytes = $sha.ComputeHash([System.Text.Encoding]::UTF8.GetBytes($Texto)) }
  finally { $sha.Dispose() }
  return ((@($bytes | ForEach-Object { $_.ToString('x2') })) -join '')
}

# El SHA-256 de un fichero en 64 hex en minusculas, o '' si no hay nada que leer: no existe, es una carpeta o un enlace simbolico
# roto o que no se puede abrir. Un fichero que existe y no se puede leer (sin permiso) da el codigo 3 y nombra el fichero.
function Get-Sha256Fichero([string]$Ruta) {
  if (-not [System.IO.File]::Exists($Ruta)) { return '' }
  $sha = [System.Security.Cryptography.SHA256]::Create()
  try {
    $flujo = [System.IO.File]::Open($Ruta, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::ReadWrite)
    try { $bytes = $sha.ComputeHash($flujo) }
    finally { $flujo.Dispose() }
  }
  catch {
    $causa = $_.Exception
    if ($null -ne $causa.InnerException) { $causa = $causa.InnerException }
    if ($causa -is [System.IO.FileNotFoundException] -or $causa -is [System.IO.DirectoryNotFoundException]) { return '' }
    $esEnlace = $false
    try { $esEnlace = (([System.IO.File]::GetAttributes($Ruta) -band [System.IO.FileAttributes]::ReparsePoint) -ne 0) } catch { $esEnlace = $false }
    if ($esEnlace) { return '' }
    New-ErrorKit -Codigo 3 -Mensaje ('No puedo leer el fichero ' + $Ruta + ': ' + $causa.Message)
  }
  finally { $sha.Dispose() }
  return ((@($bytes | ForEach-Object { $_.ToString('x2') })) -join '')
}

# Es esta ruta un enlace (simbolico o de union), aunque este roto o apunte a una carpeta? No lo sigue.
function Test-EsEnlace([string]$Ruta) {
  try { return (([int][System.IO.File]::GetAttributes($Ruta) -band [int][System.IO.FileAttributes]::ReparsePoint) -ne 0) }
  catch { return $false }
}

# Quita un enlace sin tocar a lo que apunta. En Windows un enlace a una carpeta se quita como carpeta (sin recursion: en 5.1 un
# borrado recursivo por una union borra el destino); fuera de Windows todo enlace se quita como fichero.
function Remove-Enlace([string]$Ruta) {
  $esCarpeta = (([int][System.IO.File]::GetAttributes($Ruta) -band [int][System.IO.FileAttributes]::Directory) -ne 0)
  if ($esCarpeta -and (Test-EsWindows)) { [System.IO.Directory]::Delete($Ruta, $false) }
  else { [System.IO.File]::Delete($Ruta) }
}

# Borra lo que haya en una ruta (fichero, carpeta con todo lo suyo o enlace) sin seguir nunca un enlace. Si no hay nada, no hace nada.
function Remove-EntradaSegura([string]$Ruta) {
  if (Test-EsEnlace $Ruta) { Remove-Enlace $Ruta; return }
  if ([System.IO.Directory]::Exists($Ruta)) {
    foreach ($hijo in @([System.IO.Directory]::EnumerateFileSystemEntries($Ruta))) { Remove-EntradaSegura $hijo }
    [System.IO.Directory]::Delete($Ruta, $false)
  }
  elseif ([System.IO.File]::Exists($Ruta)) {
    if (Test-EsWindows) { [System.IO.File]::SetAttributes($Ruta, [System.IO.FileAttributes]::Normal) }
    [System.IO.File]::Delete($Ruta)
  }
}

# Un diccionario ordinal de ruta relativa (con /) a SHA-256 de todo lo que git ve en el arbol: lo que sigue y lo nuevo no ignorado.
# Salta lo que ya no existe, lo que no es un fichero y los enlaces simbolicos rotos o a carpetas. -Excluir son prefijos de ruta que quedan fuera.
# -Omitir es una expresion regular: las rutas que casan quedan fuera sin leerlas.
function Get-ManifiestoArbol([string]$Repo, [string[]]$Excluir = @(), [regex]$Omitir = $null) {
  $raizRepo = Get-RaizRepo -Repo $Repo
  $r = Invoke-Git -Repo $raizRepo -Argumentos @('ls-files', '-co', '--exclude-standard', '-z')
  if ($r.Codigo -ne 0) { New-ErrorKit -Codigo 3 -Mensaje ('git no pudo listar los ficheros de ' + $raizRepo + ': ' + $r.Errores.Trim()) }
  $manifiesto = New-Object 'System.Collections.Generic.SortedDictionary[string,string]' ([System.StringComparer]::Ordinal)
  foreach ($ruta in @($r.Salida -split [string][char]0)) {
    if ($ruta -eq '') { continue }
    $fuera = $false
    foreach ($e in $Excluir) { if ($e -ne '' -and $ruta.StartsWith($e, [System.StringComparison]::Ordinal)) { $fuera = $true } }
    if ($fuera) { continue }
    if ($null -ne $Omitir -and $Omitir.IsMatch($ruta)) { continue }
    $sha = Get-Sha256Fichero (Join-Ruta $raizRepo $ruta)
    if ($sha -eq '') { continue }
    $manifiesto[$ruta] = $sha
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

# Que cambia entre dos manifiestos: { Nuevos; Cambiados; Borrados }, cada lista en orden ordinal. Un valor que solo cambia de mayusculas cuenta.
function Compare-Manifiesto($Antes, $Despues) {
  $nuevos = @()
  $cambiados = @()
  $borrados = @()
  foreach ($k in $Despues.Keys) {
    if (-not $Antes.ContainsKey($k)) { $nuevos += $k }
    elseif ($Antes[$k] -cne $Despues[$k]) { $cambiados += $k }
  }
  foreach ($k in $Antes.Keys) {
    if (-not $Despues.ContainsKey($k)) { $borrados += $k }
  }
  return [pscustomobject]@{ Nuevos = @($nuevos); Cambiados = @($cambiados); Borrados = @($borrados) }
}
