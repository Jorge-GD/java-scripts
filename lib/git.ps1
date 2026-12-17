# git.ps1 - Git en solo lectura, por una lista blanca, mas el worktree suelto. Solo ASCII.
# El kit no hace commit, push ni PR en el repo del usuario. Fuera de lib/juguete.ps1, git solo lee,
# salvo 'worktree add --detach', que escribe New-WorktreeSuelto (Remove-WorktreeSuelto borra solo el registro de su worktree).

# Las variables de git que desvian a otro repo, a otro indice o a otros objetos: ningun git del kit las hereda
# (un hook de git las pone, y sin esto el kit leeria o escribiria en el repo que lanzo el hook).
$script:EntornoGitFuera = @('GIT_DIR', 'GIT_WORK_TREE', 'GIT_INDEX_FILE', 'GIT_OBJECT_DIRECTORY', 'GIT_ALTERNATE_OBJECT_DIRECTORIES', 'GIT_COMMON_DIR', 'GIT_NAMESPACE', 'GIT_PREFIX', 'GIT_CEILING_DIRECTORIES')

# Lanza git con el prefijo fijo, sin lista blanca. Es interno: lo usan Invoke-Git (que filtra), el worktree suelto y lib/juguete.ps1.
# El prefijo lleva core.fsmonitor=false: un fsmonitor de la configuracion (del repo o global) ejecutaria un programa en cada git status.
# Con -Aislado (solo el juguete) tampoco hereda la identidad (GIT_AUTHOR_*, GIT_COMMITTER_*) y no usa los hooks ni el excludes global:
# core.hooksPath apunta a una carpeta vacia del propio repo y core.excludesFile queda vacio.
function Invoke-GitCrudo([string]$Repo, [string[]]$Argumentos, [double]$Segundos = 120, [switch]$Aislado) {
  $git = (Get-ConfigActiva).GitExe
  $prefijo = @('-C', $Repo, '-c', 'core.quotepath=off', '-c', 'color.ui=never', '-c', 'i18n.logOutputEncoding=UTF-8', '-c', 'core.fsmonitor=false')
  $fuera = @($script:EntornoGitFuera)
  if ($Aislado) {
    $fuera += @('GIT_AUTHOR_*', 'GIT_COMMITTER_*')
    $dotGit = Join-Ruta (Get-RutaAbsoluta $Repo) '.git'
    $sinHooks = Join-Ruta $dotGit 'kit-sin-hooks'
    if (Test-Path -LiteralPath $dotGit -PathType Container) { [void][System.IO.Directory]::CreateDirectory($sinHooks) }
    $prefijo += @('-c', ('core.hooksPath=' + $sinHooks), '-c', 'core.excludesFile=')
  }
  $antes = $env:GIT_OPTIONAL_LOCKS
  $env:GIT_OPTIONAL_LOCKS = '0'
  try { return (Invoke-Proceso -Exe $git -Argumentos ($prefijo + @($Argumentos)) -Dir '' -Segundos $Segundos -QuitarEntorno $fuera) }
  finally { $env:GIT_OPTIONAL_LOCKS = $antes }
}

# Esta orden esta en la lista blanca? Solo lecturas. Un -c del que llama, -f, --force, --output y --exec nunca valen.
function Test-GitPermitido([string[]]$A) {
  $a = @($A)
  if ($a.Count -eq 0) { return $false }
  foreach ($t in $a) {
    if ($t -ceq '-c' -or $t -ceq '-C' -or $t -ceq '-f') { return $false }
    if ($t.StartsWith('--force', [System.StringComparison]::Ordinal) -or $t.StartsWith('--output', [System.StringComparison]::Ordinal) -or $t.StartsWith('--exec', [System.StringComparison]::Ordinal)) { return $false }
  }
  $sub = $a[0]
  if ($sub -ceq '--version') { return ($a.Count -eq 1) }
  if (@('rev-parse', 'status', 'diff', 'show', 'log', 'for-each-ref', 'merge-base', 'ls-files', 'cat-file', 'rev-list', 'check-ignore') -ccontains $sub) { return $true }
  if ($sub -ceq 'symbolic-ref') {
    if ($a.Count -lt 2) { return $false }
    $posicionales = 0
    foreach ($t in @($a | Select-Object -Skip 1)) {
      if ($t.StartsWith('-')) { if (@('-q', '--quiet', '--short') -cnotcontains $t) { return $false } }
      else { $posicionales++ }
    }
    return ($posicionales -eq 1)
  }
  if ($sub -ceq 'config') { return ($a.Count -ge 3 -and (@('--get', '--get-regexp') -ccontains $a[1])) }
  if ($sub -ceq 'branch') { return ($a.Count -eq 2 -and $a[1] -ceq '--show-current') }
  if ($sub -ceq 'remote') { return ($a.Count -ge 3 -and $a[1] -ceq 'get-url') }
  if ($sub -ceq 'worktree') { return ($a.Count -ge 2 -and $a[1] -ceq 'list' -and ($a.Count -eq 2 -or ($a.Count -eq 3 -and $a[2] -ceq '--porcelain'))) }
  return $false
}

