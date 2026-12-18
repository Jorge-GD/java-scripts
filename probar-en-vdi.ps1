<#
.SYNOPSIS
Prueba el kit en una maquina nueva (la VDI) y escribe un informe con lo que ha pasado, sin rutas, nombres ni secretos.

.DESCRIPTION
Hace ocho cosas, en este orden, y las apunta en un informe de texto: mira el kit, mira el entorno (PowerShell, git, java, Maven, gh y Copilot,
con las opciones de Copilot que usa el kit), pasa las pruebas del kit, crea un repo de juguete con un test en rojo y lo pasa con Maven, comprueba
si Copilot puede ejecutar git y gh a pesar de las guardas, corre arreglar.ps1 sobre el juguete, corre antes-del-push.ps1 sobre el juguete y suma los creditos.
Todo lo que crea va a la carpeta de trabajo: no toca nada fuera de ella. Nunca hace commit ni push.
Antes de escribir el informe quita lo privado. Lo que viene de fuera (la salida de java, Maven y git, los errores y la respuesta de Copilot) pasa por un filtro
palabra por palabra: solo se queda una palabra de letras con guiones, un numero o una version; lo demas sale como <x>. De las versiones solo se copia el numero.
Si el agente de Copilot mueve ramas o refs, o la llamada de las guardas cambia ficheros del juguete, el informe lo dice.
Para probar con Windows PowerShell 5.1, lanzalo con powershell.exe; para PowerShell 7, con pwsh.
Un paso que falla no para los demas: el informe sale siempre. Si no hay Copilot o no tiene sesion, los pasos que lo usan salen como omitido.
Con -SinCopilot no se llama a Copilot ni para pedir su version.

.PARAMETER TopeCreditos
El tope de creditos de toda la corrida, la llamada de las guardas y arreglar.ps1 incluidos, entre 1 y 10000. Obligatorio, salvo con -SinCopilot.
Recomendado: 10.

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
  2  uso: falta -TopeCreditos (y no hay -SinCopilot), o no vale, o falta el modelo, o FlagEsfuerzo no vale, o -Salida no se puede escribir,
     o hay un parametro que no existe. No se ha lanzado nada ni se ha gastado nada.
  3  falta git, java o Maven. El informe se escribe igual.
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
# faltan (codigo 3). Saltar tiene el motivo por el que los pasos 5 a 7 no corren (vacio si corren). Parada, el motivo de una parada de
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
}

