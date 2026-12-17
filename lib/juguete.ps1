# juguete.ps1 - El repo de juguete (un proyecto Maven minimo con un fallo conocido) y el unico git del kit que escribe. Solo ASCII.
# Es el unico fichero donde puede aparecer un commit: solo actua en un repo que lleva la marca .git/kit-juguete
# y que esta dentro de la carpeta -Raiz. Nunca toca el repo del usuario.

$script:MarcaJuguete = '.git/kit-juguete'

# Un nombre de rama o de ref con forma segura.
function Test-NombreRama([string]$Nombre) {
  return ($Nombre -cmatch '^[A-Za-z0-9][A-Za-z0-9._/-]*\z' -and -not $Nombre.Contains('..') -and -not $Nombre.EndsWith('/') -and -not $Nombre.EndsWith('.lock'))
}

# Una ruta de 'add --': explicita, relativa, sin comodines ni opciones y sin salir del repo.
function Test-RutaAdd([string]$Ruta) {
  if ($Ruta -eq '' -or $Ruta -eq '.' -or $Ruta.StartsWith('-') -or $Ruta.StartsWith(':')) { return $false }
  if ($Ruta -match '[*?\[]' -or [System.IO.Path]::IsPathRooted($Ruta)) { return $false }
  foreach ($parte in @($Ruta -split '[/\\]')) { if ($parte -eq '..' -or $parte -eq '.') { return $false } }
  return $true
}

# Esta orden esta en la lista del juguete?
function Test-GitJuguetePermitido([string[]]$A) {
  $a = @($A)
  if ($a.Count -eq 0) { return $false }
  $sub = $a[0]
  if ($sub -ceq 'init') { return ($a.Count -eq 1 -or ($a.Count -eq 2 -and $a[1] -ceq '-q')) }
  if ($sub -ceq 'config') {
    if ($a.Count -ne 3) { return $false }
    return (($a[1] -cmatch '^user\.(name|email)\z' -or $a[1] -ceq 'commit.gpgsign') -and -not $a[2].StartsWith('-'))
  }
  if ($sub -ceq 'add') {
    if ($a.Count -lt 3 -or $a[1] -cne '--') { return $false }
    foreach ($ruta in @($a | Select-Object -Skip 2)) { if (-not (Test-RutaAdd $ruta)) { return $false } }
    return $true
  }
  if ($sub -ceq 'commit') {
    $resto = @($a | Select-Object -Skip 1)
    if ($resto.Count -ge 1 -and $resto[0] -ceq '-q') { $resto = @($resto | Select-Object -Skip 1) }
    return ($resto.Count -eq 2 -and $resto[0] -ceq '-m' -and -not $resto[1].StartsWith('-') -and $resto[1].Trim() -ne '')
  }
  if ($sub -ceq 'checkout') {
    $resto = @($a | Select-Object -Skip 1)
    if ($resto.Count -ge 1 -and $resto[0] -ceq '-q') { $resto = @($resto | Select-Object -Skip 1) }
    if ($resto.Count -eq 2 -and $resto[0] -ceq '-b') { return (Test-NombreRama $resto[1]) }
    if ($resto.Count -eq 1) { return (Test-NombreRama $resto[0]) }
    return $false
  }
  if ($sub -ceq 'branch') { return ($a.Count -eq 2 -and (Test-NombreRama $a[1])) }
  if ($sub -ceq 'update-ref') {
    if ($a.Count -ne 3) { return $false }
    if ($a[1] -cnotmatch '^refs/' -or -not (Test-NombreRama $a[1])) { return $false }
    return ($a[2] -cmatch '^HEAD(~\d{1,3})?\z' -or $a[2] -cmatch '^[0-9a-f]{40}\z' -or ($a[2] -cmatch '^refs/' -and (Test-NombreRama $a[2])))
  }
  return $false
}

