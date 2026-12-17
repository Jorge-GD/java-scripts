# pom.ps1 - El parent de un pom.xml y la comparacion de versiones (contrato 5.8). Solo ASCII.

# El primer <parent> de un pom: { ArtifactId; Version; LineaVersion }. $null si no hay <parent> o le falta el artifactId o la <version>.
# Los comentarios XML no cuentan.
function Get-ParentPom([string]$Texto) {
  if ([string]::IsNullOrEmpty($Texto)) { return $null }
  $limpio = Remove-ComentariosXml $Texto
  $bloque = [regex]::Match($limpio, '<parent>([\s\S]*?)</parent>')
  if (-not $bloque.Success) { return $null }
  $cuerpo = $bloque.Groups[1].Value
  $artefacto = [regex]::Match($cuerpo, '<artifactId>\s*([^<\s]+)\s*</artifactId>')
  $version = [regex]::Match($cuerpo, '<version>\s*([^<\s]+)\s*</version>')
  if (-not $artefacto.Success -or -not $version.Success) { return $null }
  $linea = Get-NumeroLinea $limpio ($bloque.Groups[1].Index + $version.Index)
  return [pscustomobject]@{ ArtifactId = $artefacto.Groups[1].Value; Version = $version.Groups[1].Value; LineaVersion = $linea }
}

# Los segmentos numericos de una version: la parte '1.2.3' del principio, sin sufijos como -SNAPSHOT o .RELEASE.
function Get-SegmentosVersion([string]$Version) {
  $m = [regex]::Match($Version.Trim(), '^\d+(?:\.\d+)*')
  $lista = @()
  if (-not $m.Success) { return $lista }
  foreach ($s in @($m.Value -split '\.')) {
    $n = [long]0
    if (-not [long]::TryParse($s, [System.Globalization.NumberStyles]::None, [System.Globalization.CultureInfo]::InvariantCulture, [ref]$n)) { $n = [long]::MaxValue }
    $lista += $n
  }
  return $lista
}

# Compara dos versiones por segmentos numericos: -1, 0 o 1. Antes de comparar quita el sufijo (-SNAPSHOT, .RELEASE...),
# y un segmento que falta vale 0 (3.1 = 3.1.0).
function Compare-Version([string]$A, [string]$B) {
  $sa = @(Get-SegmentosVersion $A)
  $sb = @(Get-SegmentosVersion $B)
  $largo = [Math]::Max($sa.Count, $sb.Count)
  for ($i = 0; $i -lt $largo; $i++) {
    $x = [long]0
    $y = [long]0
    if ($i -lt $sa.Count) { $x = $sa[$i] }
    if ($i -lt $sb.Count) { $y = $sb[$i] }
    if ($x -lt $y) { return -1 }
    if ($x -gt $y) { return 1 }
  }
  return 0
}

# Es una version numerica? Empieza por cifras separadas por puntos (2.7.0, 3, 10.0.1) y solo admite detras un sufijo como
# -SNAPSHOT, -RC1 o .RELEASE. 'latest', 'v3.0', '2.x', '1..2' o '${revision}' no valen.
function Test-VersionNumerica([string]$Version) {
  return ($Version.Trim() -cmatch '^\d+(\.\d+)*(-[A-Za-z0-9][A-Za-z0-9.-]*|\.(?i:RELEASE|FINAL|GA|SNAPSHOT|BUILD-SNAPSHOT|M\d+|RC\d+))?\z')
}