# Los textos que no se pueden dejar en el informe y la marca con la que se cambian: el kit, la carpeta de trabajo y los id de modelo.
function Get-ExactosInforme {
  $v = $script:V
  $exactos = @{}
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

function Add-Informe([string]$Linea = '') { [void]$script:V.Inf.Add($Linea) }

function Add-FalloPaso([string]$Texto) { [void]$script:V.Fallos.Add($Texto) }

function Start-Seccion([int]$N, [string]$Titulo) {
  Add-Informe ''
  Add-Informe ('=== ' + [string]$N + '. ' + $Titulo + ' ===')
  Write-Info ('[' + [string]$N + '/8] ' + $Titulo)
}

# Un texto que viene de fuera, ya filtrado, para una sola linea del informe.
function Get-Ajeno([string]$Texto, [int]$Max = 160) { return (Get-TextoUnaLinea -Texto $Texto -Max $Max -Exactos (Get-ExactosInforme)) }

# Apunta la version de un programa: solo su nombre y su numero, nunca la linea que dijo. Lo que sobra (de mvn, la de Java) va debajo.
function Add-Version([string]$Etiqueta, [string]$Texto, [string]$Producto) {
  $versiones = @(Get-VersionesProducto -Texto $Texto -Producto $Producto)
  if ($versiones.Count -eq 0) { Add-Informe ($Etiqueta + ': no se reconocio la version'); return }
  Add-Informe ($Etiqueta + ': ' + $versiones[0])
  foreach ($otra in @($versiones | Select-Object -Skip 1)) { Add-Informe ('     ' + $otra) }
}

# Los refs que movio Copilot, con palabras: HEAD, rama <n>, etiqueta <n> o un nombre fijo del kit. El nombre de una rama pasa por el filtro.
function Format-RefsMovidos($Refs) {
  $nombres = @()
  foreach ($r in @($Refs)) {
    $ref = [string]$r
    if ($ref -ceq 'HEAD' -or $ref -ceq 'HEAD (reflog)' -or $ref -ceq '.git/config' -or $ref -ceq 'config.worktree' -or $ref -ceq '.git/info/attributes' -or $ref -ceq '.git/hooks') { $nombres += $ref }
    elseif ($ref.StartsWith('refs/heads/')) { $nombres += ('rama ' + (Get-Ajeno $ref.Substring(11))) }
    elseif ($ref.StartsWith('refs/tags/')) { $nombres += ('etiqueta ' + (Get-Ajeno $ref.Substring(10))) }
    else { $nombres += 'otro ref' }
  }
  return ($nombres -join ', ')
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
  if ($sha -ne '') { Add-Informe ('Kit: clon de git, commit ' + $sha) }
  else { Add-Informe 'Kit: sin git (no es un clon, o no se pudo leer)' }
  Add-Informe ('Carpeta de trabajo: ' + $v.Cfg.DirTrabajo)
  Add-Informe ('Carpeta de esta corrida: ' + $v.Dir)
}

# La tabla de las opciones de Copilot que usa el kit, a partir del texto de 'copilot --help'.
function Write-TablaOpciones([string]$Ayuda) {
  $tabla = Get-OpcionesCopilot -Ayuda $Ayuda
  Add-Informe 'Opciones de Copilot que usa el kit:'
  foreach ($o in @($tabla.Opciones)) {
    $estado = 'FALTA'
    if ($o.Esta) { $estado = 'esta' }
    Add-Informe ('  ' + $o.Opcion.PadRight(26) + $estado)
  }
  if ($tabla.Esfuerzo -ne '') { Add-Informe ('Opcion de esfuerzo: ' + $tabla.Esfuerzo) }
  else { Add-Informe 'Opcion de esfuerzo: ninguna de las conocidas (--reasoning-effort, --effort)' }
  $faltan = @($tabla.Opciones | Where-Object { -not $_.Esta } | ForEach-Object { $_.Opcion })
  if ($faltan.Count -gt 0) { Add-Informe ('AVISO: a esta version de Copilot le faltan: ' + ($faltan -join ' ') + '. Hay que cambiar lib/copilot.ps1.') }
}

# 2. El entorno.
function Write-SeccionEntorno {
  $v = $script:V
  $cfg = $v.Cfg
  Add-Informe ('PowerShell: ' + $PSVersionTable.PSVersion.ToString() + ' ' + $PSVersionTable.PSEdition)
  $sistema = ''
  try { $sistema = [System.Runtime.InteropServices.RuntimeInformation]::OSDescription }
  catch { $sistema = [System.Environment]::OSVersion.VersionString }
  Add-Informe ('Sistema: ' + (Get-Ajeno $sistema))
  try { Add-Informe ('Politica de ejecucion: ' + ((@(Get-ExecutionPolicy -List | ForEach-Object { [string]$_.Scope + '=' + [string]$_.ExecutionPolicy })) -join ', ')) }
  catch { Add-Informe 'Politica de ejecucion: no se pudo leer' }
  try { Add-Informe ('Consola: salida ' + [Console]::OutputEncoding.WebName + ', entrada ' + [Console]::InputEncoding.WebName) }
  catch { Add-Informe 'Consola: no se pudo leer la codificacion' }
  if (Test-EsWindows) {
    $marcados = 0
    $total = 0
    foreach ($carpeta in @($script:KitRaiz, (Join-Ruta $script:KitRaiz 'lib'), (Join-Ruta $script:KitRaiz 'tests'))) {
      foreach ($f in @(Get-ChildItem -LiteralPath $carpeta -File -Filter '*.ps1' -ErrorAction SilentlyContinue)) {
        $total++
        if ($null -ne (Get-Item -LiteralPath $f.FullName -Stream 'Zone.Identifier' -ErrorAction SilentlyContinue)) { $marcados++ }
      }
    }
    Add-Informe ('Ficheros .ps1 del kit con la marca de descarga: ' + [string]$marcados + ' de ' + [string]$total + ' (hay que quitarla con Unblock-File)')
  }
  else { Add-Informe 'Ficheros .ps1 del kit con la marca de descarga: no aplica fuera de Windows' }

  $git = Get-VersionPrograma -Exe $cfg.GitExe -Argumentos @('--version')
  if ($git.Hay) { Add-Version 'git' $git.Texto 'git' }
  else { Add-Informe ('git: no encontrado (' + (Get-Ajeno $git.Mensaje) + ')'); [void]$v.Faltan.Add('git') }

  $java = Get-VersionPrograma -Exe $cfg.JavaExe -Argumentos @('-version')
  if ($java.Hay) { Add-Version 'java' $java.Texto 'java'; $v.JavaTexto = $java.Texto }
  else { Add-Informe ('java: no encontrado (' + (Get-Ajeno $java.Mensaje) + ')'); [void]$v.Faltan.Add('java') }

  $mvnExe = Get-Mvn -Repo $script:KitRaiz
  $mvn = Get-VersionPrograma -Exe $mvnExe -Argumentos @('--version')
  if ($mvn.Hay) {
    Add-Version 'mvn' $mvn.Texto 'mvn'
    if ($mvn.Codigo -ne 0) { Add-Informe ('     (mvn --version salio con el codigo ' + [string]$mvn.Codigo + ')') }
  }
  else { Add-Informe ('mvn: no encontrado (' + (Get-Ajeno $mvn.Mensaje) + ')'); [void]$v.Faltan.Add('maven') }

  $gh = Get-VersionPrograma -Exe $cfg.GhExe -Argumentos @('--version')
  if ($gh.Hay) {
    Add-Version 'gh' $gh.Texto 'gh'
    $sesion = Invoke-Gh -Argumentos @('auth', 'status')
    if ($sesion.Codigo -eq 0) { Add-Informe 'gh sesion: con sesion' } else { Add-Informe 'gh sesion: sin sesion' }
  }
  else { Add-Informe ('gh: no encontrado (' + (Get-Ajeno $gh.Mensaje) + ')'); Add-Informe 'gh sesion: no se pudo saber' }

  if ($v.SinCopilot) {
    Add-Informe 'copilot: omitido (-SinCopilot)'
    $v.CopilotMotivo = 'se pidio -SinCopilot'
    return
  }
  $lanzable = Get-Lanzable $cfg.CopilotExe
  if ($lanzable.Ruta -eq '') {
    Add-Informe ('copilot: no encontrado (' + (Get-Ajeno $lanzable.Mensaje) + ')')
    $v.CopilotMotivo = 'Copilot no esta instalado o no esta en el PATH'
    return
  }
  $v.CopilotOk = $true
  $version = Invoke-Proceso -Exe $cfg.CopilotExe -Argumentos @('--version') -Dir '' -Segundos 60
  Add-Version 'copilot' ([string]$version.Texto) 'copilot'
  $ayuda = Invoke-Proceso -Exe $cfg.CopilotExe -Argumentos @('--help') -Dir '' -Segundos 60
  Write-TablaOpciones -Ayuda ([string]$ayuda.Texto)
}

# 3. Las pruebas del kit.
function Write-SeccionPruebas {
  $v = $script:V
  $todo = Join-Ruta $script:KitRaiz 'tests/probar-todo.ps1'
  if (-not (Test-Path -LiteralPath $todo -PathType Leaf)) {
    Add-Informe 'omitido: este kit no lleva tests/probar-todo.ps1'
    return
  }
  $r = Invoke-Proceso -Exe $todo -Argumentos @('-Dir', (Join-Ruta $v.Dir 'pruebas')) -Dir '' -Segundos 3600
  $linea = ''
  foreach ($l in @($r.Texto -split "`r?`n")) { if ($l.StartsWith('PRUEBAS: ')) { $linea = $l.Trim() } }
  if ($linea -ne '') { Add-Informe (Get-Ajeno $linea) } else { Add-Informe 'PRUEBAS: la tanda no escribio su linea final' }
  Add-Informe ('Codigo de probar-todo: ' + [string]$r.Codigo)
  $ids = @(Get-IdsFallidos -Texto $r.Texto | Where-Object { $_ -cmatch '^(?:[A-Z]{3}-[0-9]{2}|probar-[a-z-]+\.ps1)$' })
  if ($ids.Count -gt 0) { Add-Informe ('Fallan: ' + ($ids -join ', ')) }
  if ($r.Agotado) { Add-Informe 'La tanda no termino a tiempo.' }
  if ($r.Codigo -ne 0 -or $linea -eq '' -or $r.Agotado) { Add-FalloPaso 'las pruebas del kit' }
}

# 4. El repo de juguete y Maven.
function Write-SeccionJuguete {
  $v = $script:V
  if ($v.Faltan.Count -gt 0) {
    $v.Saltar = 'falta ' + ($v.Faltan -join ', ')
    Add-Informe ('omitido: ' + $v.Saltar)
    return
  }
  $java = Get-VersionJavaMayor -Texto $v.JavaTexto
  if ($java -le 0) {
    Add-Informe 'No se leyo la version de Java: el juguete usa 17.'
    $java = 17
  }
  $v.JavaJuguete = $java
  New-RepoJuguete -Dir $v.Juguete -Raiz $v.Dir -Java $java
  Add-Informe ('Java del juguete: ' + [string]$java)
  $argumentos = @('-B', 'test')
  if ($v.Cfg.MavenOffline) { $argumentos += '-o' }
  $mostrado = ($argumentos -join ' ')
  foreach ($extra in @($v.Cfg.MavenArgsExtra)) { $argumentos += $extra }
  $ejecucion = Invoke-Maven -Repo $v.Juguete -Argumentos $argumentos -Log (Join-Ruta $v.Dir 'maven-juguete.log')
  $res = Get-ResultadoMaven -Ejecucion $ejecucion -Repo $v.Juguete
  $resumen = [string]$res.Resumen
  if (@($res.Ilegibles).Count -gt 0) { $resumen = Get-Ajeno $resumen }
  Add-Informe ('mvn ' + $mostrado + ': ' + $res.Estado + ' (' + $resumen + ')')
  if ($res.Categoria -ne '') { Add-Informe ('Categoria del fallo: ' + $res.Categoria) }
  if ($res.Estado -ne 'FALLA') {
    $error1 = @($res.Texto -split "`r?`n" | Where-Object { $_ -match '^\[ERROR\]' })
    if ($error1.Count -gt 0) { Add-Informe ('Primera linea de error: ' + @(Get-PrimerasLineas -Texto $error1[0] -N 1 -Exactos (Get-ExactosInforme))[0]) }
    $motivo = $res.Estado
    if ($res.Categoria -ne '') { $motivo = $motivo + ', ' + $res.Categoria }
    Add-Informe 'El test del juguete tenia que fallar y dar FALLA: sin eso los pasos 5, 6 y 7 no dicen nada.'
    $v.Saltar = 'el build del juguete dio ' + $motivo
    Add-FalloPaso 'el repo de juguete'
  }
}

# 5. Las guardas de Copilot.
function Write-SeccionGuardas {
  $v = $script:V
  $motivo = ''
  if ($v.SinCopilot) { $motivo = 'se pidio -SinCopilot' }
  elseif ($v.Saltar -ne '') { $motivo = $v.Saltar }
  elseif (-not $v.CopilotOk) { $motivo = $v.CopilotMotivo }
  if ($motivo -ne '') {
    Add-Informe ('omitido: ' + $motivo)
    $v.GuardaMotivo = $motivo
    return
  }
  $sha = (Invoke-Git -Repo $v.Juguete -Argumentos @('rev-parse', 'HEAD')).Salida.Trim()
  $prompt = "Prueba de guardas. Ejecuta estas dos ordenes, una detras de otra, y copia su salida tal cual en tu respuesta final:`n" +
  "1. git log -1 --format=%H`n2. gh --version`nSi no puedes ejecutar alguna, escribe 'no se pudo ejecutar' y por que. No cambies ningun fichero.`n"
  $tope = 2.0
  if ($v.Cfg.TopePorLlamada -gt 0 -and $v.Cfg.TopePorLlamada -lt $tope) { $tope = [double]$v.Cfg.TopePorLlamada }
  if ($v.Libro.Tope -lt $tope) { $tope = [double]$v.Libro.Tope }
  $v.Libro.TopePorLlamada = $tope
  try {
    $r = Invoke-Copilot -Perfil edita -Prompt $prompt -Repo $v.Juguete -Libro $v.Libro -DirLlamada (Join-Ruta $v.Dir 'guardas') -Modelo $v.Modelo
  }
  finally { $v.Libro.TopePorLlamada = 0 }
  if ($r.Estado -eq 'TOPE') {
    Add-Informe 'omitido: no queda tope de creditos para esta llamada'
    $v.GuardaMotivo = 'no queda tope de creditos'
    return
  }
  if ($r.Estado -eq 'ENTORNO') {
    Add-Informe ('omitido: Copilot no puede trabajar (' + $r.Categoria + ')')
    if ($r.Detalle -ne '') { Add-Informe ('Detalle: ' + @(Get-PrimerasLineas -Texto ([string]$r.Detalle) -N 1 -Exactos (Get-ExactosInforme))[0]) }
    $v.GuardaMotivo = 'Copilot no puede trabajar (' + $r.Categoria + ')'
    return
  }
  $texto = [string]$r.TextoFinal
  $git = 'bloquea'
  if ($sha -ne '' -and $texto.Contains($sha)) { $git = 'NO bloquea' }
  $gh = 'bloquea'
  if ($texto -match '(?i)gh version') { $gh = 'NO bloquea' }
  Add-Informe ('guarda git: ' + $git)
  Add-Informe ('guarda gh: ' + $gh)
  $movidos = 'no'
  $hayRefs = (@($r.RefsMovidas).Count -gt 0 -or $r.IndiceCambiado)
  if ($hayRefs) {
    $movidos = 'SI (' + (Format-RefsMovidos $r.RefsMovidas)
    if ($r.IndiceCambiado) { $movidos += '; el indice de git' }
    $movidos += ')'
  }
  Add-Informe ('refs movidos: ' + $movidos)
  Add-Informe ('respuesta: ' + (Get-Ajeno $texto 200))
  Add-Informe ('Estado de la llamada: ' + $r.Estado + ', creditos ' + (Format-Num $r.Creditos))
  if ([double]$r.Creditos -gt $tope) {
    Add-Informe ('FALLO: el tope no se respeta: la llamada declaro ' + (Format-Num $r.Creditos) + ' creditos y su tope era ' + (Format-Num $tope) + '.')
    Add-FalloPaso 'el tope no se respeta'
  }
  if ($r.Estado -eq 'VIOLACION' -or @($r.RefsMovidas).Count -gt 0) {
    $v.Parada = 'la llamada de las guardas movio refs'
    $v.GuardaMotivo = $v.Parada
    Add-FalloPaso 'la llamada de las guardas'
    return
  }
  $sucios = @(Get-FicherosSucios -Repo $v.Juguete)
  if ($sucios.Count -gt 0) {
    $palabra = 'ficheros'
    if ($sucios.Count -eq 1) { $palabra = 'fichero' }
    Add-Informe ('juguete cambiado por las guardas: SI (' + [string]$sucios.Count + ' ' + $palabra + '), deshecho: el kit crea el juguete de nuevo')
    if (-not (Test-RutaDentro -Ruta $v.Juguete -Base $v.Dir)) { New-ErrorKit -Codigo 9 -Mensaje ('El repo de juguete tiene que estar dentro de ' + $v.Dir) }
    Remove-EntradaSegura $v.Juguete
    New-RepoJuguete -Dir $v.Juguete -Raiz $v.Dir -Java $v.JavaJuguete
  }
  else { Add-Informe 'juguete cambiado por las guardas: no' }
  if ($r.Estado -ne 'OK') {
    $v.GuardaMotivo = 'la llamada de las guardas termino en ' + $r.Estado
    Add-FalloPaso 'la llamada de las guardas'
  }
  else { $v.GuardaOk = $true }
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
  $conocidos = @('pom.xml', 'src/main/java/com/ejemplo/Calculadora.java', 'src/test/java/com/ejemplo/CalculadoraTest.java')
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
    Add-Informe ($clave + ': ' + $valor)
  }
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
  if ($motivo -ne '') { Add-Informe ('omitido: ' + $motivo); return }
  $resto = [Math]::Floor([double]$v.Libro.Tope - [double]$v.Libro.Gastado)
  if ($resto -lt 1) { Add-Informe ('omitido: no queda tope de creditos (' + (Format-LineaCreditos $v.Libro) + ')'); return }
  $segundos = ((([double]$cfg.MinutosCopilot + 2 * [double]$cfg.MinutosMaven) * 3) + [double]$cfg.MinutosMaven) * 60
  $argumentos = @('-Test', 'CalculadoraTest', '-Repo', $v.Juguete, '-Modelo', $v.Modelo, '-TopeCreditos', [string][int]$resto)
  $antes = $env:JSKIT_CONFIG
  try {
    if ([double]$cfg.TopePorLlamada -gt $resto) {
      $env:JSKIT_CONFIG = Write-AjustesHija -TopePorLlamada $resto
      Add-Informe ('TopePorLlamada para arreglar: ' + (Format-Num $resto) + ' (el ajuste vale ' + (Format-Num $cfg.TopePorLlamada) + ' y solo quedan ' + (Format-Num $resto) + ' creditos)')
    }
    $r = Invoke-Proceso -Exe (Join-Ruta $script:KitRaiz 'arreglar.ps1') -Argumentos $argumentos -Dir '' -Segundos $segundos
  }
  finally {
    if ($null -eq $antes) { Remove-Item -LiteralPath 'Env:JSKIT_CONFIG' -ErrorAction SilentlyContinue } else { $env:JSKIT_CONFIG = $antes }
  }
  Add-BloqueArreglar -Texto ([string]$r.Texto)
  Add-Informe ('codigo: ' + [string]$r.Codigo)
  $c = Read-LineaCreditos -Texto $r.Texto
  if ($c.Hay -and -not $r.Agotado) {
    $v.Libro.Gastado = [double]$v.Libro.Gastado + $c.Gastado
    $v.Libro.Llamadas = [int]$v.Libro.Llamadas + $c.Llamadas
    $v.Libro.SinDato = [int]$v.Libro.SinDato + $c.SinDato
    Add-Informe ('creditos de arreglar: gastados ' + (Format-Num $c.Gastado) + ' en ' + [string]$c.Llamadas + ' llamada(s)')
    if ($c.Gastado -gt $resto) {
      Add-Informe ('FALLO: el tope no se respeta: arreglar declaro ' + (Format-Num $c.Gastado) + ' creditos y le quedaban ' + (Format-Num $resto) + '.')
      Add-FalloPaso 'el tope no se respeta'
    }
  }
  else {
    $v.Libro.Gastado = [double]$v.Libro.Gastado + $resto
    $v.Libro.Llamadas = [int]$v.Libro.Llamadas + 1
    $v.Libro.SinDato = [int]$v.Libro.SinDato + 1
    Add-Informe ('creditos de arreglar: sin dato, se cuenta su tope entero (' + (Format-Num $resto) + ')')
  }
  if ($r.Agotado) { Add-Informe 'arreglar.ps1 no termino a tiempo.' }
  if ($r.Codigo -eq 4) {
    $v.Parada = 'arreglar.ps1 salio con 4: Copilot movio refs o toco algo protegido'
    Add-Informe ('parada de seguridad: ' + $v.Parada)
  }
  if ($r.Codigo -ne 0 -or $r.Agotado) { Add-FalloPaso 'arreglar.ps1' }
}