# Lanza una orden de git en un repo de juguete. Da el codigo 9 si la orden no esta en la lista, si el repo no esta dentro de -Raiz
# o si no lleva la marca (salvo 'init', que solo pide estar dentro de -Raiz). Un fallo de git tambien da 9: es un defecto del kit.
# Git corre aislado (ver Invoke-GitCrudo -Aislado): sin variables GIT_* del entorno, sin la identidad, los hooks ni el excludes del usuario.
function Invoke-GitJuguete([string]$Repo, [string]$Raiz, [string[]]$Argumentos) {
  if (-not (Test-GitJuguetePermitido $Argumentos)) { New-ErrorKit -Codigo 9 -Mensaje ('Orden de git fuera de la lista del juguete: git ' + (@($Argumentos) -join ' ')) }
  if (-not (Test-RutaDentro -Ruta $Repo -Base $Raiz)) { New-ErrorKit -Codigo 9 -Mensaje ('El repo de juguete no esta dentro de ' + $Raiz + ': ' + $Repo) }
  if (@($Argumentos)[0] -cne 'init' -and -not (Test-Path -LiteralPath (Join-Ruta $Repo $script:MarcaJuguete) -PathType Leaf)) {
    New-ErrorKit -Codigo 9 -Mensaje ('Esto no es un repo de juguete (falta la marca): ' + $Repo)
  }
  $r = Invoke-GitCrudo -Repo $Repo -Argumentos $Argumentos -Aislado
  if ($r.Codigo -ne 0) { New-ErrorKit -Codigo 9 -Mensaje ('git fallo en el repo de juguete (' + (@($Argumentos) -join ' ') + '): ' + $r.Texto.Trim()) }
  return $r
}

# Crea un repo de juguete en -Dir: un proyecto Maven con un test que falla (Calculadora.sumar resta). -Dir no puede existir con ficheros
# y tiene que estar dentro de -Raiz. Deja 1 commit en la rama main y target/ fuera de git.
function New-RepoJuguete([string]$Dir, [string]$Raiz, [int]$Java = 17) {
  if (-not (Test-RutaDentro -Ruta $Dir -Base $Raiz)) { New-ErrorKit -Codigo 9 -Mensaje ('El repo de juguete tiene que estar dentro de ' + $Raiz + ': ' + $Dir) }
  if ((Test-Path -LiteralPath $Dir) -and @(Get-ChildItem -LiteralPath $Dir -Force).Count -gt 0) {
    New-ErrorKit -Codigo 9 -Mensaje ('La carpeta del repo de juguete no esta vacia: ' + $Dir)
  }
  [void][System.IO.Directory]::CreateDirectory($Dir)
  $plantillas = Join-Path $PSScriptRoot 'juguete'
  $pom = [System.IO.File]::ReadAllText((Join-Path $plantillas 'pom.xml.plantilla')).Replace('{{JAVA}}', [string]$Java)
  Write-TextoUtf8 -Ruta (Join-Ruta $Dir 'pom.xml') -Texto $pom
  Write-TextoUtf8 -Ruta (Join-Ruta $Dir 'src/main/java/com/ejemplo/Calculadora.java') -Texto ([System.IO.File]::ReadAllText((Join-Path $plantillas 'Calculadora.java')))
  Write-TextoUtf8 -Ruta (Join-Ruta $Dir 'src/test/java/com/ejemplo/CalculadoraTest.java') -Texto ([System.IO.File]::ReadAllText((Join-Path $plantillas 'CalculadoraTest.java')))

  [void](Invoke-GitJuguete -Repo $Dir -Raiz $Raiz -Argumentos @('init', '-q'))
  Write-TextoUtf8 -Ruta (Join-Ruta $Dir $script:MarcaJuguete) -Texto "juguete`n"
  [void](Invoke-GitJuguete -Repo $Dir -Raiz $Raiz -Argumentos @('checkout', '-q', '-b', 'main'))
  [void](Invoke-GitJuguete -Repo $Dir -Raiz $Raiz -Argumentos @('config', 'user.name', 'kit'))
  [void](Invoke-GitJuguete -Repo $Dir -Raiz $Raiz -Argumentos @('config', 'user.email', 'kit@example.invalid'))
  [void](Invoke-GitJuguete -Repo $Dir -Raiz $Raiz -Argumentos @('config', 'commit.gpgsign', 'false'))
  Write-TextoUtf8 -Ruta (Join-Ruta $Dir '.git/info/exclude') -Texto "target/`n" -Anadir
  [void](Invoke-GitJuguete -Repo $Dir -Raiz $Raiz -Argumentos @('add', '--', 'pom.xml', 'src'))
  [void](Invoke-GitJuguete -Repo $Dir -Raiz $Raiz -Argumentos @('commit', '-q', '-m', 'inicial'))
}
