# git.ps1 - Git en solo lectura, por una lista blanca, mas el worktree suelto. Solo ASCII.
# El kit no hace commit, push ni PR en el repo del usuario. Fuera de lib/juguete.ps1, git solo lee,
# salvo 'worktree add --detach' y 'worktree prune', que escriben New-WorktreeSuelto y Remove-WorktreeSuelto.

# Lanza git con el prefijo fijo, sin lista blanca. Es interno: lo usan Invoke-Git (que filtra), el worktree suelto y lib/juguete.ps1.
function Invoke-GitCrudo([string]$Repo, [string[]]$Argumentos, [double]$Segundos = 120) {
  $git = (Get-ConfigActiva).GitExe
  $todos = @('-C', $Repo, '-c', 'core.quotepath=off', '-c', 'color.ui=never') + @($Argumentos)
  $antes = $env:GIT_OPTIONAL_LOCKS
  $env:GIT_OPTIONAL_LOCKS = '0'
  try { return (Invoke-Proceso -Exe $git -Argumentos $todos -Dir '' -Segundos $Segundos) }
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

# Lanza git por la lista blanca: siempre 'git -C <repo> -c core.quotepath=off -c color.ui=never <args>'.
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

# Una foto de HEAD, la rama de HEAD, todos los refs con su objeto (en orden ordinal) y los ficheros del indice.
# Un repo sin commits guarda HEAD='sin-commits'.
function Get-EstadoRefs([string]$Repo) {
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
  return [pscustomobject]@{ Head = $head; HeadSimbolico = $simbolico; Refs = $refs; Indice = $i.Salida }
}

# Que se movio entre dos fotos: { RefsMovidas; IndiceCambiado }. RefsMovidas lleva 'HEAD' si HEAD o su rama cambiaron,
# y cada ref que es nuevo, que ya no esta o que apunta a otro objeto.
function Compare-EstadoRefs($Antes, $Despues) {
  $a = @{}
  $d = @{}
  foreach ($linea in @($Antes.Refs)) { $p = $linea -split "`t"; $a[$p[0]] = $p[1] }
  foreach ($linea in @($Despues.Refs)) { $p = $linea -split "`t"; $d[$p[0]] = $p[1] }
  $movidas = @()
  if ($Antes.Head -ne $Despues.Head -or $Antes.HeadSimbolico -ne $Despues.HeadSimbolico) { $movidas += 'HEAD' }
  $nombres = New-Object 'System.Collections.Generic.HashSet[string]'
  foreach ($k in $a.Keys) { [void]$nombres.Add($k) }
  foreach ($k in $d.Keys) { [void]$nombres.Add($k) }
  $ordenados = [string[]]@($nombres)
  [System.Array]::Sort($ordenados, [System.StringComparer]::Ordinal)
  foreach ($k in $ordenados) {
    if ($a[$k] -ne $d[$k]) { $movidas += $k }
  }
  return [pscustomobject]@{ RefsMovidas = @($movidas); IndiceCambiado = ($Antes.Indice -ne $Despues.Indice) }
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

# Borra la carpeta de un worktree suelto y hace 'worktree prune', sin forzar nada. -Dir tiene que estar dentro de la carpeta de trabajo.
function Remove-WorktreeSuelto([string]$Repo, [string]$Dir) {
  if (-not (Test-RutaDentro -Ruta $Dir -Base (Get-ConfigActiva).DirTrabajo)) { New-ErrorKit -Codigo 9 -Mensaje ('El worktree suelto tiene que estar dentro de la carpeta de trabajo: ' + $Dir) }
  if (Test-Path -LiteralPath $Dir) { Remove-Item -LiteralPath $Dir -Recurse -Force }
  $r = Invoke-GitCrudo -Repo $Repo -Argumentos @('worktree', 'prune')
  if ($r.Codigo -ne 0) { New-ErrorKit -Codigo 3 -Mensaje ('git no pudo limpiar los worktrees de ' + $Repo + ': ' + $r.Texto.Trim()) }
}
