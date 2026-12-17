# foto.ps1 - La foto del arbol antes de que trabaje el agente: compararla y devolver a su sitio solo los ficheros protegidos. Solo ASCII.
# Protegidos: lo que juzga el test (src/test), el pom de cada modulo, .mvn y el wrapper de Maven (mvnw y mvnw.cmd en la raiz).
# El agente no puede cambiarlos para que el test pase. Se buscan en el disco y no en git: tambien cuentan los que git ignora y los enlaces.

# Cuantos bytes de protegidos guarda la foto en memoria, para devolverlos si el agente toca tambien su copia en disco.
# Lo que pasa de ese tope solo tiene la copia del disco.
$script:MaxRespaldoBytes = 64MB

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

# Es un fichero que no es normal (una FIFO, un socket o un dispositivo)? No lo abre: abrir una FIFO para leer se queda esperando.
# Solo fuera de Windows y solo si mide 0 bytes, que es lo que mide cualquiera de esos; un fichero normal vacio tampoco es especial.
function Test-FicheroEspecial([System.IO.FileInfo]$Info) {
  if ((Test-EsWindows) -or $Info.Length -ne 0) { return $false }
  $estado = $null
  try { $estado = (Get-Item -LiteralPath $Info.FullName -Force).UnixStat }
  catch { return $true }
  return ($null -ne $estado -and [string]$estado.ItemType -cne 'File')
}

# Recorre el disco (sin git y sin seguir ningun enlace) y apunta lo protegido: { Entradas; Carpetas; Opacas }.
# Entradas: ruta relativa a SHA-256, a 'ilegible' si el fichero no se puede leer, a 'enlace:<destino>' si es un enlace o a 'especial'
# si no es un fichero normal (FIFO, socket o dispositivo, que no se abren).
# Carpetas: las carpetas reales que hay (relativas). Opacas: las que no se pueden abrir; con -Opacas, las de la foto, que se saltan.
# No abre las carpetas .git (son de git y Maven las ignora). Recorre todo lo demas, node_modules incluido: con 80.000 ficheros tarda 0,7 s.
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
        if ($h.Name -cne '.git') { $pila.Push($relHijo) }
        continue
      }
      if (-not $regex.IsMatch($relHijo)) { continue }
      if (Test-FicheroEspecial $h) { $entradas[$relHijo] = 'especial'; continue }
      try { $sha = Get-Sha256Fichero $h.FullName }
      catch { $sha = 'ilegible' }
      if ($sha -ne '') { $entradas[$relHijo] = $sha }
    }
  }
  return [pscustomobject]@{ Entradas = $entradas; Carpetas = $carpetas; Opacas = $opacas }
}

