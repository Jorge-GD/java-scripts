<#
donde-estoy.ps1 - En que punto va cada batch y que comando toca ahora. Compatible con Windows PowerShell 5.1 y PowerShell 7. Solo ASCII a proposito.
Solo lee: no escribe en ningun repo ni en las carpetas migracion-*, no llama a Copilot ni a Maven. Con -Panel escribe un unico fichero, panel-datos.js
junto a los scripts (y los git que lanza son de lectura).
Necesita comun.ps1, tareas.ps1, informe.ps1 y la carpeta informe\ junto a este script.

QUE HACE
  Para cada batch da un bloque corto con lo que ya dice el recuadro "Siguiente paso" de la portada (index.html), sin abrir el HTML:
    Punto      la fase en que va (o "terminado") y su fecha: el fin de la pasada o, si sigue corriendo, la del fichero estado.json.
    Siguiente  lo que toca hacer ahora y, debajo, sangrado y listo para copiar, su comando. Es el texto y el comando de la portada
               (Get-SiguientePaso y Get-SiguienteHtml de informe.ps1): este script no los reescribe, solo los pasa a texto plano.
               Si la pasada esta parada y estado.json trae su ayuda (parada.ayuda), debajo va "Para pegar en Copilot:" y el texto.
    Despues    solo si la cobertura medida (la de despues de corregir o, si no la hay, la de antes) esta por debajo de
               CoberturaMinima: dice cuando se midio (la fecha de su fichero), da el comando de rescate.ps1 -Cobertura y,
               debajo, donde mirar si ya se lanzo despues de esa fecha (<migrado>-rescate\.rescate\cobertura-faltan.md).
  Un batch sin datos\estado.json esta "sin empezar": da el comando de migracion.ps1 con -SoloInforme.
  Si junto a los scripts no esta preflight-resultado.txt, empieza diciendo que falta pasar el preflight. Acaba mandando a FLUJO.md.
  Si un batch tiene varias carpetas migracion-*, usa la del estado.json mas reciente.

  Con -Panel, ademas de lo de arriba, escribe <carpeta de los scripts>\panel-datos.js para que panel.html rellene solo las carpetas de cada
  batch y diga en que punto va. Por cada batch con estado.json (los sin empezar no salen) lleva lo que la herramienta ya sabe: las carpetas
  (estado.json y datos\configmap.json), el punto y el siguiente paso (los mismos textos de arriba), la rama del migrado y los commits de su
  carpeta de rescate que aun no estan en ella, la prueba en local, el cierre y, si su repo de configmap existe, los <PENDIENTE que quedan,
  los cambios sin commit, los commits sin push y el ultimo commit. El fichero es ASCII puro (\uXXXX) y no va a git (.gitignore).

  Pensado tambien para la IA: ejecutalo y repite lo que dice, sin deducir el punto leyendo los JSON.

USO
  .\donde-estoy.ps1                                        # todos los batchs que hay junto a la carpeta de los scripts, por orden alfabetico
  .\donde-estoy.ps1 -Migrado C:\ruta\batch-recibos         # solo ese batch
  .\donde-estoy.ps1 -Migrado C:\ruta\batch-nuevo -Legacy C:\ruta\original-nuevo   # un batch sin empezar: el comando ya lleva su original
  .\donde-estoy.ps1 -Carpeta D:\trabajo\migrados          # los batchs de esa carpeta en vez de los de junto a los scripts
  .\donde-estoy.ps1 -Panel                                 # ademas escribe panel-datos.js (recarga panel.html); vale con -Carpeta o -Migrado

  Sin -Migrado busca *\migracion-*\datos\estado.json hasta 4 niveles de carpetas por debajo de la carpeta padre de la de los scripts, donde
  se suelen tener los batchs, o de -Carpeta. No entra en un batch ni en un repo git que no lo sea, ni en las carpetas que acaban en -rescate,
  -prueba-local o -antes, ni en target, node_modules, las que empiezan por . ni en la carpeta de los scripts.
  Un batch sin estado.json no sale (con -Migrado, si sale como sin empezar).
  Salida: 0 siempre que haya podido leer; 1 si la ruta de -Migrado o la de -Carpeta no existe.
  Antes de darlo por bueno, pasa tests\probar-donde.ps1.