# Lanza git por la lista blanca: siempre 'git -C <repo> -c core.quotepath=off -c color.ui=never -c i18n.logOutputEncoding=UTF-8
# -c core.fsmonitor=false <args>'.
# Una orden que no esta en la lista da el codigo 9 sin lanzar git.
function Invoke-Git([string]$Repo, [string[]]$Argumentos) {
  if (-not (Test-GitPermitido $Argumentos)) { New-ErrorKit -Codigo 9 -Mensaje ('Orden de git fuera de la lista blanca: git ' + (@($Argumentos) -join ' ')) }
  return (Invoke-GitCrudo -Repo $Repo -Argumentos $Argumentos)
}

# La raiz del repo que contiene -Repo. Si no es un repo, el codigo 3.
function Get-RaizRepo([string]$Repo) {
  $r = Invoke-Git -Repo $Repo -Argumentos @('rev-parse', '--show-toplevel')
  if ($r.Codigo -ne 0 -or $r.Salida.Trim() -eq '') { New-ErrorKit -Codigo 3 -Mensaje ($Repo + ' no es un repo de git (o git no puede leerlo).') }
  return (Get-RutaAbsoluta $r.Salida.Trim())
}

# El git-common-dir del repo (el .git del repo principal, tambien desde un worktree), como ruta absoluta.
function Get-GitComun([string]$Repo) {
  $r = Invoke-Git -Repo $Repo -Argumentos @('rev-parse', '--git-common-dir')
  if ($r.Codigo -ne 0 -or $r.Salida.Trim() -eq '') { New-ErrorKit -Codigo 3 -Mensaje ($Repo + ' no es un repo de git (o git no puede leerlo).') }
  $ruta = $r.Salida.Trim()
  if (-not [System.IO.Path]::IsPathRooted($ruta)) { $ruta = Join-Path (Get-RutaAbsoluta $Repo) $ruta }
  return (Get-RutaAbsoluta $ruta)
}

# La rama actual, o '' con HEAD suelto.
function Get-RamaActual([string]$Repo) {
  $r = Invoke-Git -Repo $Repo -Argumentos @('symbolic-ref', '-q', '--short', 'HEAD')
  if ($r.Codigo -ne 0) { return '' }
  return $r.Salida.Trim()
}

# HEAD esta suelto (no apunta a una rama)?
function Test-HeadSuelto([string]$Repo) {
  $r = Invoke-Git -Repo $Repo -Argumentos @('symbolic-ref', '-q', 'HEAD')
  return ($r.Codigo -ne 0)
}

# La base de una rama: origin/<rama> si existe, si no la local y si no ''. Un nombre con forma rara da ''.
function Resolve-RamaBase([string]$Repo, [string]$Rama) {
  if ($Rama -notmatch '^[A-Za-z0-9][A-Za-z0-9._/-]*\z' -or $Rama.Contains('..')) { return '' }
  $remota = Invoke-Git -Repo $Repo -Argumentos @('rev-parse', '--verify', '-q', ('refs/remotes/origin/' + $Rama))
  if ($remota.Codigo -eq 0) { return ('origin/' + $Rama) }
  $local = Invoke-Git -Repo $Repo -Argumentos @('rev-parse', '--verify', '-q', ('refs/heads/' + $Rama))
  if ($local.Codigo -eq 0) { return $Rama }
  return ''
}

