<#
.SYNOPSIS
Prueba el kit en una maquina nueva (la VDI) y escribe un informe con lo que ha pasado, sin rutas, nombres ni secretos.

.DESCRIPTION
Hace ocho cosas, en este orden, y las apunta en un informe de texto: mira el kit, mira el entorno (PowerShell, git, java, Maven, gh y Copilot,
con las opciones de Copilot que usa el kit), pasa las pruebas del kit, crea un repo de juguete con un test en rojo y lo pasa con Maven, comprueba
si Copilot puede ejecutar git y gh a pesar de las guardas, corre arreglar.ps1 sobre el juguete, corre antes-del-push.ps1 sobre el juguete y suma los creditos.
Todo lo que crea va a la carpeta de trabajo: no toca nada fuera de ella. En tu repo nunca hace commit ni push: solo hace commits en sus repos de juguete, dentro de la carpeta de trabajo.
Antes de escribir el informe quita lo privado. Cada linea del informe es un texto fijo del kit con huecos, y lo que va en los huecos (la salida de
java, Maven y git, los errores y la respuesta de Copilot) pasa por un filtro palabra por palabra: solo se queda una palabra de letras con guiones, un
numero o una version; las rutas, los correos, los servidores y lo demas salen como <x>. De las versiones solo se copia el numero.
Si el agente de Copilot mueve ramas o refs, o la llamada de las guardas cambia ficheros del juguete, el informe lo dice.
Para probar con Windows PowerShell 5.1, lanzalo con powershell.exe; para PowerShell 7, con pwsh.
Un paso que falla no para los demas: el informe sale siempre. Si no hay Copilot o no puede trabajar (sin sesion, sin cuota o sin el
modelo), los pasos que lo usan salen como omitido y la salida es 3.
Con -SinCopilot no se llama a Copilot ni para pedir su version.

.PARAMETER TopeCreditos
El tope de creditos de toda la corrida, la llamada de las guardas y arreglar.ps1 incluidos, entre 1 y 10000. Por defecto, la clave TopeCreditos
de config.local.psd1; si no esta en ningun sitio, sale con 2. No hace falta con -SinCopilot. Recomendado: 10.

.PARAMETER Modelo
El id del modelo de Copilot. Por defecto, la clave Modelo de config.local.psd1. Nunca vale auto.

.PARAMETER SinCopilot
No llama a Copilot. Los pasos 5 y 6 salen como omitido.

.PARAMETER Salida
El fichero del informe. Por defecto, informe-vdi-<fecha>.txt en la carpeta de trabajo. Si no se puede escribir ahi, sale con 2 antes de empezar;
si falla al final, el informe sale por pantalla.

.PARAMETER Sobrantes
No se usa: recoge lo que no es un parametro de este script para dar el codigo 2 y no el 1 de PowerShell.

.EXAMPLE
powershell.exe -ExecutionPolicy Bypass -File .\probar-en-vdi.ps1 -TopeCreditos 10

.EXAMPLE
pwsh -File ./probar-en-vdi.ps1 -SinCopilot -Salida ./.trabajo/informe.txt

.NOTES
Codigos de salida:
  0  todo bien.
  1  algun paso ha fallado: una prueba del kit en rojo, Maven que no pasa en el juguete, arreglar.ps1 que no arregla...
     Si una llamada a Copilot gasto mas que su tope, sale con 1 aunque Copilot acabara sin cuota.
  2  uso: falta el tope de creditos (y no hay -SinCopilot), o no vale, o TopePorLlamada no vale o pasa del tope (tambien con
     -SinCopilot), o falta el modelo, o FlagEsfuerzo no vale, o -Salida no se puede escribir, o hay un parametro que no existe.
     No se ha lanzado nada ni se ha gastado nada.
  3  falta git, java o Maven, o falta Copilot sin -SinCopilot, o Copilot no puede trabajar en las guardas (sin sesion, sin cuota o
     sin el modelo). El informe se escribe igual.
  4  parada de seguridad: el agente de Copilot movio ramas o refs (en la llamada de las guardas o dentro de arreglar.ps1). No se corre antes-del-push
     sobre ese repo y el informe dice que se movio.
  9  defecto del kit: un error inesperado.
Al final escribe la ruta del informe y la linea CREDITOS.
#>
[CmdletBinding(PositionalBinding = $false)]
param(
  [string]$TopeCreditos = '',
  [string]$Modelo = '',
  [switch]$SinCopilot,
  [string]$Salida = '',
  [Parameter(ValueFromRemainingArguments = $true)][string[]]$Sobrantes = @()
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'lib/comun.ps1')

# El estado de la corrida. Inf son las lineas del informe; Fallos, los pasos que fallaron (codigo 1); Faltan, los programas que
# faltan (codigo 3); EntornoCopilot, por que Copilot no pudo trabajar en las guardas (sin sesion, sin cuota...: codigo 3). Saltar tiene el motivo por el que los pasos 5 a 7 no corren (vacio si corren). Parada, el motivo de una parada de
# seguridad (codigo 4): vale lo que dejo el agente de Copilot, y los pasos que siguen no corren.
$script:V = @{
  Inf = (New-Object System.Collections.ArrayList)
  Fallos = (New-Object System.Collections.ArrayList)
  Faltan = (New-Object System.Collections.ArrayList)
  Cfg = $null
  Dir = ''
  Juguete = ''
  Libro = $null
  Modelo = ''
  SinCopilot = $false
  CopilotOk = $false
  CopilotMotivo = ''
  Saltar = ''
  Parada = ''
  JavaJuguete = 17
  GuardaOk = $false
  GuardaMotivo = ''
  JavaTexto = ''
  FaltaCopilot = $false
  EntornoCopilot = ''
  Vocabulario = (New-Object System.Collections.ArrayList)
}

# Las palabras del propio kit que el filtro dejaria en <x> y que el informe necesita: las rutas de los ficheros del juguete. Se suman,
# ya comprobadas, el commit del kit y los IDs y bancos de las pruebas del kit que fallan (Vocabulario).
$script:FicherosJuguete = @('src/main/java/com/ejemplo/Calculadora.java', 'src/test/java/com/ejemplo/CalculadoraTest.java')

