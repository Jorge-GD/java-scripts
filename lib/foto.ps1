# foto.ps1 - La foto del arbol antes de que trabaje el agente: compararla y devolver a su sitio solo los ficheros protegidos. Solo ASCII.
# Protegidos: lo que juzga el test (src/test), el pom de cada modulo, .mvn y el wrapper de Maven (mvnw y mvnw.cmd en la raiz).
# El agente no puede cambiarlos para que el test pase. Se buscan en el disco y no en git: tambien cuentan los que git ignora y los enlaces.

# Las carpetas que el recorrido no abre: la de git y las dependencias de otros lenguajes, que no juzgan ningun test.
$script:CarpetasSinProtegidos = @('.git', 'node_modules')

# La expresion de las rutas protegidas (relativas, con /). En Windows no distingue mayusculas.
function Get-RegexProtegidas {
  $opciones = [System.Text.RegularExpressions.RegexOptions]::CultureInvariant
  if (Test-EsWindows) { $opciones = $opciones -bor [System.Text.RegularExpressions.RegexOptions]::IgnoreCase }
  return (New-Object System.Text.RegularExpressions.Regex('(^|/)src/test(/|$)|(^|/)pom\.xml$|^\.mvn(/|$)|^mvnw(\.cmd)?$', $opciones))
}

