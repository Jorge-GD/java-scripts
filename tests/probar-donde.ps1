<#
probar-donde.ps1 - Banco de pruebas de donde-estoy.ps1 (M19).
No necesita Maven, Java ni Copilot, y no los llama nunca: monta carpetas migracion-<batch> de juguete (con datos inventados) junto a
una copia de los scripts, y repos de juguete con git. Solo hace falta git.
Vale para Windows PowerShell 5.1 y para PowerShell 7. Solo ASCII a proposito.

  .\tests\probar-donde.ps1                          # todas las pruebas
  .\tests\probar-donde.ps1 -Solo cobertura          # las que llevan 'cobertura' en el nombre
  .\tests\probar-donde.ps1 -Dir D:\tmp\x -Conservar # deja las carpetas de juguete para mirarlas
  .\tests\probar-donde.ps1 -Script C:\otra\donde-estoy.ps1

Cada escenario es una carpeta con los scripts (una copia) en java-scripts\ y los batchs de juguete al lado, como los tiene el usuario.
Sale con 0 si todo pasa y con 1 si algo falla.
#>
param(
  [string]$Dir = '',
  [string]$Script = '',
  [string]$Solo = '',
  [switch]$Conservar
)
$ErrorActionPreference = 'Stop'
$aqui = Split-Path -Parent $MyInvocation.MyCommand.Path
if (-not $Script) { $Script = Join-Path (Split-Path -Parent $aqui) 'donde-estoy.ps1' }
$origen = Split-Path -Parent $Script
$EsteBanco = $MyInvocation.MyCommand.Path
. (Join-Path $aqui 'comun-banco.ps1')
$e_ = [string][char]0xE9   # la e con tilde: el script no lleva tildes en el codigo, pero si en lo que dice
$a_ = [string][char]0xE1
$i_ = [string][char]0xED

# ============================== UTILIDADES ==============================
# Un escenario: <Raiz>\java-scripts (una copia de los scripts) y, al lado, los batchs de juguete.
function Nuevo-Escenario([string]$Nombre) {
  $raiz = Join-Path $Dir $Nombre
  $sc = Join-Path $raiz 'java-scripts'
  [void](New-Item -ItemType Directory -Path $sc -Force)
  foreach ($f in @('comun.ps1', 'tareas.ps1', 'informe.ps1')) { Copy-Item -LiteralPath (Join-Path $origen $f) -Destination (Join-Path $sc $f) }
  Copy-Item -LiteralPath (Join-Path $origen 'informe') -Destination (Join-Path $sc 'informe') -Recurse
  if (Test-Path -LiteralPath $Script) { Copy-Item -LiteralPath $Script -Destination (Join-Path $sc 'donde-estoy.ps1') }
  return [pscustomobject]@{ Raiz = $raiz; Scripts = $sc }
}

function Escribe-Json([string]$Raiz, [string]$Rel, $Objeto) { Escribe $Raiz $Rel (ConvertTo-Json -InputObject $Objeto -Depth 8) }

# Un estado.json de una pasada acabada con la respuesta parar y la prueba en local hecha; $Cambios lo pisa campo a campo.
function Estado-Base([string]$Batch, [string]$Migrado, [hashtable]$Cambios = @{}) {
  $e = [ordered]@{
    version = 1; batch = $Batch; legacy = (Join-Path (Split-Path -Parent $Migrado) 'original-acme'); migrado = $Migrado
    plantilla = (Join-Path (Split-Path -Parent $Migrado) 'referencia-acme'); worktree = ($Migrado + '-rescate')
    rama = 'rescate/feat-recibos-20261118-0900'; ramaOrigen = 'feat/recibos'; javaLegacy = ''
    modelo = 'claude-sonnet-5.5'; aptitud = 'claude-sonnet-5.5'; respuesta = 'parar'; fase = 'hecha'
    creado = '2026-11-18T09:00:00'; actualizado = '2026-11-18T10:00:00'; fin = '2026-11-18T10:00:00'; parada = $null
    pruebaLocal = [ordered]@{ resultado = 'hecha'; codigo = 0; minutos = 3.2; detalle = ''; registro = 'registros/prueba-local.log' }
  }
  foreach ($k in $Cambios.Keys) { $e[$k] = $Cambios[$k] }
  return $e
}

# Un batch de juguete: un repo git en <Raiz>\<Nombre> con su carpeta migracion-<Nombre>\datos\ (git la ignora, como en local).
# $Estado es el estado.json (o $null: sin empezar); $Datos, los demas ficheros de datos\ (ruta relativa -> objeto, que se guarda como json,
# o texto, que se guarda tal cual). Devuelve la carpeta del batch y su carpeta de salida.
function Nuevo-Batch($E, [string]$Nombre, $Estado, $Datos = @{}, [string]$Salida = '') {
  $d = Join-Path $E.Raiz $Nombre
  Escribe $d 'pom.xml' "<project><groupId>com.acme</groupId><artifactId>$Nombre</artifactId></project>`n"
  Escribe $d 'src/main/java/com/acme/Recibo.java' "package com.acme;`npublic class Recibo { }`n"
  Inicia-Repo $d
  [System.IO.File]::AppendAllText((Join-Path $d '.git/info/exclude'), "`nmigracion-*/`n")
  if (-not $Salida) { $Salida = 'migracion-' + $Nombre }
  $s = Join-Path $d $Salida
  if ($Estado) { Escribe-Json $s 'datos/estado.json' $Estado }
  foreach ($k in $Datos.Keys) {
    if ($Datos[$k] -is [string]) { Escribe $s ('datos/' + $k) $Datos[$k] } else { Escribe-Json $s ('datos/' + $k) $Datos[$k] }
  }
  return [pscustomobject]@{ Dir = $d; Salida = $s; Nombre = $Nombre }
}

function Donde($E, [string[]]$A = @()) { return (Lanzar (Join-Path $E.Scripts 'donde-estoy.ps1') $A) }

# La salida partida en bloques: el nombre del batch (de su cabecera '=== <batch> ===') -> sus lineas.
function Bloques([string]$Salida) {
  $r = [ordered]@{}
  $actual = $null
  foreach ($l in ($Salida -split "\r?\n")) {
    if ($l -match '^=== (.+) ===$') { $actual = $Matches[1]; $r[$actual] = New-Object System.Collections.Generic.List[string]; continue }
    if ($null -ne $actual) { $r[$actual].Add($l) }
  }
  return $r
}

# Un campo de un bloque ('Punto', 'Siguiente' o 'Despues'): su texto (una linea) y las lineas sangradas de su comando. $null si no esta.
function Campo-De($Lineas, [string]$Etiqueta) {
  $texto = $null
  $cmd = @()
  $dentro = $false
  foreach ($l in $Lineas) {
    if ($l -match ('^' + $Etiqueta + ':\s+(.*)$')) { $texto = $Matches[1]; $dentro = $true; continue }
    if ($dentro -and $l.StartsWith('    ')) { $cmd += $l.Substring(4); continue }
    $dentro = $false
  }
  if ($null -eq $texto) { return $null }
  return [pscustomobject]@{ Texto = $texto; Comando = @($cmd) }
}

$Despues_ = 'Despu' + $e_ + 's'

# La portada de verdad: el recuadro del siguiente paso que monta Get-SiguienteHtml con Read-DatosInforme entero (como Write-Informes), de cada carpeta
# de salida, en <Destino>\<carpeta>.html. La prueba lo compara con lo que dice donde-estoy.ps1.
function Portadas($E, [string[]]$Salidas) {
  $dest = Join-Path $Dir ('portadas-' + (Split-Path -Leaf $E.Raiz))
  [void](New-Item -ItemType Directory -Path $dest -Force)
  $cod = @(
    '$ErrorActionPreference = ''Stop'''
    '. (Join-Path $PSScriptRoot ''comun.ps1'')'
    '. (Join-Path $PSScriptRoot ''tareas.ps1'')'
    '. (Join-Path $PSScriptRoot ''informe.ps1'')'
    '$marco = Split-Plantilla (Read-PlantillaInforme ''marco.html'')'
    '$pl = Split-Plantilla (Read-PlantillaInforme ''index.html'')'
    '$T = Merge-Trozos $marco.Trozos $pl.Trozos'
    'foreach ($s in @($args | Select-Object -Skip 1)) {'
    '  $D = Read-DatosInforme $s'
    '  [System.IO.File]::WriteAllText((Join-Path $args[0] ((Split-Path $s -Leaf) + ''.html'')), (Get-SiguienteHtml $D $T))'
    '}'
  ) -join "`n"
  Escribe $E.Scripts 'portada-prueba.ps1' $cod
  $r = Lanzar (Join-Path $E.Scripts 'portada-prueba.ps1') (@($dest) + $Salidas)
  if ($r.Codigo -ne 0) { Comprueba 'la portada de juguete se monta' $false (Cola $r.Salida) }
  return $dest
}

# Lo que dice la portada, ya en texto plano segun la prueba: el texto del parrafo y las lineas del comando. Es la prueba, no el script: lo mismo por otro camino.
function Esperado-De([string]$Html) {
  $m = [regex]::Match($Html, '(?s)<p class="lede">(.*?)</p>')
  $texto = ''
  if ($m.Success) { $texto = [System.Net.WebUtility]::HtmlDecode(([regex]::Replace($m.Groups[1].Value, '<[^>]+>', '')).Trim()) }
  $c = [regex]::Match($Html, '(?s)<pre class="cmd">(.*?)</pre>')
  $cmd = @()
  if ($c.Success) { $cmd = @([System.Net.WebUtility]::HtmlDecode($c.Groups[1].Value) -split "\r?\n") }
  return [pscustomobject]@{ Texto = $texto; Comando = @($cmd) }
}

# El codigo de un script sin su cabecera de ayuda ni sus comentarios de linea entera.
# Con -SinPanel quita tambien lo que hay entre las marcas EL PANEL y FIN DEL PANEL: ese codigo si lee con git y escribe panel-datos.js (lo vigilan las pruebas panel).
function Codigo-De([string]$Ruta, [switch]$SinPanel) {
  $t = [System.IO.File]::ReadAllText($Ruta)
  if ($SinPanel) { $t = [regex]::Replace($t, '(?s)\n# =+ EL PANEL =+.*?\n# =+ FIN DEL PANEL =+', '') }
  return ($t -replace '(?s)^<#.*?#>', '' -replace '(?m)^\s*#.*$', '')
}

# Una foto de una carpeta: cada fichero con su tamano y su fecha, ordenados. Las fechas se ponen antiguas antes, para que cualquier escritura se note.
function Envejece([string]$Carpeta) {
  foreach ($f in @(Get-ChildItem -LiteralPath $Carpeta -Recurse -File)) { [System.IO.File]::SetLastWriteTimeUtc($f.FullName, [datetime]::new(2026, 1, 1, 0, 0, 0, [System.DateTimeKind]::Utc)) }
}
# Con -SinGit no cuenta lo de dentro de .git: un git de lectura (status) puede refrescar su indice sin cambiar nada del repo; lo que vale ahi es git status y git log.
function Foto([string]$Carpeta, [switch]$SinGit) {
  $base = (Resolve-Path -LiteralPath $Carpeta).Path
  return ((@(Get-ChildItem -LiteralPath $Carpeta -Recurse -File | Where-Object { -not $SinGit -or $_.FullName.Substring($base.Length) -notmatch '^[\\/]\.git([\\/]|$)' } | ForEach-Object { $_.FullName.Substring($base.Length) + '|' + $_.Length + '|' + $_.LastWriteTimeUtc.Ticks } | Sort-Object)) -join "`n")
}