#>
[CmdletBinding()]
param(
  [string]$Migrado = '',   # un solo batch: su carpeta (repo git migrado)
  [string]$Legacy = '',    # solo para el comando de un batch sin empezar: la carpeta del original (sin ella, un ejemplo)
  [string]$Carpeta = '',   # sin -Migrado: la carpeta donde estan los batchs (por defecto, la padre de la de los scripts)
  [switch]$Panel           # ademas, escribe panel-datos.js junto a los scripts, para panel.html
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'comun.ps1')
. (Join-Path $PSScriptRoot 'tareas.ps1')
. (Join-Path $PSScriptRoot 'informe.ps1')

# Las tres letras con tilde que dice el script (el codigo es ASCII).
$a_ = [string][char]0xE1
$e_ = [string][char]0xE9
$i_ = [string][char]0xED

# ============================== TEXTO PLANO ==============================
# Un trozo de HTML de la portada en texto plano: sin etiquetas y con las entidades decodificadas. Primero las etiquetas y despues las entidades:
# un dato con < o > llega escapado (&lt;) y no es una etiqueta.
function ConvertTo-TextoPlano([string]$Html) {
  $t = [System.Net.WebUtility]::HtmlDecode([regex]::Replace($Html, '<[^>]+>', ''))
  return ([regex]::Replace($t, '\s+', ' ')).Trim()
}

# El recuadro "Siguiente paso" de la portada, en texto plano: Texto (el parrafo) y Comando (una cadena por linea; vacio si no hay).
# No lleva el titulo ni la linea que manda a FLUJO.md: eso lo dice este script al final.
function Get-SiguienteTexto($D, $T) {
  $html = Get-SiguienteHtml $D $T
  $cmd = @()
  $m = [regex]::Match($html, '(?s)<pre class="cmd">(.*?)</pre>')
  if ($m.Success) {
    $cmd = @([System.Net.WebUtility]::HtmlDecode($m.Groups[1].Value) -split "\r?\n" | Where-Object { $_ -ne '' })
    $html = $html.Remove($m.Index, $m.Length)
  }
  $html = [regex]::Replace($html, '(?s)<h2[^>]*>.*?</h2>|<p class="muted">.*?</p>', '')
  return [pscustomobject]@{ Texto = (ConvertTo-TextoPlano $html); Comando = $cmd }
}

# ================================ LOS DATOS ================================
# El estado.json mas reciente de las carpetas migracion-* de un batch ($null si no hay ninguno).
function Find-Estado([string]$CarpetaBatch) {
  $hallados = @()
  foreach ($d in @(Get-ChildItem -LiteralPath $CarpetaBatch -Directory -Filter 'migracion-*' -ErrorAction SilentlyContinue)) {
    $f = Join-Ruta $d.FullName 'datos/estado.json'
    if (Test-Path -LiteralPath $f -PathType Leaf) { $hallados += (Get-Item -LiteralPath $f) }
  }
  if ($hallados.Count -eq 0) { return $null }
  return @($hallados | Sort-Object @{ Expression = { $_.LastWriteTime }; Descending = $true }, FullName)[0]
}