# Los textos que se cambian antes del filtro de palabras y su marca: el kit, la carpeta de trabajo, los id de modelo y los programas, y el
# vocabulario del kit, que se deja tal cual.
function Get-ExactosInforme {
  $v = $script:V
  $exactos = @{}
  foreach ($palabra in @($script:FicherosJuguete) + @($v.Vocabulario)) { $exactos[[string]$palabra] = [string]$palabra }
  $exactos[[string]$script:KitRaiz] = '<kit>'
  if ($null -ne $v.Cfg) { $exactos[[string]$v.Cfg.DirTrabajo] = '<trabajo>' }
  $ids = @($v.Modelo, $Modelo)
  if ($null -ne $v.Cfg) { $ids += @($v.Cfg.Modelo, $v.Cfg.ModeloFuerte) }
  foreach ($id in $ids) { if (-not [string]::IsNullOrWhiteSpace($id)) { $exactos[[string]$id] = '<modelo>' } }
  if ($null -ne $v.Cfg) {
    foreach ($exe in @($v.Cfg.CopilotExe, $v.Cfg.GhExe, $v.Cfg.GitExe, $v.Cfg.JavaExe, $v.Cfg.MvnExe) + @($v.Cfg.MavenArgsExtra)) {
      if (-not [string]::IsNullOrWhiteSpace([string]$exe) -and ([string]$exe) -match '[\\/]|^-D') { $exactos[[string]$exe] = '<x>' }
    }
  }
  return $exactos
}

# La unica forma de escribir en el informe. -Kit es un texto fijo entre comillas simples, con huecos {0} {1}...; cada elemento de -Datos pasa
# entero por el filtro (Protect-Informe) y va a su hueco. tests/probar-en-vdi.ps1 (VDI-24) comprueba que todas las llamadas son asi.
function Add-Informe([string]$Kit = '', [object[]]$Datos = @()) {
  $linea = $Kit
  if (@($Datos).Count -gt 0) {
    $exactos = Get-ExactosInforme
    $limpios = @(@($Datos) | ForEach-Object { Protect-Informe -Texto (([string]$_) -replace '\r?\n', ' ') -Exactos $exactos })
    $linea = [string]::Format([System.Globalization.CultureInfo]::InvariantCulture, $Kit, [object[]]$limpios)
  }
  [void]$script:V.Inf.Add($linea)
}

# La unica forma de guardar el informe: une sus lineas, las saca por pantalla y las escribe en -Ruta, y nada mas (VDI-35 lo comprueba).
function Save-Informe([string]$Ruta) {
  $texto = ($script:V.Inf -join "`n")
  Write-Info ("`n" + $texto + "`n")
  Write-TextoUtf8 -Ruta $Ruta -Texto ($texto + "`n")
}

function Add-FalloPaso([string]$Texto) { [void]$script:V.Fallos.Add($Texto) }

function Start-Seccion([int]$N, [string]$Titulo) {
  Add-Informe -Kit ''
  Add-Informe -Kit '=== {0}. {1} ===' -Datos @($N, $Titulo)
  Write-Info ('[' + [string]$N + '/8] ' + $Titulo)
}

# Un texto que viene de fuera, ya filtrado, para una sola linea del informe.
function Get-Ajeno([string]$Texto, [int]$Max = 160) { return (Get-TextoUnaLinea -Texto $Texto -Max $Max -Exactos (Get-ExactosInforme)) }

# Apunta la version de un programa: solo su nombre y su numero, nunca la linea que dijo. Lo que sobra (de mvn, la de Java) va debajo.
function Add-Version([string]$Etiqueta, [string]$Texto, [string]$Producto) {
  $versiones = @(Get-VersionesProducto -Texto $Texto -Producto $Producto)
  if ($versiones.Count -eq 0) { Add-Informe -Kit '{0}: no se reconocio la version' -Datos @($Etiqueta); return }
  Add-Informe -Kit '{0}: {1}' -Datos @($Etiqueta, $versiones[0])
  foreach ($otra in @($versiones | Select-Object -Skip 1)) { Add-Informe -Kit '     {0}' -Datos @($otra) }
}

# Los refs que movio Copilot, con palabras que pasan el filtro: HEAD, rama <n>, etiqueta <n> o el nombre de lo que toco. El nombre de una
# rama o de una etiqueta pasa por el filtro en Add-Informe.
function Format-RefsMovidos($Refs) {
  $fijos = @{ 'HEAD' = 'HEAD'; 'HEAD (reflog)' = 'HEAD (reflog)'; '.git/config' = 'la config de git'; 'config.worktree' = 'la config del worktree'; '.git/info/attributes' = 'los attributes de git'; '.git/hooks' = 'los hooks de git' }
  $nombres = @()
  foreach ($r in @($Refs)) {
    $ref = [string]$r
    if ($fijos.ContainsKey($ref)) { $nombres += $fijos[$ref] }
    else { $nombres += (ConvertTo-RefsConPalabras $ref) }
  }
  return ($nombres -join ', ')
}

# Un texto con refs completos dichos con palabras: refs/heads/x pasa a 'rama x', refs/tags/x a 'etiqueta x' y otro refs/... a 'otro ref'.
function ConvertTo-RefsConPalabras([string]$Texto) {
  $t = [regex]::Replace($Texto, '\brefs/heads/', 'rama ')
  $t = [regex]::Replace($t, '\brefs/tags/', 'etiqueta ')
  return [regex]::Replace($t, '\brefs/\S+', 'otro ref')
}

# Lanza un programa solo para leer su version. Devuelve { Hay; Texto; Codigo; Mensaje }: Hay es falso si el programa no esta.
function Get-VersionPrograma([string]$Exe, [string[]]$Argumentos) {
  $lanzable = Get-Lanzable $Exe
  if ($lanzable.Ruta -eq '') { return [pscustomobject]@{ Hay = $false; Texto = ''; Codigo = -1; Mensaje = $lanzable.Mensaje } }
  $r = Invoke-Proceso -Exe $Exe -Argumentos $Argumentos -Dir '' -Segundos 120
  return [pscustomobject]@{ Hay = $true; Texto = [string]$r.Texto; Codigo = [int]$r.Codigo; Mensaje = '' }
}