function Diag-Error([string]$Batch, [int]$Errores) {
  $h = @()
  for ($i = 1; $i -le $Errores; $i++) { $h += [ordered]@{ Cat = 'estructura'; Sev = 'error'; Fichero = 'src/main/java/com/acme/Recibo.java'; Linea = $i; Detalle = "Falta la capa de servicio $i" } }
  $md = "# Diagnostico de rescate: $Batch`n`n- Fecha: 2026-11-18 09:00`n- Paquete base: com.acme`n- Estado: compila`n`n| Paso | Errores | Avisos |`n|---|---|---|`n| estructura | $Errores | 0 |`n"
  return @{ 'hallazgos-antes.json' = @($h); 'diagnostico-antes.md' = $md }
}

function Correccion-Datos([bool]$Completa = $true) {
  return [ordered]@{
    completa = $Completa; codigo = 0; rama = 'rescate/feat-recibos-20261118-0900'; base = 'feat/recibos'
    commits = @([ordered]@{ hash = 'abc1234'; paso = 'estructura'; asunto = 'rescate(estructura): lote 1' }); atascados = @(); resueltos = @(); variablesNuevas = @()
  }
}

function Local-Datos([int]$Distintos) {
  $casos = @([ordered]@{ job = 'cargaJob'; caso = 'caso-01'; titulo = 'Recibo correcto'; resultado = 'igual' })
  for ($i = 1; $i -le $Distintos; $i++) { $casos += [ordered]@{ job = 'cargaJob'; caso = "caso-d$i"; titulo = "Distinto $i"; resultado = 'distinto' } }
  return [ordered]@{ jobs = @([ordered]@{ job = 'cargaJob'; casos = $casos.Count; iguales = 1; distintos = $Distintos; sinProbar = 0 }); casos = $casos }
}

# La prueba en local con un caso igual y $SinPreparar que no se pudieron preparar.
function Local-Incompleta([int]$SinPreparar) {
  $casos = @([ordered]@{ job = 'cargaJob'; caso = 'caso-01'; titulo = 'Recibo correcto'; resultado = 'igual' })
  for ($i = 1; $i -le $SinPreparar; $i++) { $casos += [ordered]@{ job = 'cargaJob'; caso = "caso-s$i"; titulo = "Sin preparar $i"; resultado = 'no se pudo preparar'; motivo = 'La IA no ha podido preparar sus entradas.' } }
  return [ordered]@{ jobs = @([ordered]@{ job = 'cargaJob'; casos = $casos.Count; iguales = 1; distintos = 0; sinProbar = $SinPreparar }); casos = $casos }
}

function Cobertura-Datos([double]$Pct, [bool]$Medida = $true) {
  if ($Medida) { return [ordered]@{ medida = $true; porcentaje = $Pct; cubiertas = [int]($Pct * 10); total = 1000; minima = 80; motivo = '' } }
  return [ordered]@{ medida = $false; porcentaje = $null; cubiertas = $null; total = $null; minima = 80; motivo = 'el migrado no compila' }
}

# ============================== PRUEBAS ==============================
$Pruebas = [ordered]@{}

$Pruebas['a) sin estado.json: Sin empezar y el comando de migracion.ps1 con -SoloInforme y las rutas entre comillas'] = {
  $E = Nuevo-Escenario 'a'
  $b = Nuevo-Batch $E 'batch-recibos' $null
  $r = Donde $E @('-Migrado', $b.Dir)
  Igual 'sale con 0' 0 $r.Codigo
  $bl = Bloques $r.Salida
  Comprueba 'hay un bloque, el del batch' (@($bl.Keys).Count -eq 1 -and @($bl.Keys)[0] -ceq 'batch-recibos') (Cola $r.Salida)
  $p = Campo-De $bl['batch-recibos'] 'Punto'
  Comprueba 'el punto dice Sin empezar' ($p -and $p.Texto -match 'Sin empezar') (Cola $r.Salida)
  $s = Campo-De $bl['batch-recibos'] 'Siguiente'
  Comprueba 'hay un siguiente con su comando' ($s -and $s.Comando.Count -eq 1) (Cola $r.Salida)
  if ($s -and $s.Comando.Count -eq 1) {
    Igual 'sin -Legacy, la ruta de ejemplo del original' ('.\migracion.ps1 -Legacy "C:\ruta\original" -Migrado "' + $b.Dir + '" -SoloInforme') $s.Comando[0]
  }
  $r2 = Donde $E @('-Migrado', $b.Dir, '-Legacy', (Join-Path $E.Raiz 'original acme'))
  $s2 = Campo-De (Bloques $r2.Salida)['batch-recibos'] 'Siguiente'
  Comprueba 'con -Legacy, su ruta (con espacios) entre comillas' ($s2 -and $s2.Comando.Count -eq 1 -and $s2.Comando[0] -ceq ('.\migracion.ps1 -Legacy "' + (Join-Path $E.Raiz 'original acme') + '" -Migrado "' + $b.Dir + '" -SoloInforme')) (Cola $r2.Salida)
  Comprueba 'sin estado no hay linea Despues' ($null -eq (Campo-De $bl['batch-recibos'] $Despues_))
  # una carpeta migracion-* sin datos\estado.json tambien es sin empezar
  $c = Nuevo-Batch $E 'batch-vacio' $null @{} 'migracion-batch-vacio'
  [void](New-Item -ItemType Directory -Path (Join-Path $c.Salida 'registros') -Force)
  $r3 = Donde $E @('-Migrado', $c.Dir)
  $p3 = Campo-De (Bloques $r3.Salida)['batch-vacio'] 'Punto'
  Comprueba 'una carpeta migracion-* sin estado.json: Sin empezar' ($p3 -and $p3.Texto -match 'Sin empezar') (Cola $r3.Salida)
  $r4 = Donde $E @('-Migrado', (Join-Path $E.Raiz 'no-existe'))
  Comprueba 'una ruta que no existe no es Sin empezar: falla y lo dice' ($r4.Codigo -ne 0 -and $r4.Salida -match 'no-existe' -and $r4.Salida -notmatch 'Sin empezar') (Cola $r4.Salida)
}

# Los casos de la portada: nombre del batch -> estado y datos. Cada uno es un batch del escenario de la prueba b.
function Casos-Siguiente([string]$Raiz) {
  $c = [ordered]@{}
  $c['b-corriendo'] = @{ Estado = @{ fin = ''; fase = 'mapa' }; Datos = @{ } }
  $c['b-parada'] = @{ Estado = @{ fase = 'correccion'; parada = [ordered]@{ motivo = 'copilot-no-responde'; detalle = '6 llamadas seguidas han fallado'; registro = 'registros/correccion.log'; ayuda = 'Pega esto en Copilot' } }; Datos = @{ } }
  $c['b-cortada'] = @{ Estado = @{ fase = 'comparar' }; Datos = @{ } }
  $c['b-distinto-corregido'] = @{ Estado = @{ respuesta = 'corregir' }; Datos = @{ 'prueba-local.json' = (Local-Datos 2); 'correcciones.json' = (Correccion-Datos $true) } }
  $c['b-local-fallo'] = @{ Estado = @{ pruebaLocal = [ordered]@{ resultado = 'fallo'; codigo = 1; minutos = 1.5; detalle = 'Maven no arranca'; registro = 'registros/prueba-local.log' } }; Datos = @{ } }
  $c['b-parar-con-problemas'] = @{ Estado = @{ respuesta = 'parar' }; Datos = (Diag-Error 'b-parar-con-problemas' 2) }
  $c['b-local-incompleta'] = @{ Estado = @{ respuesta = 'parar' }; Datos = @{ 'prueba-local.json' = (Local-Incompleta 3) } }
  $c['b-corregido'] = @{ Estado = @{ respuesta = 'corregir' }; Datos = @{ 'correcciones.json' = (Correccion-Datos $true) } }
  $c['b-pre'] = @{ Estado = @{ respuesta = 'parar' }; Datos = @{ } }
  return $c
}

$Pruebas['b) cada caso: el texto y el comando son los de la portada (Get-SiguienteHtml), sin HTML'] = {
  $E = Nuevo-Escenario 'b'
  $casos = Casos-Siguiente $E.Raiz
  $batches = @{}
  foreach ($n in $casos.Keys) {
    $d = Join-Path $E.Raiz $n
    $batches[$n] = Nuevo-Batch $E $n (Estado-Base $n $d $casos[$n].Estado) $casos[$n].Datos
  }
  $dest = Portadas $E @($casos.Keys | ForEach-Object { $batches[$_].Salida })
  $r = Donde $E
  Igual 'sale con 0' 0 $r.Codigo
  $bl = Bloques $r.Salida
  Igual 'un bloque por batch' $casos.Count @($bl.Keys).Count
  foreach ($n in $casos.Keys) {
    $esp = Esperado-De ([System.IO.File]::ReadAllText((Join-Path $dest ('migracion-' + $n + '.html'))))
    $s = $null
    if ($bl.Contains($n)) { $s = Campo-De $bl[$n] 'Siguiente' }
    Comprueba "$n : tiene su Siguiente" ($null -ne $s) (Cola $r.Salida)
    if ($null -eq $s) { continue }
    Igual "$n : el texto es el de la portada sin HTML" $esp.Texto $s.Texto
    Igual "$n : el comando es el de la portada, linea a linea" ($esp.Comando -join ' / ') ($s.Comando -join ' / ')
    Comprueba "$n : no queda ninguna etiqueta HTML" ($s.Texto -notmatch '<[a-z/]') $s.Texto
  }
  # los literales de la portada, para que la prueba no dependa solo de repetir la misma conversion
  $c = Campo-De $bl['b-corriendo'] 'Siguiente'
  Comprueba 'corriendo: dice la fase y el comando de la pasada' ($c.Texto -cmatch '^Sigue trabajando: va por la fase mapa\.' -and $c.Comando.Count -eq 1 -and $c.Comando[0] -ceq ('.\migracion.ps1 -Legacy "' + (Join-Path $E.Raiz 'original-acme') + '" -Migrado "' + (Join-Path $E.Raiz 'b-corriendo') + '" -Plantilla "' + (Join-Path $E.Raiz 'referencia-acme') + '" -Modelo claude-sonnet-5.5 -SoloInforme')) ($c.Texto + ' // ' + ($c.Comando -join ' / '))
  $c = Campo-De $bl['b-parada'] 'Siguiente'
  Comprueba 'parada: Copilot no responde' ($c.Texto -cmatch '^Se ha parado porque Copilot no responde') $c.Texto
  # el punto: la fase y como va (corriendo, parada, cortada) o terminado, con la fecha del fin (o la del fichero si sigue corriendo)
  Comprueba 'punto de corriendo: fase mapa, corriendo' ((Campo-De $bl['b-corriendo'] 'Punto').Texto -cmatch '^fase mapa, corriendo \(\d\d-\d\d-\d{4} \d\d:\d\d\)$') (Campo-De $bl['b-corriendo'] 'Punto').Texto
  Igual 'punto de parada: fase, motivo y fecha del fin' 'fase correccion, parada: copilot-no-responde (18-11-2026 10:00)' (Campo-De $bl['b-parada'] 'Punto').Texto
  Igual 'punto de cortada: fase y fecha del fin' 'fase comparar, cortada (18-11-2026 10:00)' (Campo-De $bl['b-cortada'] 'Punto').Texto
  Igual 'punto de un batch hecho: terminado y fecha del fin' 'terminado (18-11-2026 10:00)' (Campo-De $bl['b-pre'] 'Punto').Texto
  $c = Campo-De $bl['b-corregido'] 'Siguiente'
  Igual 'corregido: tres comandos (log, diff y el cierre), cada uno en su linea' 3 $c.Comando.Count
  Comprueba 'corregido: el ultimo es el cierre de la rama de rescate, con -Cierre' ($c.Comando.Count -eq 3 -and $c.Comando[2] -cmatch ('^\.\\migracion\.ps1 -Legacy ".*" -Migrado "' + [regex]::Escape((Join-Path $E.Raiz 'b-corregido')) + '" -Plantilla ".*" -Cierre$')) ($c.Comando -join ' / ')
  $c = Campo-De $bl['b-pre'] 'Siguiente'
  Comprueba 'pre: texto y ningun comando' ($c.Texto -cmatch 'Pru.balo en pre' -and $c.Comando.Count -eq 0) ($c.Texto + ' // ' + ($c.Comando -join ' / '))
  $c = Campo-De $bl['b-parar-con-problemas'] 'Siguiente'
  Comprueba 'parar-con-problemas: cuenta los 2 problemas y manda a corregir con -Si' ($c.Texto -cmatch 'corregir los 2 problemas' -and $c.Comando.Count -eq 1 -and $c.Comando[0].EndsWith(' -Si')) ($c.Texto + ' // ' + ($c.Comando -join ' / '))
  $c = Campo-De $bl['b-local-fallo'] 'Siguiente'
  Comprueba 'local-fallo: dice el detalle' ($c.Texto -match 'Maven no arranca') $c.Texto
  $c = Campo-De $bl['b-local-incompleta'] 'Siguiente'
  Comprueba 'local-incompleta: cuenta 3 de 4, no dice que da lo mismo y manda a relanzar el comando de la pasada' ($c.Texto -cmatch '^3 de 4 casos no se han podido probar\.' -and $c.Texto -cnotmatch 'da lo mismo' -and $c.Comando.Count -eq 1 -and $c.Comando[0].StartsWith('.\migracion.ps1 -Legacy ') -and $c.Comando[0].EndsWith(' -SoloInforme')) ($c.Texto + ' // ' + ($c.Comando -join ' / '))
}