# El SHA-256 de un fichero, o 'ilegible' si no se puede leer: pasar a ilegible ya es un cambio.
function Get-ShaOIlegible([string]$Ruta) {
  try { return (Get-Sha256Fichero $Ruta) }
  catch { return 'ilegible' }
}

# Una huella de .git/config, de config.worktree (en el git-dir del worktree), de .git/info/attributes y de los ficheros de .git/hooks
# (cada nombre con su contenido): { Config; ConfigWorktree; Atributos; Hooks }. Un fichero que no esta da 'ilegible', siempre igual.
# Un commit que se deshace, una opcion nueva de git, un filtro en los atributos o un hook no mueven ningun ref, pero cambian lo que git hara despues.
function Get-HuellaGit([string]$Repo) {
  $comun = Get-GitComun -Repo $Repo
  $propio = $comun
  $d = Invoke-Git -Repo $Repo -Argumentos @('rev-parse', '--git-dir')
  if ($d.Codigo -eq 0 -and $d.Salida.Trim() -ne '') {
    $propio = $d.Salida.Trim()
    if (-not [System.IO.Path]::IsPathRooted($propio)) { $propio = Join-Path (Get-RutaAbsoluta $Repo) $propio }
  }
  $dirHooks = Join-Ruta $comun 'hooks'
  $lineas = @()
  if ([System.IO.Directory]::Exists($dirHooks)) {
    $nombres = [string[]]@([System.IO.Directory]::GetFileSystemEntries($dirHooks) | ForEach-Object { [System.IO.Path]::GetFileName($_) })
    [System.Array]::Sort($nombres, [System.StringComparer]::Ordinal)
    foreach ($n in $nombres) { $lineas += ($n + "`t" + (Get-ShaOIlegible (Join-Ruta $dirHooks $n))) }
  }
  return [pscustomobject]@{
    Config = (Get-ShaOIlegible (Join-Ruta $comun 'config')); ConfigWorktree = (Get-ShaOIlegible (Join-Ruta $propio 'config.worktree'))
    Atributos = (Get-ShaOIlegible (Join-Ruta $comun 'info/attributes')); Hooks = (Get-Sha256Texto ($lineas -join "`n"))
  }
}

# Una foto de HEAD, la rama de HEAD, todos los refs con su objeto (en orden ordinal) y lo preparado en el indice.
# Indice son los nombres de los ficheros preparados (se queda por compatibilidad); IndiceContenido es esa misma diferencia con modo y
# SHA de cada fichero (diff --cached --raw), para ver tambien un cambio de contenido sobre un nombre ya preparado.
# No es ls-files -s: eso cuenta como cambio cualquier fichero nuevo que entra en el indice aunque se haya comiteado, y aqui lo que
# importa es lo preparado frente a HEAD, como espera el contrato. Un repo sin commits guarda HEAD='sin-commits'. Fuera de un repo da el codigo 3.
# Reflog es la ultima entrada del reflog de HEAD (sha, hora y texto; '' si no hay): un commit que se deshace con reset --soft deja HEAD y los refs
# como estaban, pero esa entrada cambia. Config, ConfigWorktree, Atributos y Hooks son las de Get-HuellaGit.
function Get-EstadoRefs([string]$Repo) {
  [void](Get-RaizRepo -Repo $Repo)
  $head = 'sin-commits'
  $h = Invoke-Git -Repo $Repo -Argumentos @('rev-parse', '--verify', '-q', 'HEAD')
  if ($h.Codigo -eq 0) { $head = $h.Salida.Trim() }
  $simbolico = ''
  $s = Invoke-Git -Repo $Repo -Argumentos @('symbolic-ref', '-q', 'HEAD')
  if ($s.Codigo -eq 0) { $simbolico = $s.Salida.Trim() }
  $f = Invoke-Git -Repo $Repo -Argumentos @('for-each-ref', '--format=%(refname)%09%(objectname)')
  $refs = [string[]]@(($f.Salida -split "`r?`n") | Where-Object { $_.Trim() -ne '' } | ForEach-Object { $_.Trim() })
  [System.Array]::Sort($refs, [System.StringComparer]::Ordinal)
  $i = Invoke-Git -Repo $Repo -Argumentos @('diff', '--cached', '--name-only', '-z')
  $c = Invoke-Git -Repo $Repo -Argumentos @('diff', '--cached', '--raw', '--no-abbrev', '-z')
  $reflog = ''
  $l = Invoke-Git -Repo $Repo -Argumentos @('log', '-g', '-1', '--date=raw', '--format=%H%x09%gD%x09%gs', 'HEAD')
  if ($l.Codigo -eq 0) { $reflog = $l.Salida.Trim() }
  $huella = Get-HuellaGit -Repo $Repo
  return [pscustomobject]@{
    Head = $head; HeadSimbolico = $simbolico; Refs = $refs; Indice = $i.Salida; IndiceContenido = $c.Salida
    Reflog = $reflog; Config = $huella.Config; ConfigWorktree = $huella.ConfigWorktree; Atributos = $huella.Atributos; Hooks = $huella.Hooks
  }
}