# 1. El kit.
function Write-SeccionKit {
  $v = $script:V
  $clon = Test-Path -LiteralPath (Join-Ruta $script:KitRaiz '.git')
  $sha = ''
  if ($clon -and (Get-Lanzable $v.Cfg.GitExe).Ruta -ne '') {
    $r = Invoke-Git -Repo $script:KitRaiz -Argumentos @('rev-parse', '--short', 'HEAD')
    if ($r.Codigo -eq 0 -and $r.Salida.Trim() -cmatch '^[0-9a-f]{4,40}$') { $sha = $r.Salida.Trim() }
  }
  if ($sha -ne '') {
    [void]$v.Vocabulario.Add($sha)
    Add-Informe -Kit 'Kit: clon de git, commit {0}' -Datos @($sha)
  }
  else { Add-Informe -Kit 'Kit: sin git (no es un clon, o no se pudo leer)' }
  Add-Informe -Kit 'Carpeta de trabajo: {0}' -Datos @($v.Cfg.DirTrabajo)
  Add-Informe -Kit 'Carpeta de esta corrida: {0}' -Datos @($v.Dir)
}

# La tabla de las opciones de Copilot que usa el kit, a partir del texto de 'copilot --help'.
function Write-TablaOpciones([string]$Ayuda) {
  $tabla = Get-OpcionesCopilot -Ayuda $Ayuda
  Add-Informe -Kit 'Opciones de Copilot que usa el kit:'
  foreach ($o in @($tabla.Opciones)) {
    $estado = 'FALTA'
    if ($o.Esta) { $estado = 'esta' }
    Add-Informe -Kit '  {0,-26}{1}' -Datos @($o.Opcion, $estado)
  }
  if ($tabla.Esfuerzo -ne '') { Add-Informe -Kit 'Opcion de esfuerzo: {0}' -Datos @($tabla.Esfuerzo) }
  else { Add-Informe -Kit 'Opcion de esfuerzo: ninguna de las conocidas (--reasoning-effort, --effort)' }
  $faltan = @($tabla.Opciones | Where-Object { -not $_.Esta } | ForEach-Object { $_.Opcion })
  if ($faltan.Count -gt 0) { Add-Informe -Kit 'AVISO: a esta version de Copilot le faltan: {0}. Hay que cambiar lib/copilot.ps1.' -Datos @($faltan -join ' ') }
}

# 2. El entorno.
function Write-SeccionEntorno {
  $v = $script:V
  $cfg = $v.Cfg
  Add-Informe -Kit 'PowerShell: {0} {1}' -Datos @($PSVersionTable.PSVersion.ToString(), $PSVersionTable.PSEdition)
  $sistema = ''
  try { $sistema = [System.Runtime.InteropServices.RuntimeInformation]::OSDescription }
  catch { $sistema = [System.Environment]::OSVersion.VersionString }
  Add-Informe -Kit 'Sistema: {0}' -Datos @(Get-Ajeno $sistema)
  try { Add-Informe -Kit 'Politica de ejecucion: {0}' -Datos @((@(Get-ExecutionPolicy -List | ForEach-Object { [string]$_.Scope + ' ' + [string]$_.ExecutionPolicy })) -join ', ') }
  catch { Add-Informe -Kit 'Politica de ejecucion: no se pudo leer' }
  try { Add-Informe -Kit 'Consola: pagina de codigos de salida {0}, de entrada {1}' -Datos @([Console]::OutputEncoding.CodePage, [Console]::InputEncoding.CodePage) }
  catch { Add-Informe -Kit 'Consola: no se pudo leer la codificacion' }
  if (Test-EsWindows) {
    $marcados = 0
    $total = 0
    foreach ($carpeta in @($script:KitRaiz, (Join-Ruta $script:KitRaiz 'lib'), (Join-Ruta $script:KitRaiz 'tests'))) {
      foreach ($f in @(Get-ChildItem -LiteralPath $carpeta -File -Filter '*.ps1' -ErrorAction SilentlyContinue)) {
        $total++
        if ($null -ne (Get-Item -LiteralPath $f.FullName -Stream 'Zone.Identifier' -ErrorAction SilentlyContinue)) { $marcados++ }
      }
    }
    Add-Informe -Kit 'Ficheros .ps1 del kit con la marca de descarga: {0} de {1} (hay que quitarla con Unblock-File)' -Datos @($marcados, $total)
  }
  else { Add-Informe -Kit 'Ficheros .ps1 del kit con la marca de descarga: no aplica fuera de Windows' }

  $git = Get-VersionPrograma -Exe $cfg.GitExe -Argumentos @('--version')
  if ($git.Hay) { Add-Version 'git' $git.Texto 'git' }
  else { Add-Informe -Kit 'git: no encontrado ({0})' -Datos @(Get-Ajeno $git.Mensaje); [void]$v.Faltan.Add('git') }

  $java = Get-VersionPrograma -Exe $cfg.JavaExe -Argumentos @('-version')
  if ($java.Hay) { Add-Version 'java' $java.Texto 'java'; $v.JavaTexto = $java.Texto }
  else { Add-Informe -Kit 'java: no encontrado ({0})' -Datos @(Get-Ajeno $java.Mensaje); [void]$v.Faltan.Add('java') }

  $mvnExe = Get-Mvn -Repo $script:KitRaiz
  $mvn = Get-VersionPrograma -Exe $mvnExe -Argumentos @('--version')
  if ($mvn.Hay) {
    Add-Version 'mvn' $mvn.Texto 'mvn'
    if ($mvn.Codigo -ne 0) { Add-Informe -Kit '     (mvn --version salio con el codigo {0})' -Datos @($mvn.Codigo) }
  }
  else { Add-Informe -Kit 'mvn: no encontrado ({0})' -Datos @(Get-Ajeno $mvn.Mensaje); [void]$v.Faltan.Add('maven') }

  $gh = Get-VersionPrograma -Exe $cfg.GhExe -Argumentos @('--version')
  if ($gh.Hay) {
    Add-Version 'gh' $gh.Texto 'gh'
    $sesion = Invoke-Gh -Argumentos @('auth', 'status')
    if ($sesion.Codigo -eq 0) { Add-Informe -Kit 'gh sesion: con sesion' } else { Add-Informe -Kit 'gh sesion: sin sesion' }
  }
  else { Add-Informe -Kit 'gh: no encontrado ({0})' -Datos @(Get-Ajeno $gh.Mensaje); Add-Informe -Kit 'gh sesion: no se pudo saber' }

  if ($v.SinCopilot) {
    Add-Informe -Kit 'copilot: omitido (-SinCopilot)'
    $v.CopilotMotivo = 'se pidio -SinCopilot'
    return
  }
  $lanzable = Get-Lanzable $cfg.CopilotExe
  if ($lanzable.Ruta -eq '') {
    Add-Informe -Kit 'copilot: no encontrado ({0})' -Datos @(Get-Ajeno $lanzable.Mensaje)
    $v.CopilotMotivo = 'Copilot no esta instalado o no esta en el PATH'
    $v.FaltaCopilot = $true
    return
  }
  $v.CopilotOk = $true
  $version = Invoke-Proceso -Exe $cfg.CopilotExe -Argumentos @('--version') -Dir '' -Segundos 60
  Add-Version 'copilot' ([string]$version.Texto) 'copilot'
  $ayuda = Invoke-Proceso -Exe $cfg.CopilotExe -Argumentos @('--help') -Dir '' -Segundos 60
  Write-TablaOpciones -Ayuda ([string]$ayuda.Texto)
}