$Pruebas['c) cobertura: por debajo del minimo sale Despues con -Cobertura; por encima o sin medida, no'] = {
  $E = Nuevo-Escenario 'c'
  $b70 = Nuevo-Batch $E 'cob-70' (Estado-Base 'cob-70' (Join-Path $E.Raiz 'cob-70')) @{ 'cobertura-antes.json' = (Cobertura-Datos 70) }
  [void](Nuevo-Batch $E 'cob-85' (Estado-Base 'cob-85' (Join-Path $E.Raiz 'cob-85')) @{ 'cobertura-antes.json' = (Cobertura-Datos 85) })
  [void](Nuevo-Batch $E 'cob-sin-medir' (Estado-Base 'cob-sin-medir' (Join-Path $E.Raiz 'cob-sin-medir')) @{ 'cobertura-antes.json' = (Cobertura-Datos 0 $false) })
  [void](Nuevo-Batch $E 'cob-ninguna' (Estado-Base 'cob-ninguna' (Join-Path $E.Raiz 'cob-ninguna')) @{ })
  [void](Nuevo-Batch $E 'cob-despues-sube' (Estado-Base 'cob-despues-sube' (Join-Path $E.Raiz 'cob-despues-sube')) @{ 'cobertura-antes.json' = (Cobertura-Datos 70); 'cobertura-despues.json' = (Cobertura-Datos 85) })
  [void](Nuevo-Batch $E 'cob-despues-baja' (Estado-Base 'cob-despues-baja' (Join-Path $E.Raiz 'cob-despues-baja')) @{ 'cobertura-antes.json' = (Cobertura-Datos 90); 'cobertura-despues.json' = (Cobertura-Datos 60) })
  [void](Nuevo-Batch $E 'cob-80' (Estado-Base 'cob-80' (Join-Path $E.Raiz 'cob-80')) @{ 'cobertura-antes.json' = (Cobertura-Datos 80) })
  [void](Nuevo-Batch $E 'cob-decimal' (Estado-Base 'cob-decimal' (Join-Path $E.Raiz 'cob-decimal')) @{ 'cobertura-antes.json' = (Cobertura-Datos 79.5) })
  $r = Donde $E
  Igual 'sale con 0' 0 $r.Codigo
  $bl = Bloques $r.Salida
  $d = Campo-De $bl['cob-70'] $Despues_
  Comprueba 'al 70 %: La cobertura medida el <fecha> es 70 % (minimo 80 %).' ($d -and $d.Texto -cmatch ('^La cobertura medida el \d\d-\d\d-\d{4} \d\d:\d\d es 70 % \(m' + $i_ + 'nimo 80 %\)\.$')) (Cola $r.Salida)
  Comprueba 'al 70 %: el comando es rescate.ps1 -Repo con la ruta entre comillas y -Cobertura' ($d -and $d.Comando.Count -eq 1 -and $d.Comando[0] -ceq ('.\rescate.ps1 -Repo "' + (Join-Path $E.Raiz 'cob-70') + '" -Cobertura')) (Cola $r.Salida)
  Comprueba 'al 85 %: no sale Despues' ($null -eq (Campo-De $bl['cob-85'] $Despues_))
  Comprueba 'justo en el minimo (80 %): no sale Despues, solo cuenta lo que esta por debajo' ($null -eq (Campo-De $bl['cob-80'] $Despues_))
  Comprueba 'sin medir (con su motivo): no sale Despues' ($null -eq (Campo-De $bl['cob-sin-medir'] $Despues_))
  Comprueba 'sin fichero de cobertura: no sale Despues' ($null -eq (Campo-De $bl['cob-ninguna'] $Despues_))
  Comprueba 'antes 70 y despues 85: manda la de despues, no sale' ($null -eq (Campo-De $bl['cob-despues-sube'] $Despues_))
  $d = Campo-De $bl['cob-despues-baja'] $Despues_
  Comprueba 'antes 90 y despues 60: manda la de despues, sale con 60 %' ($d -and $d.Texto -match 'es 60 %') (Cola $r.Salida)
  $d = Campo-De $bl['cob-decimal'] $Despues_
  Comprueba 'al 79,5 %: sale, con coma decimal como la portada' ($d -and $d.Texto -match 'es 79,5 %') (Cola $r.Salida)
  # el minimo es el de $Cfg.CoberturaMinima, no el que traiga el json
  $E2 = Nuevo-Escenario 'c2'
  $x = Cobertura-Datos 70
  $x.minima = 50
  [void](Nuevo-Batch $E2 'cob-min-50' (Estado-Base 'cob-min-50' (Join-Path $E2.Raiz 'cob-min-50')) @{ 'cobertura-antes.json' = $x })
  $r2 = Donde $E2
  $d = Campo-De (Bloques $r2.Salida)['cob-min-50'] $Despues_
  Comprueba 'el minimo que dice es el de Cfg (80), no el del json (50)' ($d -and $d.Texto -match ('m' + $i_ + 'nimo 80 %')) (Cola $r2.Salida)
}

$Pruebas['d) un estado.json antiguo, sin ramaOrigen ni javaLegacy: no falla y da su punto'] = {
  $E = Nuevo-Escenario 'd'
  $d = Join-Path $E.Raiz 'batch-antiguo'
  $viejo = [ordered]@{
    version = 1; batch = 'batch-antiguo'; legacy = (Join-Path $E.Raiz 'original-acme'); migrado = $d; plantilla = (Join-Path $E.Raiz 'referencia-acme')
    modelo = 'claude-sonnet-5.5'; respuesta = 'parar'; fase = 'fichas-clase'; creado = '2026-11-10T09:00:00'; actualizado = '2026-11-10T09:30:00'; fin = '2026-11-10T09:30:00'
  }
  $b = Nuevo-Batch $E 'batch-antiguo' $viejo
  $r = Donde $E @('-Migrado', $b.Dir)
  Igual 'sale con 0' 0 $r.Codigo
  Comprueba 'no escribe ningun error' ($r.Salida -notmatch '(?i)exception|cannot |at line|error:') (Cola $r.Salida)
  $bl = Bloques $r.Salida
  $p = Campo-De $bl['batch-antiguo'] 'Punto'
  Comprueba 'da su punto: la fase y la fecha del fin' ($p -and $p.Texto -match 'fichas-clase' -and $p.Texto -match '10-11-2026 09:30') (Cola $r.Salida)
  $s = Campo-De $bl['batch-antiguo'] 'Siguiente'
  Comprueba 'da su siguiente: cortada, con el comando de la pasada' ($s -and $s.Texto -match 'cortado' -and $s.Comando.Count -eq 1 -and $s.Comando[0].StartsWith('.\migracion.ps1 -Legacy ')) (Cola $r.Salida)
  # el estado mas viejo posible: casi vacio
  $E2 = Nuevo-Escenario 'd2'
  $b2 = Nuevo-Batch $E2 'batch-nada' ([ordered]@{ version = 1; batch = 'batch-nada'; migrado = (Join-Path $E2.Raiz 'batch-nada'); fase = 'mapa' })
  $r2 = Donde $E2 @('-Migrado', $b2.Dir)
  Comprueba 'un estado casi vacio tampoco falla' ($r2.Codigo -eq 0 -and $null -ne (Campo-De (Bloques $r2.Salida)['batch-nada'] 'Siguiente')) (Cola $r2.Salida)
  # un estado.json roto se dice y no tumba a los demas
  $E3 = Nuevo-Escenario 'd3'
  [void](Nuevo-Batch $E3 'batch-a' (Estado-Base 'batch-a' (Join-Path $E3.Raiz 'batch-a')))
  [void](Nuevo-Batch $E3 'batch-b' $null @{ 'estado.json' = '{ esto no es json' })
  $r3 = Donde $E3
  $bl3 = Bloques $r3.Salida
  Comprueba 'un estado.json roto: el otro batch sale igual y el roto lo dice' ($r3.Codigo -eq 0 -and $bl3.Contains('batch-a') -and $bl3.Contains('batch-b') -and (($bl3['batch-b'] -join ' ') -match 'estado\.json')) (Cola $r3.Salida)
}

$Pruebas['e) sin -Migrado: un bloque por batch con estado.json, en orden alfabetico'] = {
  $E = Nuevo-Escenario 'e'
  [void](Nuevo-Batch $E 'batch-b' (Estado-Base 'batch-b' (Join-Path $E.Raiz 'batch-b')))
  [void](Nuevo-Batch $E 'batch-c' $null)
  [void](Nuevo-Batch $E 'batch-a' (Estado-Base 'batch-a' (Join-Path $E.Raiz 'batch-a') @{ fase = 'mapa'; fin = '' }))
  Escribe $E.Raiz 'otra-carpeta/leeme.txt' 'no es un batch'
  $r = Donde $E
  Igual 'sale con 0' 0 $r.Codigo
  $bl = Bloques $r.Salida
  Igual 'dos bloques (el batch sin estado.json no sale)' 2 @($bl.Keys).Count
  Igual 'en orden alfabetico' 'batch-a|batch-b' (@($bl.Keys) -join '|')
  Comprueba 'el que corre dice que corre' ((Campo-De $bl['batch-a'] 'Punto').Texto -match 'mapa' -and (Campo-De $bl['batch-a'] 'Punto').Texto -match 'corriendo') (Cola $r.Salida)
  Comprueba 'el que acabo dice terminado' ((Campo-De $bl['batch-b'] 'Punto').Texto -match 'terminado') (Cola $r.Salida)
  $lineas = @($r.Salida -split "\r?\n" | Where-Object { $_.Trim() })
  Comprueba 'la ultima linea manda a FLUJO.md' ($lineas[-1] -cmatch ('^Los pasos completos est' + $a_ + 'n en FLUJO\.md\.?$')) $lineas[-1]
  # con -Migrado solo sale ese
  $r2 = Donde $E @('-Migrado', (Join-Path $E.Raiz 'batch-b'))
  Igual 'con -Migrado, solo ese bloque' 'batch-b' (@((Bloques $r2.Salida).Keys) -join '|')
  # ningun batch
  $E0 = Nuevo-Escenario 'e0'
  Escribe $E0.Raiz 'otra-carpeta/leeme.txt' 'no es un batch'
  $r0 = Donde $E0
  Comprueba 'sin ningun batch lo dice y apunta a -Migrado' ($r0.Codigo -eq 0 -and $r0.Salida -match '-Migrado' -and @((Bloques $r0.Salida).Keys).Count -eq 0) (Cola $r0.Salida)
}