# Saca la foto del repo en -Dir: manifiesto.tsv (ruta, TAB, SHA-256) y copia/<ruta> de cada protegido, byte a byte.
# Devuelve { Manifiesto; Protegidos; DirCopia; Excluir; Firmas; Carpetas; Opacas; Respaldo }. Lo que hay sin commit en un test ya queda en la copia.
# Firmas, Carpetas, Opacas y Respaldo (los bytes de cada protegido, hasta el tope) se quedan en memoria: no se fian de nada que el agente
# pueda tocar en disco.
function New-Foto([string]$Repo, [string]$Dir) {
  $raiz = Get-RaizRepo -Repo $Repo
  $excluir = Get-PrefijosFueraFoto -Raiz $raiz -Carpetas @((Get-ConfigActiva).DirTrabajo, $Dir)
  $manifiesto = Get-ManifiestoArbol -Repo $raiz -Excluir $excluir -Omitir (Get-RegexProtegidas)
  $disco = Get-EntradasProtegidas -Raiz $raiz -Excluir $excluir
  $dirCopia = Join-Ruta $Dir 'copia'
  [void][System.IO.Directory]::CreateDirectory($dirCopia)
  $protegidos = @()
  $respaldo = New-Object 'System.Collections.Generic.Dictionary[string,byte[]]' ([System.StringComparer]::Ordinal)
  $guardado = [long]0
  foreach ($ruta in $disco.Entradas.Keys) {
    $valor = $disco.Entradas[$ruta]
    if ($valor -ceq 'ilegible') { New-ErrorKit -Codigo 3 -Mensaje ('No puedo leer el fichero protegido ' + (Join-Ruta $raiz $ruta) + ': sin permiso de lectura.') }
    if ($valor -ceq 'especial') { New-ErrorKit -Codigo 3 -Mensaje ('El protegido ' + (Join-Ruta $raiz $ruta) + ' no es un fichero normal (una FIFO, un socket o un dispositivo): no lo abro. Quitalo y vuelve a lanzar.') }
    $manifiesto[$ruta] = $valor
    $protegidos += $ruta
    if ($valor.StartsWith('enlace:', [System.StringComparison]::Ordinal)) { continue }
    $destino = Join-Ruta $dirCopia $ruta
    [void][System.IO.Directory]::CreateDirectory([System.IO.Path]::GetDirectoryName($destino))
    [System.IO.File]::Copy((Join-Ruta $raiz $ruta), $destino, $true)
    $tamano = (New-Object System.IO.FileInfo($destino)).Length
    if ($guardado + $tamano -le $script:MaxRespaldoBytes) {
      $respaldo[$ruta] = [System.IO.File]::ReadAllBytes($destino)
      $guardado += $tamano
    }
  }
  $lineas = @()
  foreach ($ruta in $manifiesto.Keys) { $lineas += ($ruta + "`t" + $manifiesto[$ruta]) }
  $texto = ''
  if ($lineas.Count -gt 0) { $texto = ($lineas -join "`n") + "`n" }
  Write-TextoUtf8 -Ruta (Join-Ruta $Dir 'manifiesto.tsv') -Texto $texto
  return [pscustomobject]@{
    Manifiesto = $manifiesto; Protegidos = @($protegidos); DirCopia = $dirCopia; Excluir = @($excluir)
    Firmas = $disco.Entradas; Carpetas = $disco.Carpetas; Opacas = $disco.Opacas; Respaldo = $respaldo
  }
}

# Ordena una lista de rutas en orden ordinal.
function Sort-Rutas($Lista) {
  $orden = [string[]]@($Lista)
  [System.Array]::Sort($orden, [System.StringComparer]::Ordinal)
  return @($orden)
}

# Los protegidos que ya no son como en la foto: { Tocados; Especiales }. Tocados son los nuevos, cambiados, borrados o cambiados por un
# enlace, en orden ordinal; Especiales, los de esos que ahora no son un fichero normal (FIFO, socket o dispositivo).
# Solo recorre el disco: no lee los demas ficheros ni llama a git.
function Get-EstadoProtegidos($Foto, [string]$Repo) {
  $raiz = Get-RaizRepo -Repo $Repo
  $disco = Get-EntradasProtegidas -Raiz $raiz -Excluir @($Foto.Excluir) -Opacas $Foto.Opacas
  $c = Compare-Manifiesto -Antes $Foto.Firmas -Despues $disco.Entradas
  $tocados = @(Sort-Rutas (@($c.Nuevos) + @($c.Cambiados) + @($c.Borrados)))
  $especiales = @($tocados | Where-Object { $disco.Entradas.ContainsKey($_) -and $disco.Entradas[$_] -ceq 'especial' })
  return [pscustomobject]@{ Tocados = $tocados; Especiales = $especiales }
}