# Los batch (carpetas con un migracion-*\datos\estado.json) que hay hasta 4 niveles de carpetas por debajo de $Padre, ordenados por Nombre (la hoja) y,
# a igual Nombre, por Carpeta. En un batch no entra; tampoco en un repo git que no lo sea (los batch son repos, los grupos son carpetas normales), ni en
# las que acaban en -rescate, -prueba-local o -antes, ni en target, node_modules, las que empiezan por . ni en la carpeta de los scripts.
function Find-Batches([string]$Padre) {
  $hallados = @()
  $scripts = $PSScriptRoot.TrimEnd('\', '/')
  $nivel = @($Padre)
  for ($n = 1; $n -le 4 -and $nivel.Count -gt 0; $n++) {
    $siguiente = @()
    foreach ($c in $nivel) {
      foreach ($d in @(Get-ChildItem -LiteralPath $c -Directory -ErrorAction SilentlyContinue)) {
        if ($d.Name -match '-(rescate|prueba-local|antes)$' -or $d.Name -in @('target', 'node_modules') -or $d.Name.StartsWith('.') -or $d.FullName.TrimEnd('\', '/') -eq $scripts) { continue }
        $item = Find-Estado $d.FullName
        if ($item) { $hallados += , @{ Nombre = $d.Name; Carpeta = $d.FullName; Fichero = $item }; continue }
        if (-not (Test-Path -LiteralPath (Join-Path $d.FullName '.git'))) { $siguiente += $d.FullName }
      }
    }
    $nivel = $siguiente
  }
  return @($hallados | Sort-Object @{ Expression = { $_.Nombre } }, @{ Expression = { $_.Carpeta } })
}

# Lo justo del informe para el siguiente paso, sin leer fichas, tareas ni comparaciones (Read-DatosInforme lo lee todo).
function Read-DatosPaso([string]$Salida) {
  $datos = Join-Ruta $Salida 'datos'
  return [pscustomobject]@{
    Salida = $Salida; Estado = (Read-JsonSuave (Join-Path $datos 'estado.json')); Diag = (Read-Diagnostico $datos)
    Correccion = (Read-JsonSuave (Join-Path $datos 'correcciones.json')); PruebaLocal = (Read-JsonSuave (Join-Path $datos 'prueba-local.json'))
    CobAntes = (Read-JsonSuave (Join-Path $datos 'cobertura-antes.json')); CobDespues = (Read-JsonSuave (Join-Path $datos 'cobertura-despues.json'))
  }
}

# ================================ EL BLOQUE ================================
function Get-Campo([string]$Etiqueta, [string]$Texto) { return (($Etiqueta + ':').PadRight(11) + $Texto) }

function Get-LineasComando($Comando) { return @($Comando | ForEach-Object { ('    ' + $_).TrimEnd() }) }

# Un batch sin datos\estado.json: el comando de la primera pasada, solo con informe.
function Get-LineasSinEmpezar([string]$Nombre, [string]$Ruta) {
  $original = $Legacy
  if (-not $original) { $original = 'C:\ruta\original' }
  $l = @("=== $Nombre ===", (Get-Campo 'Punto' 'Sin empezar'))
  $l += (Get-Campo 'Siguiente' 'No hay nada hecho. Lanza la primera pasada, que solo monta el informe y no corrige nada:')
  $l += (Get-LineasComando @('.\migracion.ps1 -Legacy "' + $original + '" -Migrado "' + $Ruta + '" -SoloInforme'))
  return $l
}

# En que punto va un batch, en una linea: la fase (o "terminado") y la fecha del fin de la pasada o, si sigue corriendo, la de estado.json ($Item).
# $Paso es lo que da Get-SiguientePaso.
function Get-TextoPunto($D, $Item, $Paso) {
  $punto = 'terminado'
  if ($Paso.Caso -ceq 'corriendo') { $punto = 'fase ' + $Paso.Fase + ', corriendo' }
  elseif ($Paso.Caso -ceq 'parada') { $punto = 'fase ' + $Paso.Fase + ', parada'; if ($Paso.Motivo) { $punto += ': ' + $Paso.Motivo } }
  elseif ($Paso.Caso -ceq 'cortada') { $punto = 'fase ' + $Paso.Fase + ', cortada' }
  $cuando = ConvertTo-FechaInforme $D.Estado.fin
  if ($null -eq $cuando) { $cuando = $Item.LastWriteTime }
  return ($punto + ' (' + $cuando.ToString('dd-MM-yyyy HH:mm', [System.Globalization.CultureInfo]::InvariantCulture) + ')')
}

# El bloque de un batch con estado.json ($Item es el fichero): su punto, su siguiente paso y, si la cobertura es baja, el paso de despues.
function Get-LineasBatch($Item, $T) {
  $datos = Split-Path $Item.FullName -Parent
  $salida = Split-Path $datos -Parent
  $D = Read-DatosPaso $salida
  $nombre = Get-BatchInforme $D
  if ($null -eq $D.Estado -or $D.Estado -isnot [System.Management.Automation.PSCustomObject]) {
    return @("=== $nombre ===", (Get-Campo 'Punto' ('No puedo leer ' + $Item.FullName + ': no es un JSON valido.')))
  }
  $paso = Get-SiguientePaso $D.Estado $D
  $l = @("=== $nombre ===", (Get-Campo 'Punto' (Get-TextoPunto $D $Item $paso)))
  $sig = Get-SiguienteTexto $D $T
  $l += (Get-Campo 'Siguiente' $sig.Texto)
  $l += (Get-LineasComando $sig.Comando)
  if ($paso.Caso -ceq 'parada' -and $D.Estado.parada.ayuda) {
    $l += 'Para pegar en Copilot:'
    $l += (Get-LineasComando @(([string]$D.Estado.parada.ayuda) -split "\r?\n"))
  }
  $c = $D.CobDespues
  $fichero = 'cobertura-despues.json'
  if ($null -eq $c) { $c = $D.CobAntes; $fichero = 'cobertura-antes.json' }
  if ($c -and $c.medida -eq $true -and $null -ne $c.porcentaje -and [double]$c.porcentaje -lt [double]$Cfg.CoberturaMinima) {
    $migrado = [string]$D.Estado.migrado
    if (-not $migrado) { $migrado = Split-Path $salida -Parent }
    $pct = Format-Trozo $T 'cob-pct' @{ PCT = "$($c.porcentaje)".Replace('.', ',') }
    # la medida puede ser vieja (el usuario pudo lanzar rescate.ps1 -Cobertura despues): lleva la fecha de su fichero, que no trae otra
    $medida = (Get-Item -LiteralPath (Join-Ruta $datos $fichero)).LastWriteTime.ToString('dd-MM-yyyy HH:mm', [System.Globalization.CultureInfo]::InvariantCulture)
    $l += (Get-Campo "Despu${e_}s" "La cobertura medida el $medida es $pct (m${i_}nimo $($Cfg.CoberturaMinima) %).")
    $l += (Get-LineasComando @('.\rescate.ps1 -Repo "' + $migrado + '" -Cobertura'))
    $l += "Si ya lo has lanzado despu${e_}s de esa fecha, mira el resultado en ${migrado}-rescate\.rescate\cobertura-faltan.md."
  }
  return $l
}

# ================================ EL PANEL ================================
# Lo que lee panel.html (panel-datos.js): por cada batch con estado.json, lo que la herramienta ya sabe de el. Solo lee; lo unico que escribe
# es panel-datos.js. Todo git de aqui pasa por Get-SalidaGit, y es de lectura.

# La salida de un git de lectura en $Dir (sin refrescar el indice: --no-optional-locks) o $null si falla (no es un repo, no hay upstream...).
# La coma deja una salida vacia como lista vacia, que no es lo mismo que $null.
function Get-SalidaGit([string]$Dir, [string[]]$A) {
  try { $g = Invoke-Git $Dir (@('--no-optional-locks') + $A) } catch { return $null }
  if ($g.Codigo -ne 0) { return $null }
  return , @($g.Salida)
}

# El numero que da un git de lectura (rev-list --count), o $null si falla.
function Get-CuentaGit([string]$Dir, [string[]]$A) {
  $g = Get-SalidaGit $Dir $A
  $n = 0
  if ($null -ne $g -and [int]::TryParse((@($g) -join '').Trim(), [ref]$n)) { return $n }
  return $null
}

# El repo de configmap de un batch: las veces que sale <PENDIENTE (sin .git ni PENDIENTE.md), las lineas de git status --porcelain, los commits por
# delante de su upstream ($null si no tiene) y el ultimo commit. $null si $Dir no es una carpeta con un repo git que git lea.
function Get-DatosConfigMap([string]$Dir) {
  if (-not $Dir -or -not (Test-Path -LiteralPath $Dir -PathType Container) -or -not (Test-Path -LiteralPath (Join-Path $Dir '.git'))) { return $null }
  $raiz = (Resolve-Path -LiteralPath $Dir).Path.TrimEnd('\', '/')
  $estado = Get-SalidaGit $raiz @('status', '--porcelain')
  if ($null -eq $estado) { return $null }
  $pendientes = 0
  foreach ($f in @(Get-ChildItem -LiteralPath $raiz -Recurse -File -Force | Where-Object { $_.Name -ne 'PENDIENTE.md' -and (Get-Rel $raiz $_.FullName) -notmatch '^\.git(/|$)' })) {
    $pendientes += [regex]::Matches([System.IO.File]::ReadAllText($f.FullName), '<PENDIENTE').Count
  }
  $ultimo = Get-SalidaGit $raiz @('log', '-1', '--format=%h %s')
  return [ordered]@{
    pendientes = $pendientes; sinCommit = @($estado | Where-Object { $_ }); sinPush = (Get-CuentaGit $raiz @('rev-list', '--count', '@{u}..HEAD'))
    ultimo = (@($ultimo) -join '').Trim()
  }
}

# Un batch de $bloques (con su fichero estado.json) como lo lee panel.html. $null si su estado.json no es un JSON valido.
function Get-DatosPanel($B, $T) {
  $datos = Split-Path $B.Fichero.FullName -Parent
  $salida = Split-Path $datos -Parent
  $D = Read-DatosPaso $salida
  $est = $D.Estado
  if ($null -eq $est -or $est -isnot [System.Management.Automation.PSCustomObject]) { return $null }
  $migrado = [string]$est.migrado
  if (-not $migrado) { $migrado = $B.Carpeta }
  $sig = Get-SiguienteTexto $D $T
  # la carpeta de rescate es la que da Get-DirRescate con $OrigenRoot y $Worktree de esta funcion (como en migracion.ps1)
  $OrigenRoot = $migrado
  $Worktree = ''
  $rescate = Get-DirRescate
  if (-not (Test-Path -LiteralPath $rescate -PathType Container)) { $rescate = '' }
  $rama = Get-SalidaGit $migrado @('rev-parse', '--abbrev-ref', 'HEAD')
  $rama = (@($rama) -join '').Trim()
  $sinJuntar = $null
  if ($rescate -and $rama) { $sinJuntar = Get-CuentaGit $rescate @('rev-list', '--count', ($rama + '..HEAD')) }
  $prueba = $null
  if ($D.PruebaLocal) {
    $prueba = [ordered]@{
      commit = (Get-HashCorto $D.PruebaLocal.commitMigrado); casos = @($D.PruebaLocal.casos | Where-Object { $null -ne $_ }).Count
      distintos = @(Get-CasosDistintos $D.PruebaLocal).Count; sinPreparar = @(Get-CasosSinPreparar $D.PruebaLocal).Count
    }
  }
  $cierre = $null
  if ($est.cierre) { $cierre = [ordered]@{ hecho = ($est.cierre.hecho -eq $true); sha = [string]$est.cierre.sha } }
  $inventario = ''
  $configmap = ''
  $cj = Read-JsonSuave (Join-Path $datos 'configmap.json')
  if ($cj -is [System.Management.Automation.PSCustomObject]) { $inventario = [string]$cj.inventario; $configmap = [string]$cj.destino }
  try { $cm = Get-DatosConfigMap $configmap } catch { $cm = $null }
  return [ordered]@{
    nombre = $B.Nombre; migrado = $migrado; original = [string]$est.legacy; jdk = [string]$est.javaLegacy; datos = $salida; rescate = $rescate
    inventario = $inventario; configmap = $configmap
    punto = (Get-TextoPunto $D $B.Fichero (Get-SiguientePaso $est $D)); siguiente = $sig.Texto; comando = @($sig.Comando)
    rama = $rama; sinJuntar = $sinJuntar; prueba = $prueba; cierre = $cierre; cm = $cm
  }
}

# Escribe <carpeta de los scripts>\panel-datos.js con los batch de $Lotes y devuelve su ruta. ASCII puro: PowerShell 7 no escapa los caracteres de mas
# de 0x7F y 5.1 si, asi que aqui se escriben todos como \uXXXX (valido en JSON y en JavaScript).
function Write-PanelDatos($Lotes) {
  $fichero = Join-Path $PSScriptRoot 'panel-datos.js'
  $fecha = (Get-Date).ToString('yyyy-MM-dd HH:mm', [System.Globalization.CultureInfo]::InvariantCulture)
  $json = ConvertTo-Json -InputObject ([ordered]@{ fecha = $fecha; batches = @($Lotes) }) -Depth 8
  $ascii = New-Object System.Text.StringBuilder
  foreach ($c in $json.ToCharArray()) {
    if ([int]$c -gt 127) { [void]$ascii.Append('\u' + ([int]$c).ToString('x4')) } else { [void]$ascii.Append($c) }
  }
  $nota = '// Lo escribe donde-estoy.ps1 -Panel en tu maquina. No va a git (.gitignore).'
  [System.IO.File]::WriteAllText($fichero, ($nota + "`n" + 'window.DATOS = ' + $ascii.ToString() + ";`n"), $Utf8)
  return $fichero
}
# ============================== FIN DEL PANEL ==============================

# ================================== PRINCIPAL ==================================
$marco = Split-Plantilla (Read-PlantillaInforme 'marco.html')
$portada = Split-Plantilla (Read-PlantillaInforme 'index.html')
$Trozos = Merge-Trozos $marco.Trozos $portada.Trozos

if ($Migrado -and -not (Test-Path -LiteralPath $Migrado -PathType Container)) { Fallo "No existe la carpeta de -Migrado: $Migrado"; exit 1 }
if ($Carpeta -and -not (Test-Path -LiteralPath $Carpeta -PathType Container)) { Fallo "No existe la carpeta de -Carpeta: $Carpeta"; exit 1 }

if (-not (Test-Path -LiteralPath (Join-Path $PSScriptRoot 'preflight-resultado.txt'))) {
  Write-Host 'No has pasado el preflight en este equipo. Lanza esto antes de migrar:'
  Write-Host '    .\preflight.ps1'
}

$bloques = @()
if ($Migrado) {
  $ruta = (Resolve-Path -LiteralPath $Migrado).Path.TrimEnd('\', '/')
  $item = Find-Estado $ruta
  if ($item) { $bloques += , @{ Nombre = (Split-Path $ruta -Leaf); Carpeta = $ruta; Fichero = $item } }
  else { $bloques += , @{ Nombre = (Split-Path $ruta -Leaf); Carpeta = $ruta; Ruta = $ruta } }
}
else {
  $padre = Split-Path $PSScriptRoot -Parent
  if ($Carpeta) { $padre = (Resolve-Path -LiteralPath $Carpeta).Path.TrimEnd('\', '/') }
  foreach ($b in @(Find-Batches $padre)) { $bloques += , $b }
  if ($bloques.Count -eq 0) {
    Write-Host ''
    Write-Host "No he encontrado ningun batch con migracion-*\datos\estado.json en $padre (miro hasta 4 niveles de carpetas)."
    Write-Host 'No miro dentro de un repo git que no sea un batch, ni en las carpetas -rescate, -prueba-local, -antes, target, node_modules y las que empiezan por punto.'
    Write-Host 'Si el batch esta en otra carpeta, di cual con -Migrado:'
    Write-Host '    .\donde-estoy.ps1 -Migrado C:\ruta\batch-recibos'
  }
}

foreach ($b in $bloques) {
  try {
    if ($b.Fichero) { $l = @(Get-LineasBatch $b.Fichero $Trozos) } else { $l = @(Get-LineasSinEmpezar $b.Nombre $b.Ruta) }
  }
  catch { $l = @("=== $($b.Nombre) ===", (Get-Campo 'Punto' ('No he podido leerlo: ' + $_.Exception.Message))) }
  Write-Host ''
  foreach ($x in $l) { Write-Host $x }
}
Write-Host ''
Write-Host "Los pasos completos est${a_}n en FLUJO.md."

if ($Panel) {
  $lotes = @()
  foreach ($b in $bloques) {
    if (-not $b.Fichero) { continue }
    try { $x = Get-DatosPanel $b $Trozos } catch { $x = $null }
    if ($null -ne $x) { $lotes += , $x }
  }
  Write-Host ('Panel: ' + (Write-PanelDatos $lotes) + '. Abre panel.html con doble clic (o recargalo).')
}