# Es protegida esta ruta relativa (con /)?
function Test-RutaProtegida([string]$Ruta) {
  return (Get-RegexProtegidas).IsMatch($Ruta)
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

# A donde apunta un enlace, tal como esta escrito en el enlace. Vacio si no se puede leer.
function Get-DestinoEnlace([string]$Ruta) {
  try { return [string]@((Get-Item -LiteralPath $Ruta -Force).Target)[0] }
  catch { return '' }
}

# Recorre el disco (sin git y sin seguir ningun enlace) y apunta lo protegido: { Entradas; Carpetas; Opacas }.
# Entradas: ruta relativa a SHA-256, a 'ilegible' si el fichero no se puede leer, o a 'enlace:<destino>' si es un enlace.
# Carpetas: las carpetas reales que hay (relativas). Opacas: las que no se pueden abrir; con -Opacas, las de la foto, que se saltan.
function Get-EntradasProtegidas([string]$Raiz, [string[]]$Excluir = @(), $Opacas = $null) {
  $regex = Get-RegexProtegidas
  $ordinal = [System.StringComparer]::Ordinal
  $entradas = New-Object 'System.Collections.Generic.SortedDictionary[string,string]' $ordinal
  $carpetas = New-Object 'System.Collections.Generic.HashSet[string]' $ordinal
  $opacas = New-Object 'System.Collections.Generic.HashSet[string]' $ordinal
  $pila = New-Object 'System.Collections.Generic.Stack[string]'
  $pila.Push('')
  while ($pila.Count -gt 0) {
    $rel = $pila.Pop()
    if ($rel -ne '') { [void]$carpetas.Add($rel) }
    if ($null -ne $Opacas -and $Opacas.Contains($rel)) { [void]$opacas.Add($rel); continue }
    $abs = $Raiz
    if ($rel -ne '') { $abs = Join-Ruta $Raiz $rel }
    try { $hijos = @((New-Object System.IO.DirectoryInfo($abs)).EnumerateFileSystemInfos()) }
    catch { [void]$opacas.Add($rel); continue }
    foreach ($h in $hijos) {
      $relHijo = $h.Name
      if ($rel -ne '') { $relHijo = $rel + '/' + $h.Name }
      $fuera = $false
      foreach ($e in $Excluir) { if ($e -ne '' -and ($relHijo + '/').StartsWith($e, [System.StringComparison]::Ordinal)) { $fuera = $true } }
      if ($fuera) { continue }
      if (([int]$h.Attributes -band [int][System.IO.FileAttributes]::ReparsePoint) -ne 0) {
        if ($regex.IsMatch($relHijo)) { $entradas[$relHijo] = 'enlace:' + (Get-DestinoEnlace $h.FullName) }
        continue
      }
      if (([int]$h.Attributes -band [int][System.IO.FileAttributes]::Directory) -ne 0) {
        if ($script:CarpetasSinProtegidos -notcontains $h.Name) { $pila.Push($relHijo) }
        continue
      }
      if (-not $regex.IsMatch($relHijo)) { continue }
      try { $sha = Get-Sha256Fichero $h.FullName }
      catch { $sha = 'ilegible' }
      if ($sha -ne '') { $entradas[$relHijo] = $sha }
    }
  }
  return [pscustomobject]@{ Entradas = $entradas; Carpetas = $carpetas; Opacas = $opacas }
}

# Saca la foto del repo en -Dir: manifiesto.tsv (ruta, TAB, SHA-256) y copia/<ruta> de cada protegido, byte a byte.
# Devuelve { Manifiesto; Protegidos; DirCopia; Excluir; Firmas; Carpetas; Opacas }. Lo que hay sin commit en un test ya queda en la copia.
# Firmas, Carpetas y Opacas se quedan en memoria: no se fian de nada que el agente pueda tocar en disco.
function New-Foto([string]$Repo, [string]$Dir) {
  $raiz = Get-RaizRepo -Repo $Repo
  $excluir = Get-PrefijosFueraFoto -Raiz $raiz -Carpetas @((Get-ConfigActiva).DirTrabajo, $Dir)
  $manifiesto = Get-ManifiestoArbol -Repo $raiz -Excluir $excluir -Omitir (Get-RegexProtegidas)
  $disco = Get-EntradasProtegidas -Raiz $raiz -Excluir $excluir
  $dirCopia = Join-Ruta $Dir 'copia'
  [void][System.IO.Directory]::CreateDirectory($dirCopia)
  $protegidos = @()
  foreach ($ruta in $disco.Entradas.Keys) {
    $valor = $disco.Entradas[$ruta]
    if ($valor -ceq 'ilegible') { New-ErrorKit -Codigo 3 -Mensaje ('No puedo leer el fichero protegido ' + (Join-Ruta $raiz $ruta) + ': sin permiso de lectura.') }
    $manifiesto[$ruta] = $valor
    $protegidos += $ruta
    if ($valor.StartsWith('enlace:', [System.StringComparison]::Ordinal)) { continue }
    $destino = Join-Ruta $dirCopia $ruta
    [void][System.IO.Directory]::CreateDirectory([System.IO.Path]::GetDirectoryName($destino))
    [System.IO.File]::Copy((Join-Ruta $raiz $ruta), $destino, $true)
  }
  $lineas = @()
  foreach ($ruta in $manifiesto.Keys) { $lineas += ($ruta + "`t" + $manifiesto[$ruta]) }
  $texto = ''
  if ($lineas.Count -gt 0) { $texto = ($lineas -join "`n") + "`n" }
  Write-TextoUtf8 -Ruta (Join-Ruta $Dir 'manifiesto.tsv') -Texto $texto
  return [pscustomobject]@{
    Manifiesto = $manifiesto; Protegidos = @($protegidos); DirCopia = $dirCopia; Excluir = @($excluir)
    Firmas = $disco.Entradas; Carpetas = $disco.Carpetas; Opacas = $disco.Opacas
  }
}

# Ordena una lista de rutas en orden ordinal.
function Sort-Rutas($Lista) {
  $orden = [string[]]@($Lista)
  [System.Array]::Sort($orden, [System.StringComparer]::Ordinal)
  return @($orden)
}

# Los protegidos que ya no son como en la foto (nuevos, cambiados, borrados o cambiados por un enlace), en orden ordinal.
# Solo recorre el disco: no lee los demas ficheros ni llama a git.
function Get-ProtegidosTocados($Foto, [string]$Repo) {
  $raiz = Get-RaizRepo -Repo $Repo
  $disco = Get-EntradasProtegidas -Raiz $raiz -Excluir @($Foto.Excluir) -Opacas $Foto.Opacas
  $c = Compare-Manifiesto -Antes $Foto.Firmas -Despues $disco.Entradas
  return @(Sort-Rutas (@($c.Nuevos) + @($c.Cambiados) + @($c.Borrados)))
}

# Que cambio desde la foto: { Nuevos; Cambiados; Borrados; ProtegidosTocados; Actual }.
# Los tres primeros son lo que no es protegido; los protegidos tocados (nuevos, cambiados o borrados) van aparte.
# Actual es el manifiesto de ahora.
function Compare-Foto($Foto, [string]$Repo) {
  $raiz = Get-RaizRepo -Repo $Repo
  $actual = Get-ManifiestoArbol -Repo $raiz -Excluir @($Foto.Excluir) -Omitir (Get-RegexProtegidas)
  $disco = Get-EntradasProtegidas -Raiz $raiz -Excluir @($Foto.Excluir) -Opacas $Foto.Opacas
  foreach ($ruta in $disco.Entradas.Keys) { $actual[$ruta] = $disco.Entradas[$ruta] }
  $c = Compare-Manifiesto -Antes $Foto.Manifiesto -Despues $actual
  $tocados = @()
  $resto = @{ Nuevos = @(); Cambiados = @(); Borrados = @() }
  foreach ($grupo in @('Nuevos', 'Cambiados', 'Borrados')) {
    foreach ($ruta in @($c.$grupo)) {
      if (Test-RutaProtegida -Ruta $ruta) { $tocados += $ruta }
      else { $resto[$grupo] += $ruta }
    }
  }
  return [pscustomobject]@{ Nuevos = @($resto.Nuevos); Cambiados = @($resto.Cambiados); Borrados = @($resto.Borrados); ProtegidosTocados = @(Sort-Rutas $tocados); Actual = $actual }
}

# Deja libre el camino hasta una ruta que hay que poner: un tramo que sea un enlace o un fichero se quita (el enlace, sin tocar su
# destino) y se hace carpeta; lo que haya en la ruta misma se borra. Nunca escribe por un enlace.
function Clear-CaminoFoto([string]$Raiz, [string]$Ruta) {
  $partes = @($Ruta -split '/')
  $acumulada = $Raiz
  for ($i = 0; $i -lt $partes.Count - 1; $i++) {
    $acumulada = Join-Path $acumulada $partes[$i]
    if (Test-EsEnlace $acumulada) { Remove-Enlace $acumulada }
    elseif ([System.IO.File]::Exists($acumulada)) { Remove-EntradaSegura $acumulada }
    [void][System.IO.Directory]::CreateDirectory($acumulada)
  }
  Remove-EntradaSegura (Join-Ruta $Raiz $Ruta)
}

# Pone permisos de escritura en el camino hasta una ruta (las carpetas con rwx, la ruta con rw o rwx). No sigue enlaces.
# Fuera de Windows usa chmod; en Windows quita el atributo de solo lectura.
function Set-PermisosEscribibles([string]$Raiz, [string]$Ruta) {
  $partes = @($Ruta -split '/')
  $acumulada = $Raiz
  for ($i = 0; $i -lt $partes.Count; $i++) {
    $acumulada = Join-Path $acumulada $partes[$i]
    if (Test-EsEnlace $acumulada) { return }
    $esCarpeta = [System.IO.Directory]::Exists($acumulada)
    if (-not $esCarpeta -and -not [System.IO.File]::Exists($acumulada)) { return }
    $ultima = ($i -eq $partes.Count - 1)
    if (Test-EsWindows) {
      try { [System.IO.File]::SetAttributes($acumulada, [System.IO.FileAttributes]::Normal) } catch { $null = $_ }
      continue
    }
    $modo = @('u+rw', $acumulada)
    if ($esCarpeta -and $ultima) { $modo = @('-R', 'u+rwx', $acumulada) }
    elseif ($esCarpeta) { $modo = @('u+rwx', $acumulada) }
    [void](Invoke-Proceso -Exe 'chmod' -Argumentos $modo -Dir '' -Segundos 30)
  }
}

# Quita un protegido nuevo y las carpetas que se quedan vacias y no existian en la foto.
function Remove-ProtegidoNuevo($Foto, [string]$Raiz, [string]$Ruta) {
  Remove-EntradaSegura (Join-Ruta $Raiz $Ruta)
  $carpeta = $Ruta
  while ($carpeta.Contains('/')) {
    $carpeta = $carpeta.Substring(0, $carpeta.LastIndexOf('/'))
    if ($Foto.Carpetas.Contains($carpeta)) { return }
    $abs = Join-Ruta $Raiz $carpeta
    if ((Test-EsEnlace $abs) -or -not [System.IO.Directory]::Exists($abs)) { return }
    if (@([System.IO.Directory]::EnumerateFileSystemEntries($abs)).Count -gt 0) { return }
    [System.IO.Directory]::Delete($abs, $false)
  }
}

# Pone un protegido como estaba en la foto: lo que haya se quita y vuelve la copia (o el enlace que habia).
function Restore-Protegido($Foto, [string]$Raiz, [string]$Ruta) {
  Clear-CaminoFoto -Raiz $Raiz -Ruta $Ruta
  $destino = Join-Ruta $Raiz $Ruta
  $firma = $Foto.Firmas[$Ruta]
  if ($firma.StartsWith('enlace:', [System.StringComparison]::Ordinal)) {
    [void](New-Item -ItemType SymbolicLink -Path $destino -Value $firma.Substring(7) -ErrorAction Stop)
  }
  else { [System.IO.File]::Copy((Join-Ruta $Foto.DirCopia $Ruta), $destino, $true) }
}

# Comprueba, contra las firmas de la memoria, las copias que se van a usar. Si una no es la de la foto, el codigo 4 y no se restaura nada.
function Test-CopiasIntactas($Foto, [string[]]$Rutas) {
  foreach ($ruta in $Rutas) {
    if (-not $Foto.Firmas.ContainsKey($ruta)) { continue }
    $firma = $Foto.Firmas[$ruta]
    if ($firma.StartsWith('enlace:', [System.StringComparison]::Ordinal)) { continue }
    try { $sha = Get-Sha256Fichero (Join-Ruta $Foto.DirCopia $ruta) }
    catch { $sha = '' }
    if ($sha -cne $firma) {
      New-ErrorKit -Codigo 4 -Mensaje ('Foto manipulada: la copia de ' + $ruta + ' ya no es la que se hizo antes de llamar a Copilot. No se restaura nada con ella.')
    }
  }
}

# Devuelve cada protegido cambiado o borrado a su copia y borra cada protegido nuevo. No toca nada mas.
# Antes comprueba las copias que va a usar contra las firmas de la memoria: si alguna no es la de la foto, el codigo 4 y no se toca nada.
# Devuelve la lista de rutas restauradas. Si no puede, el codigo 9 con la ruta (con permisos de menos, lo intenta una vez mas tras ponerlos).
function Restore-Protegidos($Foto, [string]$Repo) {
  $raiz = Get-RaizRepo -Repo $Repo
  $tocados = @(Get-ProtegidosTocados -Foto $Foto -Repo $raiz)
  if ($tocados.Count -eq 0) { return @() }
  Test-CopiasIntactas -Foto $Foto -Rutas $tocados
  # Primero se borra lo nuevo y despues se devuelve lo que falta: en Windows una ruta nueva puede ser la misma que una vieja con otras mayusculas.
  $pasos = @()
  foreach ($ruta in $tocados) { if (-not $Foto.Firmas.ContainsKey($ruta)) { $pasos += , @('borra', $ruta) } }
  foreach ($ruta in $tocados) { if ($Foto.Firmas.ContainsKey($ruta)) { $pasos += , @('vuelve', $ruta) } }
  foreach ($paso in $pasos) {
    $ruta = $paso[1]
    for ($vez = 1; $vez -le 2; $vez++) {
      try {
        if ($paso[0] -ceq 'borra') { Remove-ProtegidoNuevo -Foto $Foto -Raiz $raiz -Ruta $ruta }
        else { Restore-Protegido -Foto $Foto -Raiz $raiz -Ruta $ruta }
        break
      }
      catch {
        if ($vez -eq 2) { New-ErrorKit -Codigo 9 -Mensaje ('No pude restaurar ' + $ruta + ': ' + $_.Exception.Message) }
        Set-PermisosEscribibles -Raiz $raiz -Ruta $ruta
      }
    }
  }
  return @($tocados)
}