$Pruebas['f) solo lectura: ni un fichero de migracion-* ni el repo cambian'] = {
  $E = Nuevo-Escenario 'f'
  $b1 = Nuevo-Batch $E 'batch-uno' (Estado-Base 'batch-uno' (Join-Path $E.Raiz 'batch-uno') @{ respuesta = 'corregir' }) (@{ 'correcciones.json' = (Correccion-Datos $true); 'cobertura-antes.json' = (Cobertura-Datos 70); 'prueba-local.json' = (Local-Datos 0) })
  $b2 = Nuevo-Batch $E 'batch-dos' (Estado-Base 'batch-dos' (Join-Path $E.Raiz 'batch-dos') @{ fin = ''; fase = 'mapa' })
  $b3 = Nuevo-Batch $E 'batch-tres' $null
  Escribe $b1.Salida 'index.html' '<html>portada</html>'
  Escribe $b3.Salida 'registros/nota.log' 'sin estado.json'
  Escribe $b1.Salida 'registros/correccion.log' 'linea'
  $todos = @($b1, $b2, $b3)
  foreach ($b in $todos) { Envejece $b.Dir }
  $antes = @{}
  $gitAntes = @{}
  foreach ($b in $todos) { $antes[$b.Nombre] = Foto $b.Salida; $gitAntes[$b.Nombre] = GitEn $b.Dir @('status', '--porcelain', '--ignored') }
  $r1 = Donde $E
  $r2 = Donde $E @('-Migrado', $b1.Dir)
  $r3 = Donde $E @('-Migrado', $b3.Dir, '-Legacy', (Join-Path $E.Raiz 'original-acme'))
  Comprueba 'las tres llamadas salen con 0' ($r1.Codigo -eq 0 -and $r2.Codigo -eq 0 -and $r3.Codigo -eq 0) (Cola $r1.Salida)
  foreach ($b in $todos) {
    Igual ($b.Nombre + ' : mismos ficheros, tamanos y fechas') $antes[$b.Nombre] (Foto $b.Salida)
    Igual ($b.Nombre + ' : mismo git status --porcelain --ignored') $gitAntes[$b.Nombre] (GitEn $b.Dir @('status', '--porcelain', '--ignored'))
  }
  Comprueba 'no deja nada nuevo junto a los scripts' (@(Get-ChildItem -LiteralPath $E.Scripts -File | Where-Object { $_.Name -notin @('comun.ps1', 'tareas.ps1', 'informe.ps1', 'donde-estoy.ps1') }).Count -eq 0)
  # y el script no llama a nada que escriba, ni a Copilot ni a Maven
  if (Test-Path -LiteralPath $Script) {
    $t = Codigo-De $Script -SinPanel
    Comprueba 'el codigo (sin el del panel) no llama a git, mvn ni copilot' ($t -notmatch '(?i)(^|[\s;(&|])(git|mvn|mvnw|copilot)(\.exe|\.cmd)?\s+-' -and $t -notmatch 'Invoke-Nativo|Invoke-Proceso|Get-Lanzador|Invoke-Llamadas|Invoke-Ronda|Start-Process')
    Comprueba 'el codigo (sin el del panel) no escribe: nada de Save/Write/Set/Out/Add/New/Remove/Move/Copy' ($t -notmatch 'Save-Json|Write-Json|Write-Informes|Save-Pagina|Set-Content|Out-File|Add-Content|New-Item|Remove-Item|Move-Item|Copy-Item|Rename-Item|WriteAll|AppendAll|\.Delete\(|SetLastWrite')
  }
}

$Pruebas['g) preflight: sin preflight-resultado.txt junto a los scripts sale la linea del preflight; con el, no'] = {
  $E = Nuevo-Escenario 'g'
  [void](Nuevo-Batch $E 'batch-a' (Estado-Base 'batch-a' (Join-Path $E.Raiz 'batch-a')))
  $r = Donde $E
  Igual 'sale con 0' 0 $r.Codigo
  $lineas = @($r.Salida -split "\r?\n")
  $i = -1
  for ($k = 0; $k -lt $lineas.Count; $k++) { if ($lineas[$k] -match 'No has pasado el preflight en este equipo') { $i = $k; break } }
  Comprueba 'sale No has pasado el preflight en este equipo' ($i -ge 0) (Cola $r.Salida)
  Comprueba 'va al principio, antes del primer batch' ($i -ge 0 -and $i -lt (@($lineas | Where-Object { $_ -match '^=== ' } | ForEach-Object { [array]::IndexOf($lineas, $_) })[0])) (Cola $r.Salida)
  Comprueba 'con su comando, sangrado y en su linea: .\preflight.ps1' ($i -ge 0 -and @($lineas | Where-Object { $_ -ceq '    .\preflight.ps1' }).Count -eq 1) (Cola $r.Salida)
  Escribe $E.Scripts 'preflight-resultado.txt' "resultado inventado`n"
  $r2 = Donde $E
  Comprueba 'con preflight-resultado.txt no sale la linea ni el comando' ($r2.Codigo -eq 0 -and $r2.Salida -notmatch 'preflight') (Cola $r2.Salida)
  Comprueba 'y el bloque del batch sale igual' ($r2.Salida -match '=== batch-a ===') (Cola $r2.Salida)
}

$Pruebas['h) entidades HTML: &quot;, &amp;, &lt; y &gt; salen como " & < >'] = {
  $E = Nuevo-Escenario 'h'
  $n = 'lote&recibos'
  $dir = Join-Path $E.Raiz $n
  [void](Nuevo-Batch $E $n (Estado-Base $n $dir @{ fin = ''; fase = 'mapa' }))
  # sin ramaOrigen ni base de correccion: la rama de origen es el texto <tu-rama>, que el HTML escribe con &lt; y &gt;
  $m2 = 'lote-sin-origen'
  $dir2 = Join-Path $E.Raiz $m2
  [void](Nuevo-Batch $E $m2 (Estado-Base $m2 $dir2 @{ respuesta = 'corregir'; ramaOrigen = ''; rama = '' }) @{ 'correcciones.json' = [ordered]@{ completa = $true; codigo = 0; rama = 'rescate/x'; base = ''; commits = @([ordered]@{ hash = 'abc'; paso = 'estructura'; asunto = 'x' }); atascados = @(); resueltos = @(); variablesNuevas = @() } })
  # un detalle con comillas, & y < >: va al texto, no al comando
  $m3 = 'lote-detalle'
  [void](Nuevo-Batch $E $m3 (Estado-Base $m3 (Join-Path $E.Raiz $m3) @{ pruebaLocal = [ordered]@{ resultado = 'fallo'; codigo = 1; minutos = 1; detalle = 'Maven dice <fallo> & "algo"'; registro = 'x.log' } }))
  $r = Donde $E
  Igual 'sale con 0' 0 $r.Codigo
  Comprueba 'no queda ninguna entidad sin decodificar' ($r.Salida -notmatch '&(quot|amp|lt|gt|#39);') (Cola $r.Salida)
  $bl = Bloques $r.Salida
  $s = Campo-De $bl[$n] 'Siguiente'
  Comprueba 'una ruta con & sale con & y las comillas del comando con "' ($s -and $s.Comando.Count -eq 1 -and $s.Comando[0].Contains('-Migrado "' + $dir + '"')) (Cola $r.Salida)
  $s2 = Campo-De $bl[$m2] 'Siguiente'
  Comprueba 'la rama <tu-rama> sale con < y >' ($s2 -and $s2.Comando.Count -eq 3 -and $s2.Comando[0].Contains('"<tu-rama>..rescate/x"')) (Cola $r.Salida)
  $s3 = Campo-De $bl[$m3] 'Siguiente'
  Comprueba 'el detalle del texto sale con <fallo>, & y las comillas dobles, y no se confunde con una etiqueta' ($s3 -and $s3.Texto.Contains('Maven dice <fallo> & "algo"')) (Cola $r.Salida)
}

$Pruebas['i) varias carpetas migracion-*: se usa la del estado.json mas reciente; la fecha es la de fin o la del fichero'] = {
  $E = Nuevo-Escenario 'i'
  $d = Join-Path $E.Raiz 'batch-doble'
  $b = Nuevo-Batch $E 'batch-doble' (Estado-Base 'batch-doble' $d @{ fase = 'mapa'; fin = '' }) @{} 'migracion-viejo'
  Escribe-Json $d 'migracion-nuevo/datos/estado.json' (Estado-Base 'batch-doble' $d @{ fase = 'hecha'; fin = '2026-11-18T12:00:00' })
  [System.IO.File]::SetLastWriteTime((Join-Path $d 'migracion-viejo/datos/estado.json'), [datetime]::new(2026, 11, 1, 8, 30, 0))
  [System.IO.File]::SetLastWriteTime((Join-Path $d 'migracion-nuevo/datos/estado.json'), [datetime]::new(2026, 11, 18, 12, 0, 0))
  $r = Donde $E @('-Migrado', $d)
  $bl = Bloques $r.Salida
  $p = Campo-De $bl['batch-doble'] 'Punto'
  Comprueba 'con -Migrado usa la carpeta nueva: terminado, con la fecha de su fin' ($p -and $p.Texto -match 'terminado' -and $p.Texto -match '18-11-2026 12:00') (Cola $r.Salida)
  $r2 = Donde $E
  $p2 = Campo-De (Bloques $r2.Salida)['batch-doble'] 'Punto'
  Comprueba 'sin -Migrado tambien, y un solo bloque' ($p2 -and $p2.Texto -match 'terminado' -and @((Bloques $r2.Salida).Keys).Count -eq 1) (Cola $r2.Salida)
  # al reves: la vieja pasa a ser la mas reciente y, sin fin, su fecha es la del fichero
  [System.IO.File]::SetLastWriteTime((Join-Path $d 'migracion-viejo/datos/estado.json'), [datetime]::new(2026, 11, 19, 7, 45, 0))
  $r3 = Donde $E @('-Migrado', $d)
  $p3 = Campo-De (Bloques $r3.Salida)['batch-doble'] 'Punto'
  Comprueba 'ahora manda la otra: fase mapa, corriendo, con la fecha del fichero (sin fin)' ($p3 -and $p3.Texto -match 'mapa' -and $p3.Texto -match 'corriendo' -and $p3.Texto -match '19-11-2026 07:45') (Cola $r3.Salida)
}

$Pruebas['j) cabecera y forma del script: ASCII, USO con ejemplos, sin sintaxis que 5.1 no conoce'] = {
  Comprueba 'existe donde-estoy.ps1' (Test-Path -LiteralPath $Script)
  if (-not (Test-Path -LiteralPath $Script)) { return }
  $bytes = [System.IO.File]::ReadAllBytes($Script)
  Comprueba 'donde-estoy.ps1 es ASCII puro' (@($bytes | Where-Object { $_ -gt 127 }).Count -eq 0)
  Comprueba 'este banco tambien' (@([System.IO.File]::ReadAllBytes($EsteBanco) | Where-Object { $_ -gt 127 }).Count -eq 0)
  $t = [System.IO.File]::ReadAllText($Script)
  Comprueba 'empieza por un bloque de ayuda con USO' ($t -match '(?s)^<#.*\bUSO\b.*#>')
  Comprueba 'la cabecera da ejemplos con y sin -Migrado' ($t -match '(?m)^\s+\.\\donde-estoy\.ps1\s*(#.*)?$' -and $t -match '(?m)^\s+\.\\donde-estoy\.ps1 -Migrado ')
  $codigo = Codigo-De $Script
  Comprueba 'sin ?? ni ?. ni -replace con scriptblock' ($codigo -notmatch '\?\?' -and $codigo -notmatch '\w\?\.' -and $codigo -notmatch '-replace\s+[^|]*,\s*\{')
  Comprueba 'carga comun.ps1 e informe.ps1 con un punto y no carga rescate.ps1' ($t -match "\.\s+\(Join-Path \`$PSScriptRoot 'comun\.ps1'\)" -and $t -match "\.\s+\(Join-Path \`$PSScriptRoot 'informe\.ps1'\)" -and $t -notmatch "\.\s+\(Join-Path \`$PSScriptRoot 'rescate\.ps1'\)")
}