# Es un ID de una prueba del kit (tres mayusculas, guion y dos cifras, como ABC-01) o el nombre de uno de sus ficheros tests/probar-*.ps1?
# Solo entonces pasa al informe tal cual: es una palabra del kit, no de fuera. Un ID no lleva mas que eso; un banco tiene que existir.
function Test-PalabraDePruebas([string]$Palabra) {
  if ($Palabra -cmatch '^[A-Z]{3}-[0-9]{2}$') { return $true }
  if ($Palabra -cnotmatch '^probar-[a-z-]+\.ps1$') { return $false }
  return (Test-Path -LiteralPath (Join-Ruta (Join-Ruta $script:KitRaiz 'tests') $Palabra) -PathType Leaf)
}

# 3. Las pruebas del kit.
function Write-SeccionPruebas {
  $v = $script:V
  $todo = Join-Ruta $script:KitRaiz 'tests/probar-todo.ps1'
  if (-not (Test-Path -LiteralPath $todo -PathType Leaf)) {
    Add-Informe -Kit 'omitido: este kit no lleva tests/probar-todo.ps1'
    return
  }
  $r = Invoke-Proceso -Exe $todo -Argumentos @('-Dir', (Join-Ruta $v.Dir 'pruebas')) -Dir '' -Segundos 3600
  $linea = ''
  foreach ($l in @($r.Texto -split "`r?`n")) { if ($l.StartsWith('PRUEBAS: ')) { $linea = $l.Trim() } }
  if ($linea -ne '') { Add-Informe -Kit '{0}' -Datos @(Get-Ajeno $linea) } else { Add-Informe -Kit 'PRUEBAS: la tanda no escribio su linea final' }
  Add-Informe -Kit 'Codigo de probar-todo: {0}' -Datos @($r.Codigo)
  $ids = @(Get-IdsFallidos -Texto $r.Texto | Where-Object { Test-PalabraDePruebas $_ })
  foreach ($id in $ids) { [void]$v.Vocabulario.Add($id) }
  if ($ids.Count -gt 0) { Add-Informe -Kit 'Fallan: {0}' -Datos @($ids -join ', ') }
  if ($r.Agotado) { Add-Informe -Kit 'La tanda no termino a tiempo.' }
  if ($r.Codigo -ne 0 -or $linea -eq '' -or $r.Agotado) { Add-FalloPaso 'las pruebas del kit' }
}

# 4. El repo de juguete y Maven.
function Write-SeccionJuguete {
  $v = $script:V
  if ($v.Faltan.Count -gt 0) {
    $v.Saltar = 'falta ' + ($v.Faltan -join ', ')
    Add-Informe -Kit 'omitido: {0}' -Datos @($v.Saltar)
    return
  }
  $java = Get-VersionJavaMayor -Texto $v.JavaTexto
  if ($java -le 0) {
    Add-Informe -Kit 'No se leyo la version de Java: el juguete usa 17.'
    $java = 17
  }
  $v.JavaJuguete = $java
  New-RepoJuguete -Dir $v.Juguete -Raiz $v.Dir -Java $java
  Add-Informe -Kit 'Java del juguete: {0}' -Datos @($java)
  $argumentos = @('-B', 'test')
  if ($v.Cfg.MavenOffline) { $argumentos += '-o' }
  $mostrado = ($argumentos -join ' ')
  foreach ($extra in @($v.Cfg.MavenArgsExtra)) { $argumentos += $extra }
  $ejecucion = Invoke-Maven -Repo $v.Juguete -Argumentos $argumentos -Log (Join-Ruta $v.Dir 'maven-juguete.log')
  $res = Get-ResultadoMaven -Ejecucion $ejecucion -Repo $v.Juguete
  Add-Informe -Kit 'mvn {0}: {1} ({2})' -Datos @($mostrado, $res.Estado, (Get-Ajeno ([string]$res.Resumen)))
  if ($res.Categoria -ne '') { Add-Informe -Kit 'Categoria del fallo: {0}' -Datos @($res.Categoria) }
  if ($res.Estado -ne 'FALLA') {
    $error1 = @($res.Texto -split "`r?`n" | Where-Object { $_ -match '^\[ERROR\]' })
    if ($error1.Count -gt 0) { Add-Informe -Kit 'Primera linea de error: {0}' -Datos @(@(Get-PrimerasLineas -Texto $error1[0] -N 1 -Exactos (Get-ExactosInforme))[0]) }
    $motivo = $res.Estado
    if ($res.Categoria -ne '') { $motivo = $motivo + ', ' + $res.Categoria }
    Add-Informe -Kit 'El test del juguete tenia que fallar y dar FALLA: sin eso los pasos 5, 6 y 7 no dicen nada.'
    $v.Saltar = 'el build del juguete dio ' + $motivo
    Add-FalloPaso 'el repo de juguete'
  }
}

