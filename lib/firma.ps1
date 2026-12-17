# firma.ps1 - La firma de un fallo: un hash que no cambia con la ruta, la hora ni los numeros de linea. Solo ASCII.
# Sirve para saber si dos intentos fallan por lo mismo. Adaptado de la firma del guardian de bucles de otro proyecto del autor.

# Una linea sin lo que cambia de una ejecucion a otra.
function ConvertTo-LineaNormal([string]$Linea, [string]$Repo) {
  $raiz = (Get-RutaAbsoluta $Repo).TrimEnd('/', '\')
  $l = $Linea
  foreach ($variante in @($raiz, $raiz.Replace('\', '/'))) {
    $l = $l.Replace($variante, '<repo>')
  }
  $l = [regex]::Replace($l, ':\[\d+,\d+\]', ':[n,n]')
  $l = [regex]::Replace($l, '\.java:\d+\)', '.java:n)')
  $l = [regex]::Replace($l, '0x[0-9a-fA-F]+', '0x')
  $l = [regex]::Replace($l, '\d{4}-\d{2}-\d{2}[T ]\d{2}:\d{2}:\d{2}(?:[.,]\d+)?(?:Z|[+-]\d{2}:?\d{2})?', '<ts>')
  $l = [regex]::Replace($l, '(?<![\w.])\d+(?:\.\d+)?\s*(?:sec|s)\b', '<t>')
  $l = [regex]::Replace($l, '@[0-9a-fA-F]{6,}', '@h')
  return ([regex]::Replace($l, '\s+', ' ')).Trim()
}

# La firma de un fallo: normaliza cada linea, quita duplicados, ordena (ordinal), une con \n y da el SHA-256 en 64 hex minusculas.
function Get-FirmaFallo([string[]]$Lineas, [string]$Repo) {
  $unicas = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::Ordinal)
  foreach ($linea in @($Lineas)) {
    $n = ConvertTo-LineaNormal -Linea ([string]$linea) -Repo $Repo
    if ($n -ne '') { [void]$unicas.Add($n) }
  }
  $ordenadas = [string[]]@($unicas)
  [System.Array]::Sort($ordenadas, [System.StringComparer]::Ordinal)
  return (Get-Sha256Texto ($ordenadas -join "`n"))
}