$Pruebas['k) la ayuda de una parada: con parada.ayuda sale debajo del comando para pegar en Copilot; sin ella, nada'] = {
  $E = Nuevo-Escenario 'k'
  $ayuda = "Estoy ejecutando migracion.ps1 y se ha parado. Motivo: fallo-raro. Detalle: <nada> & ""otra"" cosa.`nEl registro esta en: registros/correccion.log`n`nDime que hago."
  $pOtro = [ordered]@{ motivo = 'fallo-raro'; detalle = 'algo inesperado'; registro = 'registros/correccion.log'; ayuda = $ayuda }
  $pCop = [ordered]@{ motivo = 'copilot-no-responde'; detalle = '6 llamadas seguidas'; registro = 'registros/x.log'; ayuda = 'Pega esto y dime si Copilot responde.' }
  $pSin = [ordered]@{ motivo = 'fallo-raro'; detalle = 'algo inesperado'; registro = 'registros/correccion.log' }
  $pVacia = [ordered]@{ motivo = 'fallo-raro'; detalle = 'algo inesperado'; registro = 'registros/correccion.log'; ayuda = '' }
  foreach ($x in @(@('k-otro', $pOtro), @('k-copilot', $pCop), @('k-sin-ayuda', $pSin), @('k-ayuda-vacia', $pVacia))) {
    [void](Nuevo-Batch $E $x[0] (Estado-Base $x[0] (Join-Path $E.Raiz $x[0]) @{ fase = 'correccion'; parada = $x[1] }))
  }
  [void](Nuevo-Batch $E 'k-corriendo' (Estado-Base 'k-corriendo' (Join-Path $E.Raiz 'k-corriendo') @{ fin = ''; fase = 'correccion'; parada = $pOtro }))
  [void](Nuevo-Batch $E 'k-hecho' (Estado-Base 'k-hecho' (Join-Path $E.Raiz 'k-hecho')))
  $r = Donde $E
  Igual 'sale con 0' 0 $r.Codigo
  $bl = Bloques $r.Salida
  $l = @($bl['k-otro'])
  $i = [array]::IndexOf($l, 'Para pegar en Copilot:')
  Comprueba 'parada otro: sale la linea "Para pegar en Copilot:"' ($i -ge 0) (Cola $r.Salida)
  $s = Campo-De $l 'Siguiente'
  Comprueba 'va justo debajo del comando de Siguiente' ($i -ge 0 -and $s -and $s.Comando.Count -eq 1 -and $l[$i - 1] -ceq ('    ' + $s.Comando[0])) (Cola $r.Salida)
  $esperado = @($ayuda -split "`n" | ForEach-Object { ('    ' + $_).TrimEnd() })
  $real = @()
  if ($i -ge 0) { $real = @($l[($i + 1)..($i + $esperado.Count)]) }
  Igual 'el texto de la ayuda, sangrado con 4 espacios y con sus saltos de linea (los signos < > & " tal cual)' ($esperado -join '|') ($real -join '|')
  Comprueba 'despues de la ayuda no queda nada mas que lineas en blanco' ($i -ge 0 -and @($l[($i + 1 + $esperado.Count)..($l.Count - 1)] | Where-Object { $_.Trim() }).Count -eq 0) (Cola $r.Salida)
  Comprueba 'parada de Copilot: tambien la lleva' (@($bl['k-copilot']) -contains 'Para pegar en Copilot:' -and @($bl['k-copilot']) -contains '    Pega esto y dime si Copilot responde.') (Cola $r.Salida)
  Comprueba 'parada otro sin ayuda: no sale nada' (@($bl['k-sin-ayuda']) -notcontains 'Para pegar en Copilot:' -and $null -ne (Campo-De $bl['k-sin-ayuda'] 'Siguiente'))
  Comprueba 'parada otro con ayuda vacia: no sale nada' (@($bl['k-ayuda-vacia']) -notcontains 'Para pegar en Copilot:')
  Comprueba 'una pasada que ya corre de nuevo (fin vacio) no la ensena aunque quede la parada vieja' (@($bl['k-corriendo']) -notcontains 'Para pegar en Copilot:')
  Comprueba 'un batch sin parada no la lleva' (@($bl['k-hecho']) -notcontains 'Para pegar en Copilot:')
}

$Pruebas['l) cobertura: Despues dice cuando se midio (la fecha del fichero que manda) y donde mirar si ya se lanzo'] = {
  $E = Nuevo-Escenario 'l'
  $b1 = Nuevo-Batch $E 'l-despues' (Estado-Base 'l-despues' (Join-Path $E.Raiz 'l-despues')) @{ 'cobertura-antes.json' = (Cobertura-Datos 70); 'cobertura-despues.json' = (Cobertura-Datos 60) }
  [System.IO.File]::SetLastWriteTime((Join-Path $b1.Salida 'datos/cobertura-antes.json'), [datetime]::new(2026, 11, 10, 8, 0, 0))
  [System.IO.File]::SetLastWriteTime((Join-Path $b1.Salida 'datos/cobertura-despues.json'), [datetime]::new(2026, 11, 17, 16, 45, 0))
  $b2 = Nuevo-Batch $E 'l-previa' (Estado-Base 'l-previa' (Join-Path $E.Raiz 'l-previa')) @{ 'cobertura-antes.json' = (Cobertura-Datos 70) }
  [System.IO.File]::SetLastWriteTime((Join-Path $b2.Salida 'datos/cobertura-antes.json'), [datetime]::new(2026, 11, 12, 9, 30, 0))
  $b3 = Nuevo-Batch $E 'l-alta' (Estado-Base 'l-alta' (Join-Path $E.Raiz 'l-alta')) @{ 'cobertura-antes.json' = (Cobertura-Datos 85) }
  $r = Donde $E
  Igual 'sale con 0' 0 $r.Codigo
  $bl = Bloques $r.Salida
  $min = 'm' + $i_ + 'nimo 80 %'
  $d = Campo-De $bl['l-despues'] $Despues_
  Igual 'con las dos, la fecha es la del fichero de despues' ('La cobertura medida el 17-11-2026 16:45 es 60 % (' + $min + ').') $d.Texto
  Igual 'el comando sigue siendo uno: rescate.ps1 -Repo con -Cobertura' ('.\rescate.ps1 -Repo "' + (Join-Path $E.Raiz 'l-despues') + '" -Cobertura') ($d.Comando -join ' / ')
  $nota = 'Si ya lo has lanzado despu' + $e_ + 's de esa fecha, mira el resultado en ' + (Join-Path $E.Raiz 'l-despues') + '-rescate\.rescate\cobertura-faltan.md.'
  $l = @($bl['l-despues'])
  $i = [array]::IndexOf($l, '    ' + $d.Comando[0])
  Comprueba 'justo despues del comando va la linea de donde mirar si ya se lanzo' ($i -ge 0 -and $l[$i + 1] -ceq $nota) ($l -join ' / ')
  $d2 = Campo-De $bl['l-previa'] $Despues_
  Igual 'solo con la de antes, la fecha es la de su fichero' ('La cobertura medida el 12-11-2026 09:30 es 70 % (' + $min + ').') $d2.Texto
  $l2 = @($bl['l-previa'])
  $nota2 = 'Si ya lo has lanzado despu' + $e_ + 's de esa fecha, mira el resultado en ' + (Join-Path $E.Raiz 'l-previa') + '-rescate\.rescate\cobertura-faltan.md.'
  Comprueba 'y su linea de donde mirar lleva su ruta' ($l2 -ccontains $nota2) ($l2 -join ' / ')
  Comprueba 'sin Despues (cobertura alta) no sale ni la fecha ni la linea de donde mirar' (@($bl['l-alta'] | Where-Object { $_ -match 'cobertura' }).Count -eq 0) ($bl['l-alta'] -join ' / ')
  Comprueba 'la linea de donde mirar solo sale en los dos batchs con Despues (2 en toda la salida)' (@($r.Salida -split "\r?\n" | Where-Object { $_ -match 'cobertura-faltan' }).Count -eq 2) (Cola $r.Salida)
}

$Pruebas['m42 (e) el comando lleva las opciones de la pasada que guarda estado.json (-Practicas, -Reglas, -MaxHoras, -Limite, -SinPruebaLocal); el de un estado.json de antes es el de siempre'] = {
  $E = Nuevo-Escenario 'm42-e'
  $mAntes = Join-Path $E.Raiz 'e-previo'
  $mCon = Join-Path $E.Raiz 'e-con'
  [void](Nuevo-Batch $E 'e-previo' (Estado-Base 'e-previo' $mAntes @{ fin = ''; fase = 'mapa' }))
  [void](Nuevo-Batch $E 'e-con' (Estado-Base 'e-con' $mCon @{ fin = ''; fase = 'mapa'; practicas = $true; reglas = $false; maxHoras = 2; limite = 5; sinPruebaLocal = $true }))
  $r = Donde $E
  Igual 'sale con 0' 0 $r.Codigo
  $bl = Bloques $r.Salida
  $orig = Join-Path $E.Raiz 'original-acme'
  $ref = Join-Path $E.Raiz 'referencia-acme'
  $base = '.\migracion.ps1 -Legacy "' + $orig + '" -Migrado "<M>" -Plantilla "' + $ref + '" -Modelo claude-sonnet-5.5 -SoloInforme'
  $a = Campo-De $bl['e-previo'] 'Siguiente'
  Igual 'sin los campos nuevos: el comando de siempre' ($base.Replace('<M>', $mAntes)) ($a.Comando -join ' / ')
  $c = Campo-De $bl['e-con'] 'Siguiente'
  Comprueba 'con practicas = true el comando lleva -Practicas' ($c.Comando.Count -eq 1 -and $c.Comando[0] -cmatch ' -Practicas( |$)') ($c.Comando -join ' / ')
  Igual 'y las demas opciones guardadas, en orden y sin -Reglas (estaba en false)' ($base.Replace('<M>', $mCon) + ' -Practicas -MaxHoras 2 -Limite 5 -SinPruebaLocal') ($c.Comando -join ' / ')
}

# ================================ EL PANEL (-Panel) ================================
# panel-datos.js, que escribe donde-estoy.ps1 -Panel junto a los scripts: su texto y, ya leido, el JSON de su linea 'window.DATOS = ...;'. $null si no hay fichero.
function Panel-Texto($E) {
  $f = Join-Path $E.Scripts 'panel-datos.js'
  if (-not (Test-Path -LiteralPath $f)) { return $null }
  return [System.IO.File]::ReadAllText($f)
}

function Panel-Datos($E) {
  $t = Panel-Texto $E
  $marca = 'window.DATOS = '
  if ($null -eq $t -or $t.IndexOf($marca) -lt 0) { return $null }
  return ($t.Substring($t.IndexOf($marca) + $marca.Length).Trim().TrimEnd(';') | ConvertFrom-Json)
}

function Panel-De($Datos, [string]$Nombre) { return @($Datos.batches | Where-Object { $_.nombre -ceq $Nombre })[0] }