# Que se movio entre dos fotos: { RefsMovidas; IndiceCambiado }. RefsMovidas lleva 'HEAD' si HEAD o su rama cambiaron,
# y cada ref que es nuevo, que ya no esta o que apunta a otro objeto. Los nombres de ref distinguen mayusculas y minusculas.
# Lleva ademas 'HEAD (reflog)' si cambio la ultima entrada del reflog de HEAD y '.git/config', 'config.worktree', '.git/info/attributes'
# o '.git/hooks' si cambiaron esas huellas.
function Compare-EstadoRefs($Antes, $Despues) {
  $a = New-Object 'System.Collections.Generic.Dictionary[string,string]' ([System.StringComparer]::Ordinal)
  $d = New-Object 'System.Collections.Generic.Dictionary[string,string]' ([System.StringComparer]::Ordinal)
  foreach ($linea in @($Antes.Refs)) { $p = $linea -split "`t"; $a[$p[0]] = $p[1] }
  foreach ($linea in @($Despues.Refs)) { $p = $linea -split "`t"; $d[$p[0]] = $p[1] }
  $movidas = @()
  if ($Antes.Head -cne $Despues.Head -or $Antes.HeadSimbolico -cne $Despues.HeadSimbolico) { $movidas += 'HEAD' }
  $nombres = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::Ordinal)
  foreach ($k in $a.Keys) { [void]$nombres.Add($k) }
  foreach ($k in $d.Keys) { [void]$nombres.Add($k) }
  $ordenados = [string[]]@($nombres)
  [System.Array]::Sort($ordenados, [System.StringComparer]::Ordinal)
  foreach ($k in $ordenados) {
    $va = $null
    $vd = $null
    $estaA = $a.TryGetValue($k, [ref]$va)
    $estaD = $d.TryGetValue($k, [ref]$vd)
    if ($estaA -ne $estaD -or $va -cne $vd) { $movidas += $k }
  }
  if ($Antes.Reflog -cne $Despues.Reflog) { $movidas += 'HEAD (reflog)' }
  if ($Antes.Config -cne $Despues.Config) { $movidas += '.git/config' }
  if ($Antes.ConfigWorktree -cne $Despues.ConfigWorktree) { $movidas += 'config.worktree' }
  if ($Antes.Atributos -cne $Despues.Atributos) { $movidas += '.git/info/attributes' }
  if ($Antes.Hooks -cne $Despues.Hooks) { $movidas += '.git/hooks' }
  return [pscustomobject]@{ RefsMovidas = @($movidas); IndiceCambiado = ($Antes.Indice -cne $Despues.Indice -or $Antes.IndiceContenido -cne $Despues.IndiceContenido) }
}

# Los ficheros con cambios: { Estado (dos letras de porcelain); Ruta (con /) }. Incluye los nuevos sin seguimiento, uno a uno.
function Get-FicherosSucios([string]$Repo) {
  $r = Invoke-Git -Repo $Repo -Argumentos @('status', '--porcelain=v1', '-z', '--untracked-files=all')
  if ($r.Codigo -ne 0) { New-ErrorKit -Codigo 3 -Mensaje ('git status fallo en ' + $Repo + ': ' + $r.Errores.Trim()) }
  $entradas = @($r.Salida -split [string][char]0)
  $lista = @()
  for ($i = 0; $i -lt $entradas.Count; $i++) {
    $e = $entradas[$i]
    if ($e.Length -lt 4) { continue }
    $estado = $e.Substring(0, 2)
    $lista += [pscustomobject]@{ Estado = $estado; Ruta = $e.Substring(3) }
    if ($estado.StartsWith('R') -or $estado.StartsWith('C') -or $estado.EndsWith('R') -or $estado.EndsWith('C')) { $i++ }
  }
  return $lista
}

