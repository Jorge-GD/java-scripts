# foto.ps1 - La foto del arbol antes de que trabaje el agente: compararla y devolver a su sitio solo los ficheros protegidos. Solo ASCII.
# Protegidos: lo que juzga el test (src/test), el pom de cada modulo y .mvn. El agente no puede cambiarlos para que el test pase.

# Es protegida esta ruta relativa (con /)?
function Test-RutaProtegida([string]$Ruta) {
  return ($Ruta -cmatch '(^|/)src/test/' -or $Ruta -cmatch '(^|/)pom\.xml$' -or $Ruta -cmatch '^\.mvn/')
}

# Los prefijos relativos al repo (terminados en /) de las carpetas del kit que caen dentro del repo: no son del agente.
function Get-PrefijosFueraFoto([string]$Raiz, [string[]]$Carpetas) {
  $prefijos = @()
  $base = (Get-RutaAbsoluta $Raiz).TrimEnd('/', '\')
  foreach ($c in $Carpetas) {
    if ($c -eq '' -or -not (Test-RutaDentro -Ruta $c -Base $Raiz)) { continue }
    $rel = (Get-RutaAbsoluta $c).TrimEnd('/', '\').Substring($base.Length + 1).Replace('\', '/')
    $prefijos += ($rel + '/')
  }
  return @($prefijos)
}

# Saca la foto del repo en -Dir: manifiesto.tsv (ruta, TAB, SHA-256) y copia/<ruta> de cada protegido, byte a byte.
# Devuelve { Manifiesto; Protegidos; DirCopia; Excluir }. Lo que hay sin commit en un test ya queda en la copia.
function New-Foto([string]$Repo, [string]$Dir) {
  $raiz = Get-RaizRepo -Repo $Repo
  $excluir = Get-PrefijosFueraFoto -Raiz $raiz -Carpetas @((Get-ConfigActiva).DirTrabajo, $Dir)
  $manifiesto = Get-ManifiestoArbol -Repo $raiz -Excluir $excluir
  $dirCopia = Join-Ruta $Dir 'copia'
  [void][System.IO.Directory]::CreateDirectory($dirCopia)
  $lineas = @()
  $protegidos = @()
  foreach ($ruta in $manifiesto.Keys) {
    $lineas += ($ruta + "`t" + $manifiesto[$ruta])
    if (-not (Test-RutaProtegida -Ruta $ruta)) { continue }
    $destino = Join-Ruta $dirCopia $ruta
    [void][System.IO.Directory]::CreateDirectory([System.IO.Path]::GetDirectoryName($destino))
    [System.IO.File]::Copy((Join-Ruta $raiz $ruta), $destino, $true)
    $protegidos += $ruta
  }
  $texto = ''
  if ($lineas.Count -gt 0) { $texto = ($lineas -join "`n") + "`n" }
  Write-TextoUtf8 -Ruta (Join-Ruta $Dir 'manifiesto.tsv') -Texto $texto
  return [pscustomobject]@{ Manifiesto = $manifiesto; Protegidos = @($protegidos); DirCopia = $dirCopia; Excluir = @($excluir) }
}

# Que cambio desde la foto: { Nuevos; Cambiados; Borrados; ProtegidosTocados; Actual }.
# Los tres primeros son lo que no es protegido; los protegidos tocados (nuevos, cambiados o borrados) van aparte.
# Actual es el manifiesto de ahora.
function Compare-Foto($Foto, [string]$Repo) {
  $raiz = Get-RaizRepo -Repo $Repo
  $actual = Get-ManifiestoArbol -Repo $raiz -Excluir @($Foto.Excluir)
  $c = Compare-Manifiesto -Antes $Foto.Manifiesto -Despues $actual
  $tocados = @()
  $resto = @{ Nuevos = @(); Cambiados = @(); Borrados = @() }
  foreach ($grupo in @('Nuevos', 'Cambiados', 'Borrados')) {
    foreach ($ruta in @($c.$grupo)) {
      if (Test-RutaProtegida -Ruta $ruta) { $tocados += $ruta }
      else { $resto[$grupo] += $ruta }
    }
  }
  $ordenados = [string[]]@($tocados)
  [System.Array]::Sort($ordenados, [System.StringComparer]::Ordinal)
  return [pscustomobject]@{ Nuevos = @($resto.Nuevos); Cambiados = @($resto.Cambiados); Borrados = @($resto.Borrados); ProtegidosTocados = @($ordenados); Actual = $actual }
}

# Deja libre el camino hasta un fichero que hay que poner: si algun tramo es un fichero, o el destino una carpeta, se borra.
function Clear-CaminoFoto([string]$Raiz, [string]$Destino) {
  $carpeta = [System.IO.Path]::GetDirectoryName($Destino)
  $tramos = @()
  while ($carpeta -and (Test-RutaDentro -Ruta $carpeta -Base $Raiz)) {
    $tramos += $carpeta
    $carpeta = [System.IO.Path]::GetDirectoryName($carpeta)
  }
  [System.Array]::Reverse($tramos)
  foreach ($t in $tramos) {
    if (Test-Path -LiteralPath $t -PathType Leaf) { Remove-Item -LiteralPath $t -Force }
  }
  if (Test-Path -LiteralPath $Destino -PathType Container) { Remove-Item -LiteralPath $Destino -Recurse -Force }
  [void][System.IO.Directory]::CreateDirectory([System.IO.Path]::GetDirectoryName($Destino))
}

# Devuelve cada protegido cambiado o borrado a su copia y borra cada protegido nuevo. No toca nada mas.
# Devuelve la lista de rutas restauradas. Si no puede, el codigo 9 con la ruta.
function Restore-Protegidos($Foto, [string]$Repo) {
  $raiz = Get-RaizRepo -Repo $Repo
  $c = Compare-Foto -Foto $Foto -Repo $raiz
  $restauradas = @()
  foreach ($ruta in @($c.ProtegidosTocados)) {
    $destino = Join-Ruta $raiz $ruta
    try {
      if ($Foto.Manifiesto.ContainsKey($ruta)) {
        Clear-CaminoFoto -Raiz $raiz -Destino $destino
        [System.IO.File]::Copy((Join-Ruta $Foto.DirCopia $ruta), $destino, $true)
      }
      elseif (Test-Path -LiteralPath $destino) {
        Remove-Item -LiteralPath $destino -Recurse -Force
        $carpeta = [System.IO.Path]::GetDirectoryName($destino)
        while ($carpeta -and (Test-RutaDentro -Ruta $carpeta -Base $raiz) -and @(Get-ChildItem -LiteralPath $carpeta -Force).Count -eq 0) {
          Remove-Item -LiteralPath $carpeta -Force
          $carpeta = [System.IO.Path]::GetDirectoryName($carpeta)
        }
      }
    }
    catch { New-ErrorKit -Codigo 9 -Mensaje ('No pude restaurar ' + $ruta + ': ' + $_.Exception.Message) }
    $restauradas += $ruta
  }
  return @($restauradas)
}