# Un repo de configmap de juguete: PENDIENTE.md (3 marcas, que no cuentan), un fichero con 1 marca en un commit cuyo mensaje tambien la lleva (su texto
# queda en .git, que tampoco cuenta) y un fichero nuevo sin commit con otra: 2 <PENDIENTE que quedan y una linea de git status.
function Nuevo-Configmap([string]$Dir) {
  Escribe $Dir 'PENDIENTE.md' "# Pendiente`n- <PENDIENTE> a`n- <PENDIENTE> b`n- <PENDIENTE> c`n"
  Escribe $Dir 'app/config.properties' "url=<PENDIENTE-url>`nusuario=acme`n"
  Inicia-Repo $Dir
  [void](GitEn $Dir @('commit', '-q', '--allow-empty', '-m', 'config del batch <PENDIENTE>'))
  Escribe $Dir 'app/nuevo.properties' "clave=<PENDIENTE>`n"
}

# La carpeta de rescate de un batch: un worktree de su repo en una rama rescate/ con $Commits commits que la rama del migrado no tiene.
function Nuevo-Rescate($B, [int]$Commits) {
  $wt = $B.Dir + '-rescate'
  [void](GitEn $B.Dir @('worktree', 'add', '-q', '-b', 'rescate/feat-recibos-20261118-0900', $wt))
  for ($i = 1; $i -le $Commits; $i++) {
    Escribe $wt "src/main/java/com/acme/Rescate$i.java" "package com.acme;`npublic class Rescate$i { }`n"
    [void](GitEn $wt @('add', '-A'))
    [void](GitEn $wt @('commit', '-q', '-m', "rescate: lote $i"))
  }
  return $wt
}

$Pruebas['panel (a) -Panel: panel-datos.js con cada batch; el de configmap trae su cm (PENDIENTE.md y .git no cuentan) y el de rescate sus commits sin juntar'] = {
  $E = Nuevo-Escenario 'panel-a'
  $cm = Join-Path $E.Raiz 'cm-batch-uno'
  $inv = Join-Path $E.Raiz 'inventario-uno'
  Nuevo-Configmap $cm
  $pl = Local-Datos 1
  $pl['commitMigrado'] = '0123456789abcdef0123456789abcdef01234567'
  $uno = Join-Path $E.Raiz 'batch-uno'
  $b1 = Nuevo-Batch $E 'batch-uno' (Estado-Base 'batch-uno' $uno) @{ 'configmap.json' = ([ordered]@{ version = 1; destino = $cm; inventario = $inv }); 'prueba-local.json' = $pl }
  $dos = Join-Path $E.Raiz 'batch-dos'
  $cierre = [ordered]@{ antes = '1111111aaaaaaa'; sha = '2222222bbbbbbb'; hecho = $true; avisos = @(); revisar = @() }
  $b2 = Nuevo-Batch $E 'batch-dos' (Estado-Base 'batch-dos' $dos @{ javaLegacy = 'C:\Java\jdk8u402'; cierre = $cierre }) @{ 'prueba-local.json' = (Local-Incompleta 2) }
  $wt = Nuevo-Rescate $b2 1
  $r = Donde $E @('-Panel')
  Igual 'sale con 0' 0 $r.Codigo
  $t = Panel-Texto $E
  Comprueba 'existe panel-datos.js junto a los scripts' ($null -ne $t) (Cola $r.Salida)
  if ($null -eq $t) { return }
  Comprueba 'lleva una linea que empieza por window.DATOS = y la nota de que no va a git' ($t -cmatch '(?m)^window\.DATOS = \{' -and $t.StartsWith('// Lo escribe donde-estoy.ps1 -Panel')) $t.Substring(0, [Math]::Min(120, $t.Length))
  Comprueba 'la fecha es "aaaa-mm-dd hh:mm"' ($t -cmatch '"fecha":\s*"\d{4}-\d{2}-\d{2} \d{2}:\d{2}"')
  $lineas = @($r.Salida -split "\r?\n" | Where-Object { $_.Trim() })
  Igual 'la ultima linea dice donde queda el fichero' ('Panel: ' + (Join-Path $E.Scripts 'panel-datos.js') + '. Abre panel.html con doble clic (o recargalo).') $lineas[-1]
  $d = Panel-Datos $E
  Igual 'dos batch, por orden alfabetico' 'batch-dos|batch-uno' ((@($d.batches | ForEach-Object { $_.nombre })) -join '|')
  $bl = Bloques $r.Salida
  # el batch con configmap
  $u = Panel-De $d 'batch-uno'
  Igual 'uno : migrado' $uno $u.migrado
  Igual 'uno : original (estado.legacy)' (Join-Path $E.Raiz 'original-acme') $u.original
  Igual 'uno : jdk vacio' '' $u.jdk
  Igual 'uno : datos es su carpeta migracion-*' $b1.Salida $u.datos
  Igual 'uno : sin carpeta de rescate, rescate vacio' '' $u.rescate
  Igual 'uno : inventario de configmap.json' $inv $u.inventario
  Igual 'uno : configmap es el destino de configmap.json' $cm $u.configmap
  Igual 'uno : punto, el mismo texto que Punto' (Campo-De $bl['batch-uno'] 'Punto').Texto $u.punto
  $s = Campo-De $bl['batch-uno'] 'Siguiente'
  Igual 'uno : siguiente, el mismo texto que Siguiente' $s.Texto $u.siguiente
  Igual 'uno : comando, las mismas lineas' ($s.Comando -join ' / ') (@($u.comando) -join ' / ')
  Igual 'uno : rama' 'main' $u.rama
  Comprueba 'uno : sin rescate, sinJuntar es null' ($null -eq $u.sinJuntar)
  Igual 'uno : prueba, commit corto' '0123456' $u.prueba.commit
  Igual 'uno : prueba, casos' 2 $u.prueba.casos
  Igual 'uno : prueba, distintos' 1 $u.prueba.distintos
  Igual 'uno : prueba, sin preparar' 0 $u.prueba.sinPreparar
  Comprueba 'uno : sin cierre, cierre es null' ($null -eq $u.cierre)
  Comprueba 'uno : tiene cm' ($null -ne $u.cm)
  if ($null -ne $u.cm) {
    Igual 'uno : cm.pendientes cuenta 2 (PENDIENTE.md y .git no cuentan)' 2 $u.cm.pendientes
    Igual 'uno : cm.sinCommit, la linea de git status --porcelain' '?? app/nuevo.properties' (@($u.cm.sinCommit) -join '|')
    Comprueba 'uno : sin upstream, cm.sinPush es null' ($null -eq $u.cm.sinPush)
    Igual 'uno : cm.ultimo, hash corto y asunto del ultimo commit' (GitEn $cm @('log', '-1', '--format=%h %s')) $u.cm.ultimo
  }
  # el batch con rescate
  $v = Panel-De $d 'batch-dos'
  Igual 'dos : jdk (estado.javaLegacy)' 'C:\Java\jdk8u402' $v.jdk
  Igual 'dos : rescate, la carpeta que existe' $wt $v.rescate
  Igual 'dos : sinJuntar, el commit de rescate' 1 $v.sinJuntar
  Igual 'dos : sin configmap.json, inventario vacio' '' $v.inventario
  Igual 'dos : sin configmap.json, configmap vacio' '' $v.configmap
  Comprueba 'dos : sin configmap, cm es null' ($null -eq $v.cm)
  Igual 'dos : prueba, casos' 3 $v.prueba.casos
  Igual 'dos : prueba, sin preparar' 2 $v.prueba.sinPreparar
  Igual 'dos : prueba, sin commit guardado, commit vacio' '' $v.prueba.commit
  Comprueba 'dos : cierre hecho y su sha' ($v.cierre.hecho -eq $true -and $v.cierre.sha -ceq '2222222bbbbbbb') ($v.cierre | ConvertTo-Json -Compress)
}

$Pruebas['panel (b) sin configmap.json: cm es null e inventario es vacio; con un destino que no existe o que no es un repo, cm tambien es null'] = {
  $E = Nuevo-Escenario 'panel-b'
  [void](Nuevo-Batch $E 'batch-sin' (Estado-Base 'batch-sin' (Join-Path $E.Raiz 'batch-sin')))
  $noRepo = Join-Path $E.Raiz 'cm-sin-git'
  Escribe $noRepo 'app/x.properties' "a=<PENDIENTE>`n"
  [void](Nuevo-Batch $E 'batch-no-repo' (Estado-Base 'batch-no-repo' (Join-Path $E.Raiz 'batch-no-repo')) @{ 'configmap.json' = ([ordered]@{ version = 1; destino = $noRepo; inventario = 'C:\inv\x' }) })
  $falta = Join-Path $E.Raiz 'cm-borrado'
  [void](Nuevo-Batch $E 'batch-borrado' (Estado-Base 'batch-borrado' (Join-Path $E.Raiz 'batch-borrado')) @{ 'configmap.json' = ([ordered]@{ version = 1; destino = $falta; inventario = '' }) })
  $r = Donde $E @('-Panel')
  Igual 'sale con 0' 0 $r.Codigo
  $d = Panel-Datos $E
  Comprueba 'hay panel-datos.js con 3 batch' ($null -ne $d -and @($d.batches).Count -eq 3) (Cola $r.Salida)
  if ($null -eq $d) { return }
  $a = Panel-De $d 'batch-sin'
  Comprueba 'sin configmap.json: cm es null' ($null -eq $a.cm)
  Igual 'sin configmap.json: inventario es vacio' '' $a.inventario
  Igual 'sin configmap.json: configmap es vacio' '' $a.configmap
  Comprueba 'sin configmap.json el campo cm sale como null (no falta)' ((Panel-Texto $E) -cmatch '"cm":\s*null')
  $b = Panel-De $d 'batch-no-repo'
  Comprueba 'destino que no es un repo git: cm es null' ($null -eq $b.cm)
  Igual 'pero configmap e inventario salen' ($noRepo + '|C:\inv\x') ($b.configmap + '|' + $b.inventario)
  $c = Panel-De $d 'batch-borrado'
  Comprueba 'destino que ya no existe: cm es null' ($null -eq $c.cm)
  Igual 'pero configmap sale como lo dice configmap.json' $falta $c.configmap
}

$Pruebas['panel (c) sin ningun batch: batches es [] y sale con 0'] = {
  $E = Nuevo-Escenario 'panel-c'
  Escribe $E.Raiz 'otra-carpeta/leeme.txt' 'no es un batch'
  [void](Nuevo-Batch $E 'batch-sin-empezar' $null)
  $r = Donde $E @('-Panel')
  Igual 'sale con 0' 0 $r.Codigo
  $t = Panel-Texto $E
  Comprueba 'escribe panel-datos.js' ($null -ne $t) (Cola $r.Salida)
  if ($null -eq $t) { return }
  Comprueba 'batches es una lista vacia (un batch sin empezar no sale)' ($t -cmatch '"batches":\s*\[\s*\]') $t
  Comprueba 'sigue diciendo lo de siempre: no he encontrado ningun batch y -Migrado' ($r.Salida -match 'No he encontrado ningun batch' -and $r.Salida -match '-Migrado') (Cola $r.Salida)
  Comprueba 'y dice donde queda el fichero' ($r.Salida -cmatch 'Panel: .*panel-datos\.js\. Abre panel\.html') (Cola $r.Salida)
  $d = Panel-Datos $E
  Comprueba 'el JSON se lee y no trae batch' ($null -ne $d -and @($d.batches).Count -eq 0)
}