# 'dueno/repo' de la URL de origin (https, ssh:// o la forma scp), o '' si no hay origin o no se entiende.
function Get-RemotoGh([string]$Repo) {
  $r = Invoke-Git -Repo $Repo -Argumentos @('remote', 'get-url', 'origin')
  if ($r.Codigo -ne 0) { return '' }
  $url = $r.Salida.Trim()
  $m = [regex]::Match($url, '^https?://(?:[^@/]+@)?[^/]+/([^/]+)/([^/]+?)(?:\.git)?/?\z')
  if (-not $m.Success) { $m = [regex]::Match($url, '^ssh://(?:[^@/]+@)?[^/:]+(?::\d+)?/([^/]+)/([^/]+?)(?:\.git)?/?\z') }
  if (-not $m.Success) { $m = [regex]::Match($url, '^(?:[^@/]+@)?[^:/]+:([^/]+)/([^/]+?)(?:\.git)?/?\z') }
  if (-not $m.Success) { return '' }
  return ($m.Groups[1].Value + '/' + $m.Groups[2].Value)
}

# Crea un worktree sin rama (HEAD suelto) en -Dir, que tiene que estar dentro de la carpeta de trabajo.
# Es el unico sitio que escribe 'worktree add'. Un fallo de git da el codigo 3.
function New-WorktreeSuelto([string]$Repo, [string]$Commit, [string]$Dir) {
  if ($Commit -notmatch '^[A-Za-z0-9][A-Za-z0-9._/~^@{}-]*\z') { New-ErrorKit -Codigo 9 -Mensaje ('Commit con forma rara para un worktree: ' + $Commit) }
  if (-not (Test-RutaDentro -Ruta $Dir -Base (Get-ConfigActiva).DirTrabajo)) { New-ErrorKit -Codigo 9 -Mensaje ('El worktree suelto tiene que estar dentro de la carpeta de trabajo: ' + $Dir) }
  $r = Invoke-GitCrudo -Repo $Repo -Argumentos @('worktree', 'add', '--detach', (Get-RutaAbsoluta $Dir), $Commit)
  if ($r.Codigo -ne 0) { New-ErrorKit -Codigo 3 -Mensaje ('git no pudo crear el worktree en ' + $Dir + ': ' + $r.Texto.Trim()) }
}

# Borra la carpeta de un worktree suelto y su registro en <git-common-dir>/worktrees, sin forzar nada. -Dir tiene que estar dentro de la
# carpeta de trabajo. Nunca hace 'worktree prune': eso borraria tambien el registro de los worktrees del usuario cuya carpeta no esta.
function Remove-WorktreeSuelto([string]$Repo, [string]$Dir) {
  if (-not (Test-RutaDentro -Ruta $Dir -Base (Get-ConfigActiva).DirTrabajo)) { New-ErrorKit -Codigo 9 -Mensaje ('El worktree suelto tiene que estar dentro de la carpeta de trabajo: ' + $Dir) }
  $comun = Get-GitComun -Repo $Repo
  $suyo = Get-RutaReal (Join-Ruta (Get-RutaAbsoluta $Dir) '.git')
  $modo = [System.StringComparison]::Ordinal
  if (Test-EsWindows) { $modo = [System.StringComparison]::OrdinalIgnoreCase }
  if (Test-Path -LiteralPath $Dir) { Remove-Item -LiteralPath $Dir -Recurse -Force }
  $registros = Join-Ruta $comun 'worktrees'
  if (-not (Test-Path -LiteralPath $registros -PathType Container)) { return }
  foreach ($registro in @([System.IO.Directory]::GetDirectories($registros))) {
    $fichero = Join-Path $registro 'gitdir'
    if (-not (Test-Path -LiteralPath $fichero -PathType Leaf)) { continue }
    $apunta = [System.IO.File]::ReadAllText($fichero).Trim()
    if ([string]::Equals((Get-RutaReal $apunta), $suyo, $modo)) { Remove-Item -LiteralPath $registro -Recurse -Force }
  }
}