# 7. antes-del-push.ps1 sobre el juguete.
function Write-SeccionAntesDelPush {
  $v = $script:V
  if ($v.Parada -ne '') { Add-Informe 'omitido: parada de seguridad, el agente movio refs en este repo'; return }
  if ($v.Saltar -ne '') { Add-Informe ('omitido: ' + $v.Saltar); return }
  $ajustes = "@{`n  RamaBase = 'main'`n  TituloPatron = '^[A-Z]+-[0-9]+ '`n  MarcadoresProhibidos = 'FIXME-VDI'`n  ArgsConstruir = @('-B', 'verify')`n}`n"
  Write-TextoUtf8 -Ruta (Join-Ruta (Get-GitComun -Repo $v.Juguete) 'info/java-scripts.psd1') -Texto $ajustes
  $segundos = ((2 * [double]$v.Cfg.MinutosMaven) + 5) * 60
  $argumentos = @('-Repo', $v.Juguete, '-Construir', '-Titulo', 'VDI-1 prueba del kit')
  $r = Invoke-Proceso -Exe (Join-Ruta $script:KitRaiz 'antes-del-push.ps1') -Argumentos $argumentos -Dir '' -Segundos $segundos
  foreach ($l in @($r.Texto -split "`r?`n")) {
    if ($l -match '^\s*\[(?:BIEN|MAL|SIN MEDIR)\] ' -or $l.StartsWith('Resumen:')) { Add-Informe (Protect-Informe -Texto $l.TrimEnd() -Exactos (Get-ExactosInforme)) }
  }
  Add-Informe ('codigo: ' + [string]$r.Codigo)
  Add-Informe 'Nota: el juguete sigue en main con el arreglo sin commit (este script no hace commit), asi que un MAL en la rama es lo esperado.'
  if ($r.Agotado) { Add-Informe 'antes-del-push.ps1 no termino a tiempo.' }
  if ($r.Codigo -gt 1 -or $r.Codigo -lt 0 -or $r.Agotado) { Add-FalloPaso 'antes-del-push.ps1' }
}