$Pruebas['panel (d) sin -Panel no se escribe el fichero y la salida es la de siempre; con -Panel es la misma mas la linea Panel'] = {
  $E = Nuevo-Escenario 'panel-d'
  Escribe $E.Scripts 'preflight-resultado.txt' "resultado inventado`n"
  [void](Nuevo-Batch $E 'batch-a' (Estado-Base 'batch-a' (Join-Path $E.Raiz 'batch-a')))
  [void](Nuevo-Batch $E 'batch-c' $null)
  # la salida de un batch, tal como la daba el script antes de -Panel (capturada con la version sin el cambio)
  $antes = @('', '=== batch-a ===', 'Punto:     terminado (18-11-2026 10:00)', ('Siguiente: Pru' + $e_ + 'balo en pre: cada job tiene su guion en la p' + $a_ + 'gina 1.'), '', ('Los pasos completos est' + $a_ + 'n en FLUJO.md.')) -join "`n"
  $r0 = Donde $E
  Igual 'sin -Panel sale con 0' 0 $r0.Codigo
  Igual 'sin -Panel la salida es la de siempre, linea a linea' $antes $r0.Salida
  Comprueba 'sin -Panel no se escribe panel-datos.js' (-not (Test-Path -LiteralPath (Join-Path $E.Scripts 'panel-datos.js')))
  $r1 = Donde $E @('-Panel')
  Igual 'con -Panel tambien sale con 0' 0 $r1.Codigo
  Comprueba 'con -Panel se escribe' (Test-Path -LiteralPath (Join-Path $E.Scripts 'panel-datos.js')) (Cola $r1.Salida)
  $sin = @($r1.Salida -split "\r?\n" | Where-Object { $_ -cnotmatch '^Panel: ' }) -join "`n"
  Igual 'con -Panel, quitada la linea Panel, es la salida de siempre' $antes $sin
  Igual 'y esa linea es una sola' 1 @($r1.Salida -split "\r?\n" | Where-Object { $_ -cmatch '^Panel: ' }).Count
  # con mas batch (uno corriendo, uno parado) el panel tampoco cambia lo que sale por pantalla
  [void](Nuevo-Batch $E 'batch-b' (Estado-Base 'batch-b' (Join-Path $E.Raiz 'batch-b') @{ fase = 'mapa'; fin = '' }))
  [void](Nuevo-Batch $E 'batch-p' (Estado-Base 'batch-p' (Join-Path $E.Raiz 'batch-p') @{ fase = 'correccion'; parada = [ordered]@{ motivo = 'fallo-raro'; detalle = 'algo'; registro = 'registros/c.log'; ayuda = 'Pega esto' } }))
  $r2 = Donde $E
  $r3 = Donde $E @('-Panel')
  Igual 'con varios batch: sin -Panel, 0' 0 $r2.Codigo
  Igual 'con varios batch: con -Panel, 0' 0 $r3.Codigo
  $sin3 = @($r3.Salida -split "\r?\n" | Where-Object { $_ -cnotmatch '^Panel: ' }) -join "`n"
  Igual 'con varios batch, la salida con -Panel (sin su linea) es la de sin -Panel' $r2.Salida $sin3
  Igual 'y el fichero lleva los tres' 'batch-a|batch-b|batch-p' ((@((Panel-Datos $E).batches | ForEach-Object { $_.nombre })) -join '|')
  # un panel-datos.js de una pasada anterior no se toca sin -Panel
  Escribe $E.Scripts 'panel-datos.js' "// viejo`n"
  [void](Donde $E)
  Igual 'sin -Panel no toca el que ya habia' "// viejo`n" (Lee $E.Scripts 'panel-datos.js')
}

$Pruebas['panel (e) con -Carpeta busca los batch en esa carpeta, con y sin -Panel; si no existe, falla'] = {
  $E = Nuevo-Escenario 'panel-e'
  [void](Nuevo-Batch $E 'batch-junto' (Estado-Base 'batch-junto' (Join-Path $E.Raiz 'batch-junto')))
  # fuera de la carpeta de los scripts y de la de sus batch: M123 ya busca hasta 4 niveles por debajo de esta, y una carpeta dentro saldria sin -Carpeta
  $otra = Join-Path $Dir 'panel-e-otra'
  [void](Nuevo-Batch ([pscustomobject]@{ Raiz = $otra }) 'batch-lejos' (Estado-Base 'batch-lejos' (Join-Path $otra 'batch-lejos')))
  $r = Donde $E @('-Panel', '-Carpeta', $otra)
  Igual 'sale con 0' 0 $r.Codigo
  $d = Panel-Datos $E
  Igual 'el fichero lleva solo el de esa carpeta' 'batch-lejos' ((@($d.batches | ForEach-Object { $_.nombre })) -join '|')
  Igual 'y la pantalla, el mismo' 'batch-lejos' (@((Bloques $r.Salida).Keys) -join '|')
  $r2 = Donde $E @('-Carpeta', $otra)
  Igual 'sin -Panel tambien busca alli' 'batch-lejos' (@((Bloques $r2.Salida).Keys) -join '|')
  [void](Donde $E @('-Panel'))
  Igual 'sin -Carpeta, los de junto a los scripts' 'batch-junto' ((@((Panel-Datos $E).batches | ForEach-Object { $_.nombre })) -join '|')
  $r4 = Donde $E @('-Panel', '-Carpeta', (Join-Path $E.Raiz 'no-existe'))
  Comprueba 'una carpeta que no existe: falla y lo dice' ($r4.Codigo -ne 0 -and $r4.Salida -match 'no-existe') (Cola $r4.Salida)
}

$Pruebas['panel (f) una ruta con n con tilde: el fichero es ASCII puro y, leido, da la n con tilde y el resto de caracteres'] = {
  $E = Nuevo-Escenario 'panel-f'
  $nombre = 'batch-ca' + [char]0xF1 + 'on'
  $jdk = 'C:\Java\jdk-' + [char]0x20AC + '-' + [char]::ConvertFromUtf32(0x1F600)
  $dir = Join-Path $E.Raiz $nombre
  [void](Nuevo-Batch $E $nombre (Estado-Base $nombre $dir @{ javaLegacy = $jdk }))
  $r = Donde $E @('-Panel')
  Igual 'sale con 0' 0 $r.Codigo
  $f = Join-Path $E.Scripts 'panel-datos.js'
  Comprueba 'existe' (Test-Path -LiteralPath $f) (Cola $r.Salida)
  if (-not (Test-Path -LiteralPath $f)) { return }
  Igual 'el fichero no tiene ningun byte mayor de 0x7F' 0 @([System.IO.File]::ReadAllBytes($f) | Where-Object { $_ -gt 127 }).Count
  $t = [System.IO.File]::ReadAllText($f)
  Comprueba 'la n con tilde va escrita como \u00f1' ($t -cmatch '\\u00f1')
  $d = Panel-Datos $E
  $b = @($d.batches)[0]
  Igual 'leido, el nombre lleva su n con tilde' $nombre $b.nombre
  Igual 'y el migrado' $dir $b.migrado
  Igual 'y un euro y un par suplente (U+1F600) tambien vuelven' $jdk $b.jdk
}

$Pruebas['panel (g) con un solo batch, batches (y sus listas) siguen siendo listas'] = {
  $E = Nuevo-Escenario 'panel-g'
  $cm = Join-Path $E.Raiz 'cm-batch-unico'
  Nuevo-Configmap $cm
  Escribe $cm 'app/nuevo.properties' ''   # un solo fichero sin commit, para que sinCommit tenga una sola linea
  $m = Join-Path $E.Raiz 'batch-unico'
  [void](Nuevo-Batch $E 'batch-unico' (Estado-Base 'batch-unico' $m @{ fin = ''; fase = 'mapa' }) @{ 'configmap.json' = ([ordered]@{ version = 1; destino = $cm; inventario = '' }) })
  $r = Donde $E @('-Panel')
  Igual 'sale con 0' 0 $r.Codigo
  $t = Panel-Texto $E
  Comprueba 'hay panel-datos.js' ($null -ne $t) (Cola $r.Salida)
  if ($null -eq $t) { return }
  Comprueba 'batches es una lista con un objeto' ($t -cmatch '"batches":\s*\[\s*\{') $t
  Comprueba 'comando es una lista con una sola linea' ($t -cmatch '"comando":\s*\[\s*"(?:[^"\\]|\\.)*"\s*\]') $t
  Comprueba 'cm.sinCommit es una lista con una sola linea' ($t -cmatch '"sinCommit":\s*\[\s*"\?\? app/nuevo\.properties"\s*\]') $t
  $d = Panel-Datos $E
  Igual 'leido, un batch' 1 @($d.batches).Count
  Igual 'leido, un comando' 1 @($d.batches[0].comando).Count
}

$Pruebas['panel (h) solo lee: ni el migrado, ni su rescate, ni el configmap, ni migracion-* cambian; solo aparece panel-datos.js junto a los scripts, y sus git son de lectura'] = {
  $E = Nuevo-Escenario 'panel-h'
  $cm = Join-Path $E.Raiz 'cm-batch-uno'
  Nuevo-Configmap $cm
  $uno = Join-Path $E.Raiz 'batch-uno'
  $b1 = Nuevo-Batch $E 'batch-uno' (Estado-Base 'batch-uno' $uno) @{ 'configmap.json' = ([ordered]@{ version = 1; destino = $cm; inventario = '' }); 'prueba-local.json' = (Local-Datos 1) }
  $wt = Nuevo-Rescate $b1 2
  Escribe $b1.Salida 'registros/correccion.log' 'linea'
  $carpetas = @($b1.Dir, $wt, $cm)
  foreach ($c in $carpetas) { Envejece $c }
  $antes = @{}
  $gitAntes = @{}
  foreach ($c in $carpetas) { $antes[$c] = Foto $c -SinGit; $gitAntes[$c] = GitEn $c @('status', '--porcelain', '--ignored') }
  $logAntes = GitEn $b1.Dir @('log', '--all', '--format=%H %D')
  $r = Donde $E @('-Panel')
  Igual 'sale con 0' 0 $r.Codigo
  foreach ($c in $carpetas) {
    Igual ((Split-Path $c -Leaf) + ' : mismos ficheros, tamanos y fechas') $antes[$c] (Foto $c -SinGit)
    Igual ((Split-Path $c -Leaf) + ' : mismo git status --porcelain --ignored') $gitAntes[$c] (GitEn $c @('status', '--porcelain', '--ignored'))
  }
  Igual 'mismas ramas y commits' $logAntes (GitEn $b1.Dir @('log', '--all', '--format=%H %D'))
  Igual 'junto a los scripts solo aparece panel-datos.js' 'panel-datos.js' ((@(Get-ChildItem -LiteralPath $E.Scripts -File | Where-Object { $_.Name -notin @('comun.ps1', 'tareas.ps1', 'informe.ps1', 'donde-estoy.ps1') } | ForEach-Object { $_.Name })) -join '|')
  # el codigo del panel: sus git son de lectura y solo escribe un fichero
  $crudo = [System.IO.File]::ReadAllText($Script)
  $m = [regex]::Match($crudo, '(?s)\n# =+ EL PANEL =+.*?\n# =+ FIN DEL PANEL =+')
  Comprueba 'el codigo del panel va entre las marcas EL PANEL y FIN DEL PANEL' $m.Success
  if (-not $m.Success) { return }
  $panel = $m.Value -replace '(?m)^\s*#.*$', ''
  $subs = @([regex]::Matches($panel, "Get-(?:Salida|Cuenta)Git\s+\S+\s+@\('([\w-]+)'") | ForEach-Object { $_.Groups[1].Value })
  Comprueba 'lo llama con rev-parse, rev-list, status y log, y con nada mas' ($subs.Count -ge 5 -and @($subs | Where-Object { @('rev-parse', 'rev-list', 'status', 'log') -cnotcontains $_ }).Count -eq 0) ($subs -join ' ')
  Igual 'no llama a git ni a un proceso por otro camino que su envoltorio Get-SalidaGit' 1 ([regex]::Matches($panel, 'Invoke-Git|Invoke-Nativo|Invoke-Proceso|Start-Process|Get-Lanzador|\bgit\s+-')).Count
  Comprueba 'no usa mvn, copilot ni nada que escriba salvo WriteAllText' ($panel -notmatch '(?i)\b(mvn|mvnw|copilot)\b|Save-Json|Write-Json|Write-Informes|Set-Content|Out-File|Add-Content|New-Item|Remove-Item|Move-Item|Copy-Item|Rename-Item|AppendAll|\.Delete\(|SetLastWrite')
  Igual 'y WriteAllText una sola vez' 1 ([regex]::Matches($panel, 'WriteAllText')).Count
}