# Los protegidos que ya no son como en la foto, en orden ordinal (los Tocados de Get-EstadoProtegidos).
function Get-ProtegidosTocados($Foto, [string]$Repo) {
  return @((Get-EstadoProtegidos -Foto $Foto -Repo $Repo).Tocados)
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

# Pone un protegido como estaba en la foto: lo que haya se quita y vuelve el enlace que habia, la copia o, si la copia ya no es la
# de la foto (-CopiaBuena $false), lo que la foto guardo en memoria.
function Restore-Protegido($Foto, [string]$Raiz, [string]$Ruta, [bool]$CopiaBuena = $true) {
  Clear-CaminoFoto -Raiz $Raiz -Ruta $Ruta
  $destino = Join-Ruta $Raiz $Ruta
  $firma = $Foto.Firmas[$Ruta]
  if ($firma.StartsWith('enlace:', [System.StringComparison]::Ordinal)) {
    [void](New-Item -ItemType SymbolicLink -Path $destino -Value $firma.Substring(7) -ErrorAction Stop)
  }
  elseif ($CopiaBuena) { [System.IO.File]::Copy((Join-Ruta $Foto.DirCopia $Ruta), $destino, $true) }
  else { [System.IO.File]::WriteAllBytes($destino, $Foto.Respaldo[$Ruta]) }
}

# Las rutas, de las pedidas, cuya copia en disco ya no es la que se hizo en la foto: se comprueba contra las firmas de la memoria.
function Get-CopiasManipuladas($Foto, [string[]]$Rutas) {
  $malas = @()
  foreach ($ruta in $Rutas) {
    if (-not $Foto.Firmas.ContainsKey($ruta)) { continue }
    $firma = $Foto.Firmas[$ruta]
    if ($firma.StartsWith('enlace:', [System.StringComparison]::Ordinal)) { continue }
    try { $sha = Get-Sha256Fichero (Join-Ruta $Foto.DirCopia $ruta) }
    catch { $sha = '' }
    if ($sha -cne $firma) { $malas += $ruta }
  }
  return @($malas)
}

# Devuelve cada protegido cambiado o borrado a su copia y borra cada protegido nuevo. No toca nada mas.
# Una copia que ya no es la de la foto (el agente la toco) no se usa: ese protegido vuelve de lo guardado en memoria y, al final, el codigo 4.
# Si tampoco hay nada en memoria (pasaba del tope de bytes), el 4 lo dice y manda a recuperarlo con git.
# Un protegido que ahora no es un fichero normal (una FIFO, un socket o un dispositivo) se quita sin abrirlo y, al final, tambien el 4.
# Devuelve la lista de rutas restauradas. Si no puede, el codigo 9 con la ruta (con permisos de menos, lo intenta una vez mas tras ponerlos).
function Restore-Protegidos($Foto, [string]$Repo) {
  $raiz = Get-RaizRepo -Repo $Repo
  $estado = Get-EstadoProtegidos -Foto $Foto -Repo $raiz
  $tocados = @($estado.Tocados)
  $especiales = @($estado.Especiales)
  if ($tocados.Count -eq 0) { return @() }
  $manipuladas = @(Get-CopiasManipuladas -Foto $Foto -Rutas $tocados)
  $sinRespaldo = @($manipuladas | Where-Object { -not $Foto.Respaldo.ContainsKey($_) })
  # Primero se borra lo nuevo y despues se devuelve lo que falta: en Windows una ruta nueva puede ser la misma que una vieja con otras mayusculas.
  $pasos = @()
  foreach ($ruta in $tocados) { if (-not $Foto.Firmas.ContainsKey($ruta)) { $pasos += , @('borra', $ruta) } }
  foreach ($ruta in $tocados) { if ($Foto.Firmas.ContainsKey($ruta) -and $sinRespaldo -cnotcontains $ruta) { $pasos += , @('vuelve', $ruta) } }
  foreach ($paso in $pasos) {
    $ruta = $paso[1]
    for ($vez = 1; $vez -le 2; $vez++) {
      try {
        if ($paso[0] -ceq 'borra') { Remove-ProtegidoNuevo -Foto $Foto -Raiz $raiz -Ruta $ruta }
        else { Restore-Protegido -Foto $Foto -Raiz $raiz -Ruta $ruta -CopiaBuena ($manipuladas -cnotcontains $ruta) }
        break
      }
      catch {
        if ($vez -eq 2) { New-ErrorKit -Codigo 9 -Mensaje ('No pude restaurar ' + $ruta + ': ' + $_.Exception.Message) }
        Set-PermisosEscribibles -Raiz $raiz -Ruta $ruta
      }
    }
  }
  $partes = @()
  if ($manipuladas.Count -gt 0) {
    $texto = 'Foto manipulada: la copia de ' + ($manipuladas -join ', ') + ' ya no es la que se hizo antes de llamar a Copilot y no se uso.'
    if ($sinRespaldo.Count -eq 0) { $texto += ' Lo que habia vuelve de la memoria.' }
    else { $texto += ' No pude devolver ' + ($sinRespaldo -join ', ') + ': recuperalo con git.' }
    $partes += $texto
  }
  if ($especiales.Count -gt 0) {
    $partes += ('Protegido que no es un fichero normal (FIFO, socket o dispositivo): ' + ($especiales -join ', ') + '. Se quito sin abrirlo.')
  }
  if ($partes.Count -gt 0) { New-ErrorKit -Codigo 4 -Mensaje ($partes -join ' ') }
  return @($tocados)
}