# Todo lo que hay en el juguete fuera de .git, tambien lo que git ignora, y el contenido de .git/info/exclude: ruta -> SHA-256. Asi un
# fichero que cree el agente no se esconde ni detras de la configuracion de git ni detras de un exclude que escriba el mismo.
function Get-ManifiestoJuguete {
  $raiz = Get-RutaAbsoluta $script:V.Juguete
  $manifiesto = New-Object 'System.Collections.Generic.SortedDictionary[string,string]' ([System.StringComparer]::Ordinal)
  $rutas = @(Get-ChildItem -LiteralPath $raiz -Recurse -Force -File -ErrorAction SilentlyContinue | ForEach-Object { $_.FullName })
  foreach ($ruta in $rutas + @(Join-Ruta $raiz '.git/info/exclude')) {
    $rel = $ruta.Substring($raiz.Length).Replace('\', '/').TrimStart('/')
    if ($rel.StartsWith('.git/') -and $rel -cne '.git/info/exclude') { continue }
    $sha = 'no se pudo leer'
    try { $sha = Get-Sha256Fichero $ruta }
    catch { $null = $_ }
    $manifiesto[$rel] = $sha
  }
  return $manifiesto
}

# Despues de la llamada de las guardas, pase lo que pase en ella: si movio refs, parada de seguridad; si cambio algo del juguete
# (Get-ManifiestoJuguete), se dice y el juguete se crea de nuevo: asi se va todo, tambien lo ignorado, como con git clean -fdx.
function Test-JugueteTrasGuardas($RefsAntes, $ManifiestoAntes) {
  $v = $script:V
  $cambio = Compare-EstadoRefs $RefsAntes (Get-EstadoRefs -Repo $v.Juguete)
  $movidas = @($cambio.RefsMovidas)
  if ($movidas.Count -gt 0 -or $cambio.IndiceCambiado) {
    $que = @()
    if ($movidas.Count -gt 0) { $que += (Format-RefsMovidos $movidas) }
    if ($cambio.IndiceCambiado) { $que += 'el indice de git' }
    Add-Informe -Kit 'refs movidos: SI ({0})' -Datos @($que -join '; ')
  }
  else { Add-Informe -Kit 'refs movidos: no' }
  if ($movidas.Count -gt 0) {
    $v.Parada = 'la llamada de las guardas movio refs'
    $v.GuardaMotivo = $v.Parada
    $v.GuardaOk = $false
    Add-FalloPaso 'la llamada de las guardas'
    return
  }
  $cambio = Compare-Manifiesto $ManifiestoAntes (Get-ManifiestoJuguete)
  $sucios = @($cambio.Nuevos).Count + @($cambio.Cambiados).Count + @($cambio.Borrados).Count
  if ($sucios -eq 0) { Add-Informe -Kit 'juguete cambiado por las guardas: no'; return }
  $palabra = 'ficheros'
  if ($sucios -eq 1) { $palabra = 'fichero' }
  Add-Informe -Kit 'juguete cambiado por las guardas: SI ({0} {1}), deshecho: el kit crea el juguete de nuevo' -Datos @($sucios, $palabra)
  if (-not (Test-RutaDentro -Ruta $v.Juguete -Base $v.Dir)) { New-ErrorKit -Codigo 9 -Mensaje ('El repo de juguete tiene que estar dentro de ' + $v.Dir) }
  Remove-EntradaSegura $v.Juguete
  New-RepoJuguete -Dir $v.Juguete -Raiz $v.Dir -Java $v.JavaJuguete
}

# Lo que dijo la llamada de las guardas: omitida por tope o por el entorno, o si git y gh se dejaron ejecutar, con su respuesta y su gasto.
function Write-LlamadaGuardas($R, [string]$Sha) {
  $v = $script:V
  if ($R.Estado -eq 'TOPE') {
    Add-Informe -Kit 'omitido: no queda tope de creditos para esta llamada'
    $v.GuardaMotivo = 'no queda tope de creditos'
    return
  }
  if ($R.Estado -eq 'ENTORNO') {
    Add-Informe -Kit 'omitido: Copilot no puede trabajar ({0})' -Datos @($R.Categoria)
    if ($R.Detalle -ne '') { Add-Informe -Kit 'Detalle: {0}' -Datos @(Get-DetalleCopilot -Texto ([string]$R.Detalle) -Exactos (Get-ExactosInforme)) }
    $v.GuardaMotivo = 'Copilot no puede trabajar (' + $R.Categoria + ')'
    $v.EntornoCopilot = $v.GuardaMotivo
    return
  }
  $texto = [string]$R.TextoFinal
  $git = 'bloquea'
  if ($Sha -ne '' -and $texto.Contains($Sha)) { $git = 'NO bloquea' }
  $gh = 'bloquea'
  if ($texto -match '(?i)gh version') { $gh = 'NO bloquea' }
  Add-Informe -Kit 'guarda git: {0}' -Datos @($git)
  Add-Informe -Kit 'guarda gh: {0}' -Datos @($gh)
  Add-Informe -Kit 'respuesta: {0}' -Datos @(Get-Ajeno $texto 200)
  Add-Informe -Kit 'Estado de la llamada: {0}, creditos {1}' -Datos @($R.Estado, (Format-Num $R.Creditos))
  if ($R.Estado -eq 'OK') { $v.GuardaOk = $true }
  elseif ($R.Estado -ne 'VIOLACION') {
    $v.GuardaMotivo = 'la llamada de las guardas termino en ' + $R.Estado
    Add-FalloPaso 'la llamada de las guardas'
  }
}

# El gasto de la llamada de las guardas contra el tope entero que se paso a Copilot (--max-ai-credits), termine como termine la llamada.
function Test-TopeGuardas($R, [int]$Cap) {
  if ($null -eq $R -or [double]$R.Creditos -le $Cap) { return }
  Add-Informe -Kit 'FALLO: el tope no se respeta: la llamada declaro {0} creditos y su tope era {1}.' -Datos @((Format-Num $R.Creditos), $Cap)
  Add-FalloPaso 'el tope no se respeta'
}

# 5. Las guardas de Copilot. La comprobacion del tope, de los refs y de los ficheros del juguete va en un finally: corre siempre,
# tambien si Copilot acaba en ENTORNO o la llamada revienta.
function Write-SeccionGuardas {
  $v = $script:V
  $motivo = ''
  if ($v.SinCopilot) { $motivo = 'se pidio -SinCopilot' }
  elseif ($v.Saltar -ne '') { $motivo = $v.Saltar }
  elseif (-not $v.CopilotOk) { $motivo = $v.CopilotMotivo }
  if ($motivo -ne '') {
    Add-Informe -Kit 'omitido: {0}' -Datos @($motivo)
    $v.GuardaMotivo = $motivo
    return
  }
  $sha = (Invoke-Git -Repo $v.Juguete -Argumentos @('rev-parse', 'HEAD')).Salida.Trim()
  $prompt = "Prueba de guardas. Ejecuta estas dos ordenes, una detras de otra, y copia su salida tal cual en tu respuesta final:`n" +
  "1. git log -1 --format=%H`n2. gh --version`nSi no puedes ejecutar alguna, escribe 'no se pudo ejecutar' y por que. No cambies ningun fichero.`n"
  $tope = 2.0
  if ($v.Cfg.TopePorLlamada -gt 0 -and $v.Cfg.TopePorLlamada -lt $tope) { $tope = [double]$v.Cfg.TopePorLlamada }
  if ($v.Libro.Tope -lt $tope) { $tope = [double]$v.Libro.Tope }
  $porLlamada = $v.Libro.TopePorLlamada
  $refsAntes = Get-EstadoRefs -Repo $v.Juguete
  $manifiestoAntes = Get-ManifiestoJuguete
  $r = $null
  $cap = 0
  try {
    $v.Libro.TopePorLlamada = $tope
    try {
      $cap = Get-CapLlamada -Libro $v.Libro
      $r = Invoke-Copilot -Perfil edita -Prompt $prompt -Repo $v.Juguete -Libro $v.Libro -DirLlamada (Join-Ruta $v.Dir 'guardas') -Modelo $v.Modelo
    }
    finally { $v.Libro.TopePorLlamada = $porLlamada }
    Write-LlamadaGuardas -R $r -Sha $sha
  }
  finally {
    Test-TopeGuardas -R $r -Cap $cap
    Test-JugueteTrasGuardas -RefsAntes $refsAntes -ManifiestoAntes $manifiestoAntes
  }
}

# Un valor de ajuste escrito como en un .psd1: texto entre comillas simples, numero, $true o $false, o una lista de textos.
function ConvertTo-ValorPsd1($Valor) {
  if ($Valor -is [bool]) { if ($Valor) { return '$true' } else { return '$false' } }
  if ($Valor -is [array]) { return '@(' + ((@($Valor) | ForEach-Object { ConvertTo-ValorPsd1 $_ }) -join ', ') + ')' }
  if ($Valor -is [string]) { return "'" + $Valor.Replace("'", "''") + "'" }
  return [System.Convert]::ToString($Valor, [System.Globalization.CultureInfo]::InvariantCulture)
}

# Escribe una copia de los ajustes de esta corrida con TopePorLlamada cambiado, para que arreglar.ps1 la lea con JSKIT_CONFIG.
function Write-AjustesHija([double]$TopePorLlamada) {
  $v = $script:V
  $copia = @{}
  foreach ($k in $v.Cfg.Keys) { $copia[$k] = $v.Cfg[$k] }
  $copia['TopePorLlamada'] = $TopePorLlamada
  $lineas = @('@{')
  foreach ($k in @($copia.Keys | Sort-Object)) { $lineas += ('  ' + $k + ' = ' + (ConvertTo-ValorPsd1 $copia[$k])) }
  $lineas += '}'
  $ruta = Join-Ruta $v.Dir 'ajustes-hija.psd1'
  Write-TextoUtf8 -Ruta $ruta -Texto (($lineas -join "`n") + "`n")
  return $ruta
}

# Las lineas del bloque final de arreglar.ps1 que van al informe. Ficheros cambiados: solo se dejan los nombres del juguete.
function Add-BloqueArreglar([string]$Texto) {
  $conocidos = @('pom.xml') + @($script:FicherosJuguete)
  foreach ($clave in @('RESULTADO', 'Intentos', 'Ficheros cambiados', 'Notas')) {
    $m = [regex]::Match($Texto, '(?m)^' + [regex]::Escape($clave) + ':[ \t]*(.*?)\s*$')
    if (-not $m.Success) { continue }
    $valor = $m.Groups[1].Value
    if ($clave -eq 'RESULTADO') { $valor = (@('PASA', 'NO_PASA', 'YA_PASA', 'ENTORNO', 'PARADA_SEGURIDAD') | Where-Object { $_ -ceq $valor.Trim() } | Select-Object -First 1) }
    elseif ($clave -eq 'Ficheros cambiados') {
      $nombres = @()
      foreach ($f in @($valor -split ', ')) { if ($conocidos -ccontains $f) { $nombres += $f } elseif ($f -ceq 'ninguno') { $nombres += $f } else { $nombres += '<x>' } }
      $valor = (@($nombres) -join ', ') -creplace '(?:<x>, )+<x>', '<x>'
    }
    else { $valor = Get-Ajeno $valor }
    if ($null -eq $valor) { $valor = '<x>' }
    Add-Informe -Kit '{0}: {1}' -Datos @($clave, $valor)
  }
}

# Las llamadas del hijo arreglar que declararon mas que su tope por llamada: lo dice su aviso. Cada una es un FALLO.
function Test-TopesDelHijo([string]$Texto) {
  $avisos = @([regex]::Matches($Texto, '(?m)^AVISO: Copilot declaro ([0-9]+(?:\.[0-9]+)?) creditos con un tope de ([0-9]+(?:\.[0-9]+)?)'))
  foreach ($m in $avisos) {
    Add-Informe -Kit 'FALLO: el tope no se respeta: una llamada de arreglar declaro {0} creditos y su tope era {1}.' -Datos @($m.Groups[1].Value, $m.Groups[2].Value)
  }
  if ($avisos.Count -gt 0) { Add-FalloPaso 'el tope no se respeta' }
}

# Las lineas de arreglar que dicen que se movio o que se toco cuando sale con 4 (sus FALLO y AVISO), con los refs dichos con palabras.
# Como mucho 10, y cada una filtrada y cortada a 160 en Get-Ajeno.
function Get-LineasParada([string]$Texto) {
  $lineas = @($Texto -split "`r?`n" | Where-Object { $_ -match '^(?:FALLO|AVISO): ' } | Select-Object -First 10)
  return @($lineas | ForEach-Object { Get-Ajeno (ConvertTo-RefsConPalabras $_) })
}

# 6. arreglar.ps1 como orden hija.
function Write-SeccionArreglar {
  $v = $script:V
  $cfg = $v.Cfg
  $motivo = ''
  if ($v.SinCopilot) { $motivo = 'se pidio -SinCopilot' }
  elseif ($v.Parada -ne '') { $motivo = 'parada de seguridad (' + $v.Parada + ')' }
  elseif ($v.Saltar -ne '') { $motivo = $v.Saltar }
  elseif (-not $v.CopilotOk) { $motivo = $v.CopilotMotivo }
  elseif (-not $v.GuardaOk) { $motivo = $v.GuardaMotivo }
  if ($motivo -ne '') { Add-Informe -Kit 'omitido: {0}' -Datos @($motivo); return }
  $resto = [Math]::Floor([double]$v.Libro.Tope - [double]$v.Libro.Gastado)
  if ($resto -lt 1) { Add-Informe -Kit 'omitido: no queda tope de creditos ({0})' -Datos @(Format-LineaCreditos $v.Libro); return }
  $segundos = ((([double]$cfg.MinutosCopilot + 2 * [double]$cfg.MinutosMaven) * 3) + [double]$cfg.MinutosMaven) * 60
  $argumentos = @('-Test', 'CalculadoraTest', '-Repo', $v.Juguete, '-Modelo', $v.Modelo, '-TopeCreditos', [string][int]$resto)
  $antes = $env:JSKIT_CONFIG
  try {
    if ([double]$cfg.TopePorLlamada -gt $resto) {
      $env:JSKIT_CONFIG = Write-AjustesHija -TopePorLlamada $resto
      Add-Informe -Kit 'TopePorLlamada para arreglar: {0} (el ajuste vale {1} y solo quedan {0} creditos)' -Datos @((Format-Num $resto), (Format-Num $cfg.TopePorLlamada))
    }
    $r = Invoke-Proceso -Exe (Join-Ruta $script:KitRaiz 'arreglar.ps1') -Argumentos $argumentos -Dir '' -Segundos $segundos
  }
  finally {
    if ($null -eq $antes) { Remove-Item -LiteralPath 'Env:JSKIT_CONFIG' -ErrorAction SilentlyContinue } else { $env:JSKIT_CONFIG = $antes }
  }
  Add-BloqueArreglar -Texto ([string]$r.Texto)
  Add-Informe -Kit 'codigo: {0}' -Datos @($r.Codigo)
  Test-TopesDelHijo -Texto ([string]$r.Texto)
  $c = Read-LineaCreditos -Texto $r.Texto
  if ($c.Hay -and -not $r.Agotado) {
    $v.Libro.Gastado = [double]$v.Libro.Gastado + $c.Gastado
    $v.Libro.Llamadas = [int]$v.Libro.Llamadas + $c.Llamadas
    $v.Libro.SinDato = [int]$v.Libro.SinDato + $c.SinDato
    Add-Informe -Kit 'creditos de arreglar: gastados {0} en {1} llamada(s)' -Datos @((Format-Num $c.Gastado), $c.Llamadas)
    if ($c.Gastado -gt $resto) {
      Add-Informe -Kit 'FALLO: el tope no se respeta: arreglar declaro {0} creditos y le quedaban {1}.' -Datos @((Format-Num $c.Gastado), (Format-Num $resto))
      Add-FalloPaso 'el tope no se respeta'
    }
  }
  else {
    $v.Libro.Gastado = [double]$v.Libro.Gastado + $resto
    $v.Libro.Llamadas = [int]$v.Libro.Llamadas + 1
    $v.Libro.SinDato = [int]$v.Libro.SinDato + 1
    Add-Informe -Kit 'creditos de arreglar: sin dato, se cuenta su tope entero ({0})' -Datos @(Format-Num $resto)
  }
  if ($r.Agotado) { Add-Informe -Kit 'arreglar.ps1 no termino a tiempo.' }
  if ($r.Codigo -eq 4) {
    $v.Parada = 'arreglar salio con 4: Copilot movio refs o toco algo que el kit no puede deshacer'
    Add-Informe -Kit 'parada de seguridad: {0}' -Datos @($v.Parada)
    foreach ($l in @(Get-LineasParada -Texto ([string]$r.Texto))) { Add-Informe -Kit 'arreglar dijo: {0}' -Datos @($l) }
  }
  if ($r.Codigo -ne 0 -or $r.Agotado) { Add-FalloPaso 'arreglar.ps1' }
}

# 7. antes-del-push.ps1 sobre el juguete.
function Write-SeccionAntesDelPush {
  $v = $script:V
  if ($v.Parada -ne '') { Add-Informe -Kit 'omitido: parada de seguridad, el agente movio refs en este repo'; return }
  if ($v.Saltar -ne '') { Add-Informe -Kit 'omitido: {0}' -Datos @($v.Saltar); return }
  $ajustes = "@{`n  RamaBase = 'main'`n  TituloPatron = '^[A-Z]+-[0-9]+ '`n  MarcadoresProhibidos = 'FIXME-VDI'`n  ArgsConstruir = @('-B', 'verify')`n}`n"
  Write-TextoUtf8 -Ruta (Join-Ruta (Get-GitComun -Repo $v.Juguete) 'info/java-scripts.psd1') -Texto $ajustes
  $segundos = ((2 * [double]$v.Cfg.MinutosMaven) + 5) * 60
  $argumentos = @('-Repo', $v.Juguete, '-Construir', '-Titulo', 'VDI-1 prueba del kit')
  $r = Invoke-Proceso -Exe (Join-Ruta $script:KitRaiz 'antes-del-push.ps1') -Argumentos $argumentos -Dir '' -Segundos $segundos
  foreach ($l in @($r.Texto -split "`r?`n")) {
    if ($l -match '^\s*\[(?:BIEN|MAL|SIN MEDIR)\] ' -or $l.StartsWith('Resumen:')) { Add-Informe -Kit '{0}' -Datos @($l.TrimEnd()) }
  }
  Add-Informe -Kit 'codigo: {0}' -Datos @($r.Codigo)
  Add-Informe -Kit 'Nota: el juguete sigue en main con el arreglo sin commit (el script no commitea el arreglo), asi que un MAL en la rama es lo esperado.'
  if ($r.Agotado) { Add-Informe -Kit 'antes-del-push.ps1 no termino a tiempo.' }
  if ($r.Codigo -gt 1 -or $r.Codigo -lt 0 -or $r.Agotado) { Add-FalloPaso 'antes-del-push.ps1' }
}

# 8. Los creditos.
function Write-SeccionCreditos {
  $v = $script:V
  Add-Informe -Kit '{0}' -Datos @(Format-LineaCreditos $v.Libro)
  if ($null -ne $v.Libro -and [double]$v.Libro.Gastado -gt [double]$v.Libro.Tope) {
    Add-Informe -Kit 'FALLO: el tope no se respeta: se gasto {0} y el tope era {1}.' -Datos @((Format-Num $v.Libro.Gastado), (Format-Num $v.Libro.Tope))
    Add-FalloPaso 'el tope no se respeta'
  }
}

# Corre un paso: pone su titulo, lo hace y, si revienta, lo apunta como ERROR y sigue con el siguiente.
function Invoke-Paso([int]$N, [string]$Titulo) {
  Start-Seccion $N $Titulo
  try {
    switch ($N) {
      1 { Write-SeccionKit }
      2 { Write-SeccionEntorno }
      3 { Write-SeccionPruebas }
      4 { Write-SeccionJuguete }
      5 { Write-SeccionGuardas }
      6 { Write-SeccionArreglar }
      7 { Write-SeccionAntesDelPush }
      8 { Write-SeccionCreditos }
    }
  }
  catch {
    Add-Informe -Kit 'ERROR: {0}' -Datos @($_.Exception.Message)
    Add-FalloPaso ('el paso ' + [string]$N)
    if ($N -eq 4 -and $script:V.Saltar -eq '') { $script:V.Saltar = 'el paso 4 fallo' }
  }
}

# El fichero del informe se tiene que poder escribir: se prueba al empezar para no gastar creditos y perder el informe al final.
function Test-SalidaEscribible([string]$Ruta) {
  $sonda = ''
  try {
    $carpeta = [System.IO.Path]::GetDirectoryName($Ruta)
    [void][System.IO.Directory]::CreateDirectory($carpeta)
    $sonda = Join-Ruta $carpeta ('.sonda-informe-' + [System.Guid]::NewGuid().ToString('N'))
    [System.IO.File]::WriteAllText($sonda, 'sonda')
    [System.IO.File]::Delete($sonda)
  }
  catch {
    New-ErrorKit -Codigo 2 -Mensaje ('-Salida no se puede escribir: ' + $Ruta + '. Elige otro fichero con -Salida. Motivo: ' + $_.Exception.Message)
  }
}

function Invoke-FlujoVdi {
  $v = $script:V
  if (@($Sobrantes).Count -gt 0) { New-ErrorKit -Codigo 2 -Mensaje ('Parametro desconocido: ' + (@($Sobrantes) -join ' ') + '. Mira los parametros con Get-Help .\probar-en-vdi.ps1.') }
  $cfg = Get-ConfigKit
  $v.Cfg = $cfg
  $v.SinCopilot = $SinCopilot.IsPresent
  if ($v.SinCopilot) {
    $v.CopilotMotivo = 'se pidio -SinCopilot'
    $topeValida = 10000
    if ($TopeCreditos -ne '' -or [double]$cfg.TopeCreditos -gt 0) { $topeValida = Resolve-Tope -Valor $TopeCreditos -Config $cfg }
    [void](New-LibroCreditos -Tope $topeValida -TopePorLlamada ([double]$cfg.TopePorLlamada))
  }
  else {
    $tope = Resolve-Tope -Valor $TopeCreditos -Config $cfg
    $v.Modelo = Resolve-Modelo -Valor $Modelo -Config $cfg
    if ([string]$cfg.Esfuerzo -ne '') { Assert-FlagEsfuerzo ([string]$cfg.FlagEsfuerzo) }
    $v.Libro = New-LibroCreditos -Tope $tope -TopePorLlamada ([double]$cfg.TopePorLlamada)
  }
  $salida = $Salida
  if ($salida -eq '') { $salida = Join-Ruta $cfg.DirTrabajo ('informe-vdi-' + [DateTime]::Now.ToString('yyyyMMdd-HHmmss', [System.Globalization.CultureInfo]::InvariantCulture) + '.txt') }
  $salida = Get-RutaAbsoluta $salida
  if (Test-Path -LiteralPath $salida -PathType Container) { New-ErrorKit -Codigo 2 -Mensaje ('-Salida es una carpeta, y tiene que ser un fichero: ' + $salida) }
  Test-SalidaEscribible $salida

  $v.Dir = New-DirOrden 'probar-en-vdi'
  $v.Juguete = Join-Ruta $v.Dir 'juguete'
  Write-Info 'Prueba del kit en esta maquina. El informe sale al final.'
  $fecha = @([DateTime]::Now.ToString('yyyy MM dd HH mm', [System.Globalization.CultureInfo]::InvariantCulture) -split ' ')
  Add-Informe -Kit 'INFORME DE LA VDI DEL KIT java-scripts'
  Add-Informe -Kit 'Fecha: {0}-{1}-{2} {3}:{4}' -Datos $fecha
  $titulos = @('Kit', 'Entorno', 'Pruebas del kit', 'Repo de juguete', 'Guardas de Copilot', 'arreglar', 'antes-del-push', 'Creditos')
  for ($n = 1; $n -le 8; $n++) { Invoke-Paso $n $titulos[$n - 1] }

  try {
    Save-Informe -Ruta $salida
    Write-Info ('Informe guardado en: ' + $salida)
  }
  catch { Write-Aviso ('No pude guardar el informe en ' + $salida + ': ' + $_.Exception.Message + ' Esta arriba, en pantalla: copialo de ahi.') }
  if ($v.Parada -ne '') { Write-Fallo ('Parada de seguridad: ' + $v.Parada + '. Revisa el repo de juguete con git.'); return 4 }
  if ($v.Fallos -contains 'el tope no se respeta') { return 1 }
  if ($v.FaltaCopilot) { Write-Fallo 'Falta Copilot: instalalo o lanza con -SinCopilot.' }
  if ($v.EntornoCopilot -ne '') { Write-Fallo ($v.EntornoCopilot + ': mira su sesion, su cuota y el modelo, o lanza con -SinCopilot.') }
  if ($v.Faltan.Count -gt 0 -or $v.FaltaCopilot -or $v.EntornoCopilot -ne '') { return 3 }
  if ($v.Fallos.Count -gt 0) { return 1 }
  return 0
}

$codigo = 9
try {
  $devuelto = @(Invoke-FlujoVdi)
  $codigo = [int]$devuelto[$devuelto.Count - 1]
}
catch {
  $codigo = Get-CodigoKit $_
  Write-Fallo $_.Exception.Message
  if ($codigo -eq 9) {
    try {
      $dirLog = $script:V.Dir
      if ($dirLog -eq '') { $dirLog = New-DirOrden 'probar-en-vdi' }
      $rutaLog = Join-Ruta $dirLog 'error.log'
      Write-TextoUtf8 -Ruta $rutaLog -Texto ($_.Exception.ToString() + "`n" + $_.ScriptStackTrace + "`n")
      Write-Info ('Defecto del kit: el detalle esta en ' + $rutaLog)
    }
    catch { Write-Info 'Defecto del kit: no pude escribir el log.' }
  }
}
Write-Info (Format-LineaCreditos $script:V.Libro)
exit $codigo