$Pruebas['panel (i) cm.sinPush cuenta los commits por delante de su upstream'] = {
  $E = Nuevo-Escenario 'panel-i'
  $cm = Join-Path $E.Raiz 'cm-batch-uno'
  Nuevo-Configmap $cm
  $remoto = Join-Path $E.Raiz 'remoto-cm.git'
  [void](New-Item -ItemType Directory -Path $remoto -Force)
  [void](GitEn $remoto @('init', '-q', '--bare'))
  [void](GitEn $cm @('remote', 'add', 'origin', $remoto))
  [void](GitEn $cm @('push', '-q', '-u', 'origin', 'main'))
  [void](GitEn $cm @('commit', '-q', '--allow-empty', '-m', 'uno sin subir'))
  [void](GitEn $cm @('commit', '-q', '--allow-empty', '-m', 'dos sin subir'))
  [void](Nuevo-Batch $E 'batch-uno' (Estado-Base 'batch-uno' (Join-Path $E.Raiz 'batch-uno')) @{ 'configmap.json' = ([ordered]@{ version = 1; destino = $cm; inventario = '' }) })
  $r = Donde $E @('-Panel')
  Igual 'sale con 0' 0 $r.Codigo
  $d = Panel-Datos $E
  $u = Panel-De $d 'batch-uno'
  Comprueba 'tiene cm' ($null -ne $u -and $null -ne $u.cm) (Cola $r.Salida)
  if ($null -eq $u -or $null -eq $u.cm) { return }
  Igual 'dos commits sin push' 2 $u.cm.sinPush
  Igual 'el ultimo es el segundo' (GitEn $cm @('log', '-1', '--format=%h %s')) $u.cm.ultimo
  [void](GitEn $cm @('push', '-q'))
  [void](Donde $E @('-Panel'))
  Igual 'tras subirlos, 0 (y no null)' '0' ('' + (Panel-De (Panel-Datos $E) 'batch-uno').cm.sinPush)
}

# ================================ M123: BATCH ANIDADOS ================================
# Sin -Migrado, donde-estoy.ps1 busca los batch hasta 4 niveles por debajo de la carpeta padre de los scripts (o de -Carpeta). Los nombres de abajo
# usan '/' para que Get-Ruta los parta igual en Windows y en Linux.
$Pruebas['m123 (a) un batch a 1 nivel y otro a 3 salen los dos, en orden alfabetico; con -Panel, panel-datos.js lleva los dos y la carpeta del hondo es su ruta entera'] = {
  $E = Nuevo-Escenario 'm123-a'
  $alto = Get-Ruta $E.Raiz 'batch-alto'
  $hondo = Get-Ruta $E.Raiz 'grupo/sub/batch-hondo'
  [void](Nuevo-Batch $E 'batch-alto' (Estado-Base 'batch-alto' $alto))
  # migrado vacio en su estado.json: el panel cae a la carpeta que encontro el script
  $bh = Nuevo-Batch $E 'grupo/sub/batch-hondo' (Estado-Base 'batch-hondo' $hondo @{ migrado = '' }) @{} 'migracion-batch-hondo'
  $r = Donde $E
  Igual 'sale con 0' 0 $r.Codigo
  $bl = Bloques $r.Salida
  Igual 'salen los dos bloques, por orden alfabetico' 'batch-alto|batch-hondo' (@($bl.Keys) -join '|')
  if ($bl.Contains('batch-hondo')) { Comprueba 'el hondo dice terminado' ((Campo-De $bl['batch-hondo'] 'Punto').Texto -match 'terminado') (Cola $r.Salida) }
  $r2 = Donde $E @('-Panel')
  Igual 'con -Panel tambien sale con 0' 0 $r2.Codigo
  $d = Panel-Datos $E
  Comprueba 'panel-datos.js se lee' ($null -ne $d) (Cola $r2.Salida)
  if ($null -eq $d) { return }
  Igual 'panel-datos.js lleva los dos batch, por orden alfabetico' 'batch-alto|batch-hondo' ((@($d.batches | ForEach-Object { $_.nombre })) -join '|')
  $h = Panel-De $d 'batch-hondo'
  if ($null -eq $h) { Comprueba 'el hondo esta en el panel' $false; return }
  Igual 'hondo : migrado (la carpeta que encontro el script) es su ruta entera' $hondo $h.migrado
  Igual 'hondo : datos es su carpeta migracion-*' ([System.IO.Path]::GetFullPath($bh.Salida)) $h.datos
  Igual 'alto : migrado' $alto (Panel-De $d 'batch-alto').migrado
}

$Pruebas['m123 (b) no salen los de 5 niveles, los -rescate, -prueba-local y -antes, los de target, node_modules, ocultas, los dentro de un repo que no es batch ni los de la carpeta de los scripts'] = {
  $E = Nuevo-Escenario 'm123-b'
  $raiz = $E.Raiz
  $malo = { param($Nombre) Estado-Base $Nombre (Join-Path $raiz $Nombre) }
  # los que si salen: uno a 1 nivel y otro justo a 4
  [void](Nuevo-Batch $E 'batch-alto' (Estado-Base 'batch-alto' (Join-Path $raiz 'batch-alto')))
  [void](Nuevo-Batch $E 'g1/g2/g3/batch-cuatro' (Estado-Base 'batch-cuatro' (Get-Ruta $raiz 'g1/g2/g3/batch-cuatro')) @{} 'migracion-batch-cuatro')
  # a 5 niveles
  [void](Nuevo-Batch $E 'g1/g2/g3/g4/batch-cinco' (Estado-Base 'batch-cinco' (Get-Ruta $raiz 'g1/g2/g3/g4/batch-cinco')) @{} 'migracion-batch-cinco')
  # carpetas con un batch de mentira dentro: solo su migracion-x\datos\estado.json
  foreach ($n in @('batch-alto-rescate', 'batch-alto-prueba-local', 'batch-alto-antes')) { Escribe-Json $raiz ($n + '/migracion-x/datos/estado.json') (& $malo $n) }
  Escribe-Json $raiz 'target/migracion-t/datos/estado.json' (& $malo 'target')
  Escribe-Json $raiz 'grupo-t/target/batch-en-target/migracion-t/datos/estado.json' (& $malo 'batch-en-target')
  Escribe-Json $raiz 'node_modules/batch-en-modules/migracion-n/datos/estado.json' (& $malo 'batch-en-modules')
  Escribe-Json $raiz '.oculta/batch-oculto/migracion-o/datos/estado.json' (& $malo 'batch-oculto')
  # un repo git que no es un batch: lo de dentro no se mira
  Escribe $raiz 'repo-suelto/leeme.txt' 'un repo normal'
  Inicia-Repo (Join-Path $raiz 'repo-suelto')
  [void](Nuevo-Batch $E 'repo-suelto/sub/batch-dentro' (Estado-Base 'batch-dentro' (Get-Ruta $raiz 'repo-suelto/sub/batch-dentro')) @{} 'migracion-batch-dentro')
  # la carpeta de los scripts
  Escribe-Json $E.Scripts 'migracion-s/datos/estado.json' (& $malo 'java-scripts')
  $r = Donde $E
  Igual 'sale con 0' 0 $r.Codigo
  Igual 'solo salen los dos que estan bien' 'batch-alto|batch-cuatro' (@((Bloques $r.Salida).Keys) -join '|')
  $r2 = Donde $E @('-Panel')
  Igual 'con -Panel sale con 0' 0 $r2.Codigo
  Igual 'con -Panel, el panel lleva esos dos y no mas' 'batch-alto|batch-cuatro' ((@((Panel-Datos $E).batches | ForEach-Object { $_.nombre })) -join '|')
}

$Pruebas['m123 (c) con -Carpeta <grupo> sale el hondo (a 2 niveles de <grupo>) y no los de fuera'] = {
  $E = Nuevo-Escenario 'm123-c'
  $hondo = Get-Ruta $E.Raiz 'grupo/sub/batch-hondo'
  [void](Nuevo-Batch $E 'grupo/sub/batch-hondo' (Estado-Base 'batch-hondo' $hondo) @{} 'migracion-batch-hondo')
  [void](Nuevo-Batch $E 'batch-alto' (Estado-Base 'batch-alto' (Join-Path $E.Raiz 'batch-alto')))
  $r = Donde $E @('-Carpeta', (Join-Path $E.Raiz 'grupo'))
  Igual 'sale con 0' 0 $r.Codigo
  Igual 'solo el hondo' 'batch-hondo' (@((Bloques $r.Salida).Keys) -join '|')
  $r0 = Donde $E
  Igual 'y sin -Carpeta salen los dos' 'batch-alto|batch-hondo' (@((Bloques $r0.Salida).Keys) -join '|')
}

$Pruebas['m123 (d) la lista va por Nombre (la hoja) y, con el mismo Nombre, por Carpeta; sin ningun batch dice hasta 4 niveles'] = {
  $E = Nuevo-Escenario 'm123-d'
  $raiz = $E.Raiz
  $s = [ordered]@{}
  foreach ($rel in @('batch-zeta', 'otro/batch-hondo', 'grupo/sub/batch-hondo', 'batch-alto')) {
    $nom = ($rel -split '/')[-1]
    $s[$rel] = [System.IO.Path]::GetFullPath((Nuevo-Batch $E $rel (Estado-Base $nom (Get-Ruta $raiz $rel)) @{} ('migracion-' + $nom)).Salida)
  }
  $r = Donde $E @('-Panel')
  Igual 'sale con 0' 0 $r.Codigo
  Igual 'los bloques, por Nombre (la hoja) y no por la ruta' 'batch-alto|batch-hondo|batch-hondo|batch-zeta' ((@([regex]::Matches($r.Salida, '(?m)^=== (.+) ===\s*$') | ForEach-Object { $_.Groups[1].Value })) -join '|')
  $d = Panel-Datos $E
  Comprueba 'panel-datos.js se lee' ($null -ne $d) (Cola $r.Salida)
  if ($null -ne $d) {
    Igual 'el panel, en el mismo orden y, con el mismo Nombre, por Carpeta' ((@($s['batch-alto'], $s['grupo/sub/batch-hondo'], $s['otro/batch-hondo'], $s['batch-zeta'])) -join '|') ((@($d.batches | ForEach-Object { $_.datos })) -join '|')
  }
  # sin ningun batch: dice hasta cuantos niveles mira y que carpetas salta
  $E0 = Nuevo-Escenario 'm123-d0'
  $r0 = Donde $E0
  Comprueba 'sin batch dice hasta 4 niveles' ($r0.Salida -match 'hasta 4 niveles') (Cola $r0.Salida)
  Comprueba 'y que salta -rescate, target y los repos git que no son un batch' ($r0.Salida -match '-rescate' -and $r0.Salida -match 'target' -and $r0.Salida -match 'git') (Cola $r0.Salida)
  Comprueba 'y sigue diciendo lo de siempre: no he encontrado ningun batch y -Migrado' ($r0.Salida -match 'No he encontrado ningun batch' -and $r0.Salida -match '-Migrado') (Cola $r0.Salida)
}

# ================================ LANZADOR ================================
Invoke-Banco $Pruebas $Script