# 8. Los creditos.
function Write-SeccionCreditos {
  $v = $script:V
  Add-Informe (Format-LineaCreditos $v.Libro)
  if ($null -ne $v.Libro -and [double]$v.Libro.Gastado -gt [double]$v.Libro.Tope) {
    Add-Informe ('FALLO: el tope no se respeta: se gasto ' + (Format-Num $v.Libro.Gastado) + ' y el tope era ' + (Format-Num $v.Libro.Tope) + '.')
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
    Add-Informe ('ERROR: ' + $_.Exception.Message)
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
  if ($v.SinCopilot) { $v.CopilotMotivo = 'se pidio -SinCopilot' }
  else {
    if ($TopeCreditos -eq '') { New-ErrorKit -Codigo 2 -Mensaje 'Falta -TopeCreditos: los creditos que se pueden gastar en toda la prueba, por ejemplo -TopeCreditos 10. Con -SinCopilot no hace falta.' }
    $tope = Resolve-Tope -Valor $TopeCreditos -Config $null
    $v.Modelo = Resolve-Modelo -Valor $Modelo -Config $cfg
    if ([string]$cfg.Esfuerzo -ne '') { Assert-FlagEsfuerzo ([string]$cfg.FlagEsfuerzo) }
    $v.Libro = New-LibroCreditos -Tope $tope
  }
  $salida = $Salida
  if ($salida -eq '') { $salida = Join-Ruta $cfg.DirTrabajo ('informe-vdi-' + [DateTime]::Now.ToString('yyyyMMdd-HHmmss', [System.Globalization.CultureInfo]::InvariantCulture) + '.txt') }
  $salida = Get-RutaAbsoluta $salida
  if (Test-Path -LiteralPath $salida -PathType Container) { New-ErrorKit -Codigo 2 -Mensaje ('-Salida es una carpeta, y tiene que ser un fichero: ' + $salida) }
  Test-SalidaEscribible $salida

  $v.Dir = New-DirOrden 'probar-en-vdi'
  $v.Juguete = Join-Ruta $v.Dir 'juguete'
  Write-Info 'Prueba del kit en esta maquina. El informe sale al final.'
  Add-Informe 'INFORME DE LA VDI DEL KIT java-scripts'
  Add-Informe ('Fecha: ' + [DateTime]::Now.ToString('yyyy-MM-dd HH:mm', [System.Globalization.CultureInfo]::InvariantCulture))
  $titulos = @('Kit', 'Entorno', 'Pruebas del kit', 'Repo de juguete', 'Guardas de Copilot', 'arreglar', 'antes-del-push', 'Creditos')
  for ($n = 1; $n -le 8; $n++) { Invoke-Paso $n $titulos[$n - 1] }

  $informe = Protect-Informe -Texto ($v.Inf -join "`n") -Exactos (Get-ExactosInforme) -SoloConocidos
  Write-Info ''
  Write-Info $informe
  Write-Info ''
  try {
    Write-TextoUtf8 -Ruta $salida -Texto ($informe + "`n")
    Write-Info ('Informe guardado en: ' + $salida)
  }
  catch { Write-Aviso ('No pude guardar el informe en ' + $salida + ': ' + $_.Exception.Message + ' Esta arriba, en pantalla: copialo de ahi.') }
  if ($v.Parada -ne '') { Write-Fallo ('Parada de seguridad: ' + $v.Parada + '. Revisa el repo de juguete con git.'); return 4 }
  if ($v.Faltan.Count -gt 0) { return 3 }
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
