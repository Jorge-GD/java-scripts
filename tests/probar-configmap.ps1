<#
probar-configmap.ps1 - Banco de pruebas de configmap.ps1 (C9: el repo de configmap del batch migrado) y de las opciones -ConfigMap, -Inventario y
-ConfigMapReferencia de migracion.ps1. No necesita Copilot ni Maven: usa el Copilot de mentira tests/falsos/c9-copilot.ps1, que deja rastro de cada
llamada y de cada prompt y escribe lo que le dice el plan de cada prueba. Los repos son de juguete (en una carpeta de pruebas) con datos
inventados (acme-lote-precios, acme-lote-pedidos). Nunca llama al Copilot ni al Maven reales. Vale para Windows PowerShell 5.1 y para PowerShell 7.
Solo ASCII a proposito.

  .\tests\probar-configmap.ps1                     # todas las pruebas
  .\tests\probar-configmap.ps1 -Solo secretos      # las que llevan 'secretos' en el nombre
  .\tests\probar-configmap.ps1 -Dir D:\tmp\x -Conservar

Sale con 0 si todo pasa y con 1 si algo falla.
#>
param(
  [string]$Dir = '',
  [string]$Solo = '',
  [switch]$Conservar
)
$ErrorActionPreference = 'Stop'
$aqui = Split-Path -Parent $MyInvocation.MyCommand.Path
$raiz = Split-Path -Parent $aqui
$falsos = Join-Path $aqui 'falsos'
. (Join-Path $aqui 'comun-banco.ps1')
. (Join-Path $raiz 'comun.ps1')
. (Join-Path $raiz 'tareas.ps1')
. (Join-Path $raiz 'propiedades.ps1')
. (Join-Path $raiz 'configmap.ps1')
$Cfg.CopilotExe = Join-Path $falsos 'c9-copilot.ps1'
$Cfg.SegundosPorLlamada = 120

# ================================ UTILIDADES ================================
$i_ = [string][char]0xED   # la i con tilde de 'si'
$SecretoPre = 'c2VjcmV0bw=='
$SecretoPro = 'cHJvLXNlY3JldG8='
$Valores = @{
  pre = [ordered]@{
    'env.ruta-entrada' = '/data/pre/entrada'; 'env.lote-pedidos-endpoint' = 'https://pedidos.pre.acme.test/api'; 'env.cliente' = '<PENDIENTE>'
    'env.reintentos' = '5'; 'env.url-auth' = 'https://auth.pre.acme.test/token'
  }
  pro = [ordered]@{
    'env.ruta-entrada' = '/data/pro/entrada'; 'env.lote-pedidos-endpoint' = 'https://pedidos.acme.test/api'; 'env.cliente' = 'acme-pro'
    'env.reintentos' = '3'; 'env.url-auth' = 'https://auth.acme.test/token'
  }
  des = [ordered]@{
    'env.ruta-entrada' = '<PENDIENTE>'; 'env.lote-pedidos-endpoint' = '<PENDIENTE>'; 'env.cliente' = '<PENDIENTE>'
    'env.reintentos' = '<PENDIENTE>'; 'env.url-auth' = '<PENDIENTE>'
  }
}
$IdProps = 'configmap-plataforma-plataforma-ci-props-env'
$IdValues = 'configmap-plataforma-plataforma-cd-values-yaml'
$IdCdPre = 'configmap-plataforma-plataforma-cd-pre-cd-yml'
$IdCdPro = 'configmap-plataforma-plataforma-cd-pro-cd-yml'
$IdFlujo = 'configmap-plataforma-github-workflows-cd-yml'
$Plataforma = @('.plataforma/ci/props.env', '.plataforma/cd/values.yaml', '.plataforma/cd/pre/cd.yml', '.plataforma/cd/pro/cd.yml', '.github/workflows/cd.yml')

$YmlBase = @'
spring:
  application:
    name: lote-pedidos
lote:
  entrada: ${env.ruta-entrada}
  endpoint: ${env.lote-pedidos-endpoint}
  cliente: ${env.cliente:acme}
  reintentos: ${env.reintentos:3}
  local: ${lote.entrada}
rest:
  token:
    url: ${env.url-auth}
    clave: ${env.url-auth-clave}
'@

# El repo de configmap de referencia (con la forma del de verdad y datos inventados): 3 entornos de 4 ficheros, las carpetas de punto y dos ficheros sueltos.
function Ficheros-Referencia {
  $f = [ordered]@{}
  foreach ($e in @('des', 'pre', 'pro')) {
    $f["config/$e/variables"] = "pfx.variables.env.environment=$e`npfx.variables.env.sftp.enabled=true`npfx.variables.env.lote-precios-endpoint=https://precios.$e.acme.test/api`n"
    $f["config/$e/secretos"] = '"variable":"env.rest.token.pass","secreto":"lote-usuario","clave":"pass"' + "`n"
    $f["config/$e/montajes"] = '"name":"krb-conf","mountPath":"/etc/krb","configMap":{"name":"krb-conf"}' + "`n" + '"name":"keytab","mountPath":"/etc/keytab","secret":{"secretName":"lote-precios-keytab"}' + "`n"
    $f["config/$e/recursos"] = "pfx.variables.limits.cpu=500m`npfx.variables.limits.memory=1Gi`n"
  }
  $f['.plataforma/ci/props.env'] = "ANALISIS_CLAVE=`"acme-lote-precios`"`nESCANER_PROYECTO=`"acme-lote-precios`"`nJAVA_VERSION=`"17`"`n"
  $f['.plataforma/cd/values.yaml'] = "configMapType: file`napplicationName: cm-acme-lote-precios`n"
  $f['.plataforma/cd/pre/cd.yml'] = "- id_ci: 41721`n  ficheros_config:`n    - config/pre/variables`n    - config/pre/secretos`n"
  $f['.plataforma/cd/pro/cd.yml'] = "- id_ci: 41722`n  ficheros_config:`n    - config/pro/variables`n    - config/pro/secretos`n- id_ci: 41723`n  ficheros_config:`n    - config/pro/variables`n"
  $f['.github/workflows/cd.yml'] = "name: CD acme-lote-precios`non:`n  workflow_dispatch:`n    inputs:`n      version:`n        required: true`njobs:`n  cd:`n    uses: acme/plataforma-workflows/.github/workflows/cd.yml@v1`n    with:`n      environment: pre`n    secrets: inherit`n"
  $f['README.md'] = "# acme-cm-lote-precios`n`nConfigmap del batch PRECIOS (precios).`n"
  $f['docs/notas.txt'] = "Notas de Precios.`n"
  return $f
}

# Lo que escribe la IA cuando lo hace bien: el texto de referencia con precios cambiado por pedidos (y el id_ci de cada proyecto sin saber).
function Adapta([string]$Texto) { return $Texto.Replace('precios', 'pedidos').Replace('PRECIOS', 'PEDIDOS').Replace('Precios', 'Pedidos') }
function Adapta-Plataforma([string]$Rel, [string]$Texto) {
  $t = Adapta $Texto
  if ($Rel -like '*/cd.yml' -and $Rel -like '.plataforma/*') { $t = $t -replace 'id_ci: \d+', 'id_ci: <PENDIENTE: id_ci>' }
  return $t
}
function Ficheros-Entorno([string]$Env, $Ref, $Vals = $null, [string[]]$ExtraSecretas = @()) {
  if ($null -eq $Vals) { $Vals = $Valores[$Env] }
  $l = @($Vals.Keys | Where-Object { $ExtraSecretas -notcontains $_ } | ForEach-Object { "pfx.variables.$_=$($Vals[$_])" })
  $f = [ordered]@{}
  $f["config/$Env/variables"] = ($l -join "`n") + "`n"
  $s = '"variable":"env.url-auth-clave","secreto":"<PENDIENTE: nombre del Secret>","clave":"<PENDIENTE: clave del Secret>"' + "`n"
  foreach ($x in $ExtraSecretas) { $s += '"variable":"' + $x + '","secreto":"<PENDIENTE: nombre del Secret>","clave":"<PENDIENTE: clave del Secret>"' + "`n" }
  $f["config/$Env/secretos"] = $s
  $f["config/$Env/montajes"] = Adapta $Ref["config/$Env/montajes"]
  $f["config/$Env/recursos"] = Adapta $Ref["config/$Env/recursos"]
  return $f
}

# Un escenario: el batch de referencia, el migrado (con su yml), el repo de configmap de referencia y el inventario del original, bajo $Dir\<nombre>.
# Deja el entorno para las pruebas: datos, registros, el Copilot de mentira y sus carpetas de planes, llamadas y prompts.
function Nuevo-Escenario([string]$Nombre, [hashtable]$Op = @{}) {
  $r = Join-Path $Dir $Nombre
  if (Test-Path -LiteralPath $r) { Remove-Item -LiteralPath $r -Recurse -Force }
  $nr = 'acme-lote-precios'; if ($Op.R) { $nr = $Op.R }
  $nm = 'acme-lote-pedidos'; if ($Op.M) { $nm = $Op.M }
  $nc = 'acme-cm-lote-precios'; if ($Op.C) { $nc = $Op.C }
  $yml = $YmlBase; if ($Op.Yml) { $yml = $Op.Yml }
  $e = [pscustomobject]@{
    Raiz = $r; Plantilla = (Join-Path $r $nr); Migrado = (Join-Path $r $nm); Ref = (Join-Path $r $nc); Inv = (Join-Path $r ($nm + '-inventario'))
    Destino = (Join-Path $r 'acme-cm-lote-pedidos'); Planes = (Join-Path $r 'planes'); Prompts = (Join-Path $r 'prompts'); Llamadas = (Join-Path $r 'llamadas.txt')
    Datos = (Join-Path (Join-Path $r 'salida') 'datos'); Registros = (Join-Path (Join-Path $r 'salida') 'registros'); Home = (Join-Path $r 'home')
    Original = (Join-Path $r 'original')
  }
  foreach ($d in @($e.Plantilla, $e.Migrado, $e.Planes, $e.Prompts, $e.Datos, $e.Registros, $e.Home)) { [void](New-Item -ItemType Directory -Path $d -Force) }
  Escribe $e.Plantilla 'pom.xml' "<project><artifactId>$nr</artifactId></project>`n"
  Escribe $e.Migrado 'pom.xml' ("<project xmlns=`"http://maven.apache.org/POM/4.0.0`"><artifactId>$nm</artifactId><properties><java.version>21</java.version></properties></project>`n")
  Escribe $e.Migrado 'src/main/resources/application.yml' ($yml + "`n")
  $ref = Ficheros-Referencia
  foreach ($k in $ref.Keys) { Escribe $e.Ref $k $ref[$k] }
  Escribe $e.Inv 'PRE/app.properties' "ruta.entrada=/data/pre/entrada`nlote.pedidos.endpoint=https://pedidos.pre.acme.test/api`nurl.auth=https://auth.pre.acme.test/token`nurl.auth.clave=$SecretoPre`nmax.reintentos=5`n"
  Escribe $e.Inv 'PRE/vault' "x=SECRETO_VAULT`n"
  Escribe $e.Inv 'PRE/host' "servidor=HOST_NO_LEER`n"
  Escribe $e.Inv 'PRO/app.properties' "ruta.entrada=/data/pro/entrada`nlote.pedidos.endpoint=https://pedidos.acme.test/api`ncliente=acme-pro`nurl.auth=https://auth.acme.test/token`nurl.auth.clave=$SecretoPro`nmax.reintentos=3`n"
  Escribe $e.Inv 'PRO/vault.properties' "y=SECRETO_VAULT_PRO`n"
  Escribe $e.Inv 'group_vars/all.yml' "clave_x: SECRETO_GV`n"
  if ($Op.Git) { foreach ($d in @($e.Plantilla, $e.Migrado)) { Inicia-Repo $d } }
  $script:Datos = $e.Datos
  $script:Registros = $e.Registros
  $script:LegacyRoot = $e.Original
  $script:ModeloElegido = ''
  [Environment]::SetEnvironmentVariable('C9_PLANES', $e.Planes)
  [Environment]::SetEnvironmentVariable('C9_LLAMADAS', $e.Llamadas)
  [Environment]::SetEnvironmentVariable('C9_PROMPTS', $e.Prompts)
  return $e
}

# El plan del Copilot de mentira para la tarea $Id: ficheros (ruta -> texto), salida (el texto de .rescate/tareas/<id>.json) y si es el de la llamada con correccion.
function Plan($E, [string]$Id, $Ficheros = $null, [string]$Salida = $null, [bool]$Reintento = $false, [bool]$Falla = $false, [string]$CopiaPrompt = '') {
  $p = [ordered]@{}
  if ($null -ne $Ficheros) { $p['ficheros'] = $Ficheros }
  if ($CopiaPrompt) { $p['copiaPrompt'] = $CopiaPrompt }
  if ($Salida) { $p['salida'] = $Salida }
  if ($Falla) { $p['falla'] = $true }
  $n = $Id + '.json'
  if ($Reintento) { $n = $Id + '.reintento.json' }
  [System.IO.File]::WriteAllText((Join-Path $E.Planes $n), (ConvertTo-Json -InputObject $p -Depth 6))
}

function Salida-Variables($Lista) {
  return (ConvertTo-Json -InputObject @{ variables = @($Lista | ForEach-Object { [ordered]@{ variable = $_[0]; clave = $_[1]; secreto = [bool]$_[2]; porque = 'Por el nombre.' } }) } -Depth 5)
}

# Lo que contesta la IA a la tarea de variables: cada variable con su clave del inventario (o ninguna). El script no empareja nada por su cuenta.
$ParesBuenos = [ordered]@{
  'env.cliente' = 'cliente'; 'env.lote-pedidos-endpoint' = 'lote.pedidos.endpoint'; 'env.reintentos' = 'max.reintentos'
  'env.ruta-entrada' = 'ruta.entrada'; 'env.url-auth' = 'url.auth'; 'env.url-auth-clave' = 'url.auth.clave'
}
function Respuesta-Variables($Pares, [string[]]$Secretas = @()) {
  return (Salida-Variables @($Pares.Keys | ForEach-Object { , @($_, $Pares[$_], ($Secretas -contains $_)) }))
}

# Los planes de una pasada sin fallos: la IA empareja las seis variables del yml de siempre y escribe lo de siempre en cada tarea.
# Las variables de $Pendientes se quedan sin valor (<PENDIENTE>) en todos los entornos.
function Planes-Buenos($E, [string[]]$Pendientes = @()) {
  $ref = Ficheros-Referencia
  Plan $E 'configmap-variables-1' $null (Respuesta-Variables $ParesBuenos)
  foreach ($env in @('des', 'pre', 'pro')) {
    $v = [ordered]@{}
    foreach ($k in $Valores[$env].Keys) { $v[$k] = $Valores[$env][$k] }
    foreach ($k in $Pendientes) { $v[$k] = '<PENDIENTE>' }
    Plan $E "configmap-entorno-$env" (Ficheros-Entorno $env $ref $v)
  }
  $ids = @{ '.plataforma/ci/props.env' = $IdProps; '.plataforma/cd/values.yaml' = $IdValues; '.plataforma/cd/pre/cd.yml' = $IdCdPre; '.plataforma/cd/pro/cd.yml' = $IdCdPro; '.github/workflows/cd.yml' = $IdFlujo }
  foreach ($rel in $Plataforma) { Plan $E $ids[$rel] @{ $rel = (Adapta-Plataforma $rel $ref[$rel]) } }
}

# Una pasada de configmap.ps1 en este proceso. Devuelve el resultado de la fase (Codigo, Ruta...) y lo que sale por la consola.
function Corre($E, [string[]]$Comparar = @(), [string]$SinInventario = '') {
  $script:Datos = $E.Datos
  $script:Registros = $E.Registros
  $extra = @{}
  if ($SinInventario) { $extra['SinInventario'] = $SinInventario }
  $todo = @(Invoke-FaseConfigMap $E.Plantilla $E.Migrado $E.Ref $E.Inv $false $Comparar @extra *>&1)
  $res = @($todo | Where-Object { $_ -is [System.Management.Automation.PSCustomObject] })
  $txt = ((@($todo | Where-Object { $_ -isnot [System.Management.Automation.PSCustomObject] }) | ForEach-Object { "$_" }) -join "`n")
  return [pscustomobject]@{ R = $res[0]; Consola = $txt }
}

# Las llamadas que ha recibido el Copilot de mentira: id, reintento, flags y carpeta de trabajo.
function Llamadas-De($E) {
  if (-not (Test-Path -LiteralPath $E.Llamadas)) { return @() }
  return @([System.IO.File]::ReadAllLines($E.Llamadas) | Where-Object { $_ } | ForEach-Object {
      $c = $_.Split('|')
      [pscustomobject]@{ Id = $c[0]; Reintento = $c[1]; Flags = $c[2]; Carpeta = $c[3] }
    })
}
function Ids-De($E) { return (@(Llamadas-De $E | ForEach-Object { $_.Id }) -join ',') }
function Ids-Nuevos($E, [int]$Desde) { return ((@(Llamadas-De $E | ForEach-Object { $_.Id }) | Select-Object -Skip $Desde | Sort-Object) -join ',') }

function Lee-Json([string]$Ruta) {
  if (-not (Test-Path -LiteralPath $Ruta)) { return $null }
  return ([System.IO.File]::ReadAllText($Ruta) | ConvertFrom-Json)
}
function Tarea-Guardada($E, [string]$Id) { return (Lee-Json (Join-Path (Join-Path $E.Datos 'tareas') ($Id + '.json'))) }
function Lee-Destino($E, [string]$Rel) { return ([System.IO.File]::ReadAllText((Get-Ruta $E.Destino $Rel), (New-Object System.Text.UTF8Encoding($false)))) }
function Existe-Destino($E, [string]$Rel) { return (Test-Path -LiteralPath (Get-Ruta $E.Destino $Rel)) }
function Pendiente($E) { return (Lee-Destino $E 'PENDIENTE.md') }
function Prompt-De($E, [string]$Id, [int]$N = 1) { return [System.IO.File]::ReadAllText((Join-Path $E.Prompts "$Id-$N.md")) }

# La parte de PENDIENTE.md de una seccion (desde su titulo '## ...' hasta el siguiente).
function Seccion([string]$Texto, [string]$Titulo) {
  $m = [regex]::Match($Texto, '(?ms)^## ' + [regex]::Escape($Titulo) + '\s*$(.*?)(?=^## |\z)')
  return $m.Groups[1].Value
}

# Todos los ficheros de $Carpeta (menos .rescate), con su ruta relativa.
function Ficheros-De([string]$Carpeta) {
  if (-not (Test-Path -LiteralPath $Carpeta)) { return @() }
  return @(Get-ChildItem -LiteralPath $Carpeta -Recurse -File | Where-Object { $_.FullName -notmatch '[\\/]\.rescate[\\/]' })
}

# Cuantas veces sale $Valor en ficheros del repo nuevo, datos, registros, prompts y consola (ni un solo sitio).
function Sale-Valor($E, [string]$Valor, [string]$Consola) {
  $n = 0
  foreach ($c in @($E.Destino, $E.Datos, $E.Registros, $E.Prompts)) {
    if (-not (Test-Path -LiteralPath $c)) { continue }
    foreach ($f in @(Get-ChildItem -LiteralPath $c -Recurse -File)) {
      if ([System.IO.File]::ReadAllText($f.FullName).Contains($Valor)) { $n++ }
    }
  }
  if ($Consola.Contains($Valor)) { $n++ }
  return $n
}

# ================================ PRUEBAS ================================
$Pruebas = [ordered]@{}

# ---- (a) nombres ----
$Pruebas['c9 (a1) nombres: acme-lote-precios y acme-lote-pedidos dan precios y pedidos; acme-cm-lote-precios da acme-cm-lote-pedidos'] = {
  $p = Get-ParteDistintiva 'acme-lote-precios' 'acme-lote-pedidos'
  Igual 'la parte del batch de referencia' 'precios' $p.R
  Igual 'la del migrado' 'pedidos' $p.M
  Igual 'el repo nuevo' 'acme-cm-lote-pedidos' (Get-NombreConfigMap 'acme-cm-lote-precios' $p 'acme-lote-pedidos')
  $q = Get-ParteDistintiva 'lote_precios_diarios_acme' 'lote_pedidos_semanales_acme'
  Igual 'con varios trozos distintos y el mismo final: la de referencia' 'precios_diarios' $q.R
  Igual 'y la del migrado' 'pedidos_semanales' $q.M
  Comprueba 'nombres iguales: no hay parte distintiva' ($null -eq (Get-ParteDistintiva 'acme-lote' 'acme-lote'))
  Comprueba 'uno dentro del otro: tampoco' ($null -eq (Get-ParteDistintiva 'acme-lote' 'acme-lote-pedidos'))
}

$Pruebas['c9 (a2) nombres: si el de referencia no lleva la parte, se llama <migrado>-configmap'] = {
  $p = Get-ParteDistintiva 'acme-lote-precios' 'acme-lote-pedidos'
  Igual 'sin precios en el nombre' 'acme-lote-pedidos-configmap' (Get-NombreConfigMap 'acme-plataforma-config' $p 'acme-lote-pedidos')
}

$Pruebas['c9 (a3) nombres: las mayusculas se respetan dentro de un fichero (PRECIOS pasa a PEDIDOS, Precios a Pedidos)'] = {
  $p = Get-ParteDistintiva 'acme-lote-precios' 'acme-lote-pedidos'
  Igual 'minusculas, MAYUSCULAS y Capital' 'pedidos PEDIDOS Pedidos' (Convert-ParteConfigMap 'precios PRECIOS Precios' $p)
  $q = Get-ParteDistintiva 'lote_precios_diarios_acme' 'lote_pedidos_semanales_acme'
  Igual 'con varios trozos, con su separador' 'pedidos_semanales PEDIDOS_SEMANALES pedidos-semanales' (Convert-ParteConfigMap 'precios_diarios PRECIOS_DIARIOS precios-diarios' $q)
}

$Pruebas['c9 (a4) nombres: una parte de menos de 4 letras para con un mensaje claro y no crea nada'] = {
  $e = Nuevo-Escenario 'a4' @{ R = 'acme-lote-ab'; M = 'acme-lote-cd'; C = 'acme-cm-lote-ab' }
  $x = Corre $e
  Igual 'sale con 1' 1 $x.R.Codigo
  Comprueba 'el mensaje dice que cambiaria trozos de palabras' ($x.Consola -match 'menos de 4 letras' -and $x.Consola -match 'trozos de palabras') $x.Consola
  Comprueba 'no crea el repo nuevo' (-not (Test-Path -LiteralPath (Join-Path $e.Raiz 'acme-cm-lote-cd')))
  Igual 'ni llama a Copilot' 0 @(Llamadas-De $e).Count
}

# ---- (b) variables ----
$Pruebas['c9 (b1) variables: ${env.a} y ${env.b:x} salen, una resuelta dentro del yml no, y sale una por nombre con su fichero y su linea'] = {
  $e = Nuevo-Escenario 'b1' @{ Yml = "a:`n  x: `${env.a}`n  y: `${env.b:x}`n  z: `${a.x}`n  w: `${env.a}`n" }
  Escribe $e.Migrado 'src/main/resources/application-pro.properties' "otra=`${env.c}`n"
  $v = @(Get-VariablesConfigMap $e.Migrado)
  Igual 'los nombres, en orden' 'env.a,env.b,env.c' (($v | ForEach-Object { $_.variable }) -join ',')
  Igual 'env.a: el primer sitio' 'src/main/resources/application.yml:2' "$($v[0].fichero):$($v[0].linea)"
  Igual 'env.b: la linea 3' 3 $v[1].linea
  Igual 'env.c: su fichero' 'src/main/resources/application-pro.properties' $v[2].fichero
}

$Pruebas['c9 (b2) variables: todas van a la tarea de la IA (el script no empareja nada) y la pareja que contesta es la que da los valores'] = {
  $y = "a:`n  x: `${env.ruta-entrada}`n  y: `${env.lote-pedidos-endpoint}`n  z: `${env.url-auth-clave}`n"
  $e = Nuevo-Escenario 'b2' @{ Yml = $y }
  Planes-Buenos $e
  Plan $e 'configmap-variables-1' $null (Respuesta-Variables ([ordered]@{ 'env.lote-pedidos-endpoint' = 'lote.pedidos.endpoint'; 'env.ruta-entrada' = 'ruta.entrada'; 'env.url-auth-clave' = 'url.auth.clave' }))
  $x = Corre $e
  Igual 'sale con 0' 0 $x.R.Codigo
  Igual 'una sola llamada de variables, aunque el nombre case con una clave del inventario' 1 @(Llamadas-De $e | Where-Object { $_.Id -like 'configmap-variables-*' }).Count
  $t = Tarea-Guardada $e 'configmap-variables-1'
  Igual 'con las tres variables' 'env.lote-pedidos-endpoint,env.ruta-entrada,env.url-auth-clave' (@($t.entradas.variables) -join ',')
  Comprueba 'el valor de pre sale de la pareja de la IA' ((Prompt-De $e 'configmap-entorno-pre').Contains('- env.ruta-entrada = /data/pre/entrada'))
  $p = Pendiente $e
  Comprueba 'PENDIENTE.md dice que la pareja la puso la IA' ($p -match '(?m)^\| env\.ruta-entrada \|[^|]*`ruta\.entrada`[^|]*IA[^|]*\|') $p
  Comprueba 'y la de lote.pedidos.endpoint tambien' ($p -match '(?m)^\| env\.lote-pedidos-endpoint \|[^|]*`lote\.pedidos\.endpoint`[^|]*IA')
}

$Pruebas['c9 (b3) variables: van en tareas de 10 como mucho, con la lista cerrada de claves sin valores'] = {
  $y = (1..11 | ForEach-Object { 'v' + $_.ToString('00') + ': ${env.v' + $_.ToString('00') + '}' }) -join "`n"
  $e = Nuevo-Escenario 'b3' @{ Yml = $y }
  Plan $e 'configmap-variables-1' $null (Salida-Variables @(1..10 | ForEach-Object { , @(('env.v' + $_.ToString('00')), 'ninguna', $false) }))
  Plan $e 'configmap-variables-2' $null (Salida-Variables @(, @('env.v11', 'ninguna', $false)))
  [void](Corre $e)
  $t1 = Tarea-Guardada $e 'configmap-variables-1'
  $t2 = Tarea-Guardada $e 'configmap-variables-2'
  Igual 'la primera lleva 10' 10 @($t1.entradas.variables).Count
  Igual 'la segunda, 1' 1 @($t2.entradas.variables).Count
  Igual 'hay dos llamadas de variables' 2 @(Llamadas-De $e | Where-Object { $_.Id -like 'configmap-variables-*' }).Count
  $p = Prompt-De $e 'configmap-variables-1'
  Comprueba 'el prompt lleva las claves del inventario' ($p.Contains('ruta.entrada') -and $p.Contains('max.reintentos') -and $p.Contains('url.auth.clave'))
  Comprueba 'y ningun valor del inventario' (-not $p.Contains('/data/pre/entrada') -and -not $p.Contains($SecretoPre) -and -not $p.Contains('acme-pro'))
  Comprueba 'lleva la linea del yml de la variable' ($p -match 'v03: \$\{env\.v03\}')
  Comprueba 'y el trabajo se hace en el repo nuevo, con el migrado a la vista' ((@(Llamadas-De $e)[0]).Carpeta -eq $e.Destino -and (@(Llamadas-De $e)[0]).Flags.Contains('--add-dir=' + $e.Migrado))
}

$Pruebas['c9 (b4) variables: una respuesta con una clave que no esta en la lista se reintenta con el motivo; la buena se usa'] = {
  $e = Nuevo-Escenario 'b4'
  Planes-Buenos $e
  $mal = [ordered]@{}
  foreach ($k in $ParesBuenos.Keys) { $mal[$k] = $ParesBuenos[$k] }
  $mal['env.reintentos'] = 'no.existe'
  Plan $e 'configmap-variables-1' $null (Respuesta-Variables $mal)
  Plan $e 'configmap-variables-1' $null (Respuesta-Variables $ParesBuenos) $true
  [void](Corre $e)
  $l = @(Llamadas-De $e | Where-Object { $_.Id -eq 'configmap-variables-1' })
  Igual 'dos llamadas, la segunda con correccion' '0,1' (($l | ForEach-Object { $_.Reintento }) -join ',')
  $p2 = Prompt-De $e 'configmap-variables-1' 2
  Comprueba 'el segundo prompt lleva el motivo con la clave mala' ($p2.Contains('no.existe'))
  Igual 'la tarea queda hecha' 'hecha' (Tarea-Guardada $e 'configmap-variables-1').estado
  Comprueba 'el prompt de pre ya lleva el valor de max.reintentos para env.reintentos' ((Prompt-De $e 'configmap-entorno-pre').Contains('- env.reintentos = 5'))
}

$Pruebas['c9 (b5) variables: una respuesta a la que falta una variable, o con una que no se pidio, tambien se reintenta; dos fallos la dejan atascada y las variables quedan sin pareja'] = {
  $e = Nuevo-Escenario 'b5'
  Planes-Buenos $e @('env.reintentos')
  $falta = [ordered]@{}
  foreach ($k in $ParesBuenos.Keys) { if ($k -ne 'env.reintentos') { $falta[$k] = $ParesBuenos[$k] } }
  $falta['env.otra'] = 'max.reintentos'
  Plan $e 'configmap-variables-1' $null (Respuesta-Variables $falta)
  [void](Corre $e)
  $t = Tarea-Guardada $e 'configmap-variables-1'
  Igual 'queda atascada' 'atascada' $t.estado
  Comprueba 'el motivo nombra la variable que faltaba' ($t.motivo.Contains('env.reintentos')) $t.motivo
  Comprueba 'y la que no se pidio' ($t.motivo.Contains('env.otra')) $t.motivo
  Comprueba 'PENDIENTE.md la cuenta entre las atascadas' ((Seccion (Pendiente $e) 'Tareas atascadas').Contains('configmap-variables-1'))
  Comprueba 'sin pareja, todas las variables salen pendientes (menos la secreta)' ((Prompt-De $e 'configmap-entorno-pre').Contains('- env.ruta-entrada = <PENDIENTE>') -and (Prompt-De $e 'configmap-entorno-pre').Contains('- env.url-auth-clave (secreto, sin valor)'))
}

# ---- (c) entornos ----
$Pruebas['c9 (c1) entornos: el valor de PRE va a la tabla de pre y el de PRO a la de pro; un entorno sin inventario sale todo pendiente'] = {
  $e = Nuevo-Escenario 'c1'
  Planes-Buenos $e
  [void](Corre $e)
  $pre = Prompt-De $e 'configmap-entorno-pre'
  $pro = Prompt-De $e 'configmap-entorno-pro'
  $des = Prompt-De $e 'configmap-entorno-des'
  Comprueba 'pre: su ruta de entrada' ($pre.Contains('- env.ruta-entrada = /data/pre/entrada') -and -not $pre.Contains('/data/pro/'))
  Comprueba 'pro: la suya' ($pro.Contains('- env.ruta-entrada = /data/pro/entrada') -and -not $pro.Contains('/data/pre/'))
  Comprueba 'pre no tiene cliente: pendiente; pro lo tiene' ($pre.Contains('- env.cliente = <PENDIENTE>') -and $pro.Contains('- env.cliente = acme-pro'))
  Comprueba 'des no tiene inventario: todo pendiente' ($des.Contains('- env.ruta-entrada = <PENDIENTE>') -and $des.Contains('- env.cliente = <PENDIENTE>') -and -not $des.Contains('/data/') -and -not $des.Contains('acme-pro'))
  Comprueba 'la secreta va sin valor, en los tres' ($pre.Contains('- env.url-auth-clave (secreto, sin valor)') -and $pro.Contains('- env.url-auth-clave (secreto, sin valor)') -and $des.Contains('- env.url-auth-clave (secreto, sin valor)'))
  Comprueba 'el valor de pre esta en su variables y el de pro en el suyo' ((Lee-Destino $e 'config/pre/variables').Contains('pfx.variables.env.ruta-entrada=/data/pre/entrada') -and (Lee-Destino $e 'config/pro/variables').Contains('pfx.variables.env.ruta-entrada=/data/pro/entrada'))
  Comprueba 'des tambien tiene sus cuatro ficheros' (@('variables', 'secretos', 'montajes', 'recursos' | Where-Object { Existe-Destino $e "config/des/$_" }).Count -eq 4)
  Comprueba 'la consola no se queda en blanco: dice donde ha quedado' ((Corre $e).Consola.Contains($e.Destino))
}

$Pruebas['c9 (c2) entornos: PENDIENTE.md lleva una tabla por entorno con de donde sale cada variable y su estado'] = {
  $e = Nuevo-Escenario 'c2'
  Planes-Buenos $e
  [void](Corre $e)
  $p = Pendiente $e
  $pre = Seccion $p 'Entorno PRE'
  Comprueba 'hay seccion de PRE, de PRO y de DES' ((Seccion $p 'Entorno PRO') -and (Seccion $p 'Entorno DES') -and $pre)
  Comprueba 'una variable con valor, emparejada por la IA: valor puesto' ($pre -match '(?m)^\| env\.ruta-entrada \|[^|]*`ruta\.entrada`[^|]*IA[^|]*\| valor puesto \|') $pre
  Comprueba 'la secreta: hay que pedir el Secret' ($pre -match '(?m)^\| env\.url-auth-clave \|[^|]*\| secreto: hay que pedir el Secret \|') $pre
  Comprueba 'la que el inventario de pre no tiene: pendiente' ($pre -match '(?m)^\| env\.cliente \|[^|]*\| pendiente \|') $pre
  Comprueba 'en DES, todo pendiente (menos la secreta)' ((Seccion $p 'Entorno DES') -match '(?m)^\| env\.ruta-entrada \|[^|]*\| pendiente \|')
  Comprueba 'las diferencias entre entornos dicen que PRE no tiene cliente y PRO si' ((Seccion $p 'Diferencias entre entornos').Contains('PRE no tiene `cliente`; PRO s' + $i_)) (Seccion $p 'Diferencias entre entornos')
  $j = Lee-Json (Join-Path $e.Datos 'configmap.json')
  Comprueba 'datos/configmap.json lleva lo mismo y el hash de cada fichero' ($null -ne $j -and @($j.ficheros).Count -gt 10 -and (@($j.ficheros)[0].hash -match '^[0-9a-f]{64}$')) 'sin configmap.json'
}

# ---- (d) secretos ----
$Pruebas['c9 (d1) secretos: una IA que copia en un fichero todo lo que ve no saca ni el valor del inventario ni el del vault: ninguno llega a un prompt y la guarda (c) no encuentra nada'] = {
  $e = Nuevo-Escenario 'd1'
  Planes-Buenos $e
  Plan $e 'configmap-entorno-pre' (Ficheros-Entorno 'pre' (Ficheros-Referencia) $Valores['pre']) $null $false $false 'config/pre/lo-que-vi'
  $x = Corre $e
  Comprueba 'el fichero con el prompt entero de pre esta (la guarda lo ha mirado y lo ha dejado)' (Existe-Destino $e 'config/pre/lo-que-vi')
  Comprueba 'y es el prompt de verdad: lleva la tabla con los valores no secretos' ((Lee-Destino $e 'config/pre/lo-que-vi').Contains('- env.ruta-entrada = /data/pre/entrada'))
  Igual 'pre queda hecha' 'hecha' (Tarea-Guardada $e 'configmap-entorno-pre').estado
  foreach ($v in @($SecretoPre, $SecretoPro, 'SECRETO_VAULT', 'SECRETO_VAULT_PRO', 'SECRETO_GV', 'HOST_NO_LEER')) { Igual "el valor $v no sale en ningun sitio" 0 (Sale-Valor $e $v $x.Consola) }
  Comprueba 'el prompt de pre no tiene ni el secreto de pro, ni vault' (-not (Prompt-De $e 'configmap-entorno-pre').Contains('SECRETO'))
  Comprueba 'la lista de claves del prompt de variables no lleva las de vault.properties' ((Prompt-De $e 'configmap-variables-1') -notmatch '(?m)^- y\s*$')
  Comprueba 'sigue habiendo valores no secretos de pre' ((Lee-Destino $e 'config/pre/variables').Contains('/data/pre/entrada'))
  Comprueba 'la variable de la clave es secreta por el nombre, y la linea de secretos la nombra sin valor' ((Lee-Destino $e 'config/pre/secretos').Contains('"variable":"env.url-auth-clave"'))
}

$Pruebas['c9 (d2) secretos: la IA marca como secreta una variable que no lo parece: no sale su valor en el prompt y la tarea la pide como secreto'] = {
  $e = Nuevo-Escenario 'd2'
  Planes-Buenos $e
  Plan $e 'configmap-variables-1' $null (Respuesta-Variables $ParesBuenos @('env.reintentos'))
  foreach ($env in @('des', 'pre', 'pro')) { Plan $e "configmap-entorno-$env" (Ficheros-Entorno $env (Ficheros-Referencia) $Valores[$env] @('env.reintentos')) }
  $x = Corre $e
  $pre = Prompt-De $e 'configmap-entorno-pre'
  Comprueba 'el prompt dice que env.reintentos es secreta y no lleva su valor' ($pre.Contains('- env.reintentos (secreto, sin valor)') -and -not $pre.Contains('- env.reintentos = 5')) $pre
  Igual 'pre queda hecha: la secreta sale, sin valor, en secretos' 'hecha' (Tarea-Guardada $e 'configmap-entorno-pre').estado
  Comprueba 'la tabla de PRE dice que hay que pedir el Secret' ((Seccion (Pendiente $e) 'Entorno PRE') -match '(?m)^\| env\.reintentos \|[^|]*\| secreto: hay que pedir el Secret \|')
  Igual 'el valor 5 de la IA no sale como valor en variables' 0 @(Ficheros-De $e.Destino | Where-Object { $_.Name -eq 'variables' -and [System.IO.File]::ReadAllText($_.FullName) -match 'reintentos=' }).Count
}

$Pruebas['c9 (d3) secretos: si el falso escribe el valor del secreto en variables, la tarea es invalida y el fichero se borra; la segunda vez queda atascada y el valor tampoco queda'] = {
  $e = Nuevo-Escenario 'd3'
  Planes-Buenos $e
  $v = [ordered]@{}
  foreach ($k in $Valores['pre'].Keys) { $v[$k] = $Valores['pre'][$k] }
  $v['env.url-auth-clave'] = $SecretoPre
  Plan $e 'configmap-entorno-pre' (Ficheros-Entorno 'pre' (Ficheros-Referencia) $v)
  $x = Corre $e
  $t = Tarea-Guardada $e 'configmap-entorno-pre'
  Igual 'queda atascada' 'atascada' $t.estado
  Igual 'con dos llamadas' 2 @(Llamadas-De $e | Where-Object { $_.Id -eq 'configmap-entorno-pre' }).Count
  Comprueba 'el fichero con el valor se ha borrado' (-not (Existe-Destino $e 'config/pre/variables'))
  Comprueba 'el motivo habla del fichero y no lleva el valor' ($t.motivo.Contains('config/pre/variables') -and -not $t.motivo.Contains($SecretoPre)) $t.motivo
  Igual 'el valor no sale en ningun sitio (ni en los registros ni en la consola)' 0 (Sale-Valor $e $SecretoPre $x.Consola)
  Comprueba 'PENDIENTE.md dice que esta atascada' ((Seccion (Pendiente $e) 'Tareas atascadas').Contains('configmap-entorno-pre'))
  Comprueba 'las demas tareas siguen: pro esta hecha' ((Tarea-Guardada $e 'configmap-entorno-pro').estado -eq 'hecha')
}

$Pruebas['c9 (d4) secretos: si lo escribe solo la primera vez, la segunda (con el motivo) vale y no queda el valor'] = {
  $e = Nuevo-Escenario 'd4'
  Planes-Buenos $e
  $v = [ordered]@{}
  foreach ($k in $Valores['pro'].Keys) { $v[$k] = $Valores['pro'][$k] }
  $v['env.url-auth-clave'] = $SecretoPro
  Plan $e 'configmap-entorno-pro' (Ficheros-Entorno 'pro' (Ficheros-Referencia) $v)
  Plan $e 'configmap-entorno-pro' (Ficheros-Entorno 'pro' (Ficheros-Referencia)) $null $true
  $x = Corre $e
  Igual 'hecha' 'hecha' (Tarea-Guardada $e 'configmap-entorno-pro').estado
  Comprueba 'el segundo prompt lleva el motivo con el fichero' ((Prompt-De $e 'configmap-entorno-pro' 2).Contains('config/pro/variables'))
  Igual 'el valor no sale en ningun sitio' 0 (Sale-Valor $e $SecretoPro $x.Consola)
}

# ---- (e) cobertura ----
$Pruebas['c9 (e1) cobertura: una variable no secreta que el falso se deja en pre hace la tarea invalida y el motivo la nombra; una secreta que sale con valor tambien'] = {
  $e = Nuevo-Escenario 'e1'
  Planes-Buenos $e
  $v = [ordered]@{}
  foreach ($k in $Valores['pre'].Keys) { if ($k -ne 'env.lote-pedidos-endpoint') { $v[$k] = $Valores['pre'][$k] } }
  Plan $e 'configmap-entorno-pre' (Ficheros-Entorno 'pre' (Ficheros-Referencia) $v)
  $f = Ficheros-Entorno 'pro' (Ficheros-Referencia)
  $f['config/pro/variables'] += "pfx.variables.env.url-auth-clave=algo-que-no-es-un-valor-del-inventario`n"
  Plan $e 'configmap-entorno-pro' $f
  [void](Corre $e)
  $t = Tarea-Guardada $e 'configmap-entorno-pre'
  Igual 'pre queda atascada' 'atascada' $t.estado
  Comprueba 'y el motivo nombra la variable que falta' ($t.motivo.Contains('env.lote-pedidos-endpoint')) $t.motivo
  $u = Tarea-Guardada $e 'configmap-entorno-pro'
  Igual 'pro (una secreta con valor) queda atascada' 'atascada' $u.estado
  Comprueba 'y el motivo nombra la secreta' ($u.motivo.Contains('env.url-auth-clave')) $u.motivo
}

$Pruebas['c9 (e2) cobertura: una variable con el valor de otro entorno, o un fichero que falta, hacen la tarea invalida'] = {
  $e = Nuevo-Escenario 'e2'
  Planes-Buenos $e
  $malo = Ficheros-Entorno 'pro' (Ficheros-Referencia) $Valores['pre']
  Plan $e 'configmap-entorno-pro' $malo
  Plan $e 'configmap-entorno-pro' (Ficheros-Entorno 'pro' (Ficheros-Referencia)) $null $true
  $sin = Ficheros-Entorno 'des' (Ficheros-Referencia)
  $sin.Remove('config/des/montajes')
  Plan $e 'configmap-entorno-des' $sin
  [void](Corre $e)
  Igual 'pro hecha a la segunda' '0,1' ((@(Llamadas-De $e | Where-Object { $_.Id -eq 'configmap-entorno-pro' }) | ForEach-Object { $_.Reintento }) -join ',')
  Comprueba 'el motivo de pro nombra la variable con el valor de otro entorno' ((Prompt-De $e 'configmap-entorno-pro' 2).Contains('env.ruta-entrada'))
  Comprueba 'des: el motivo nombra el fichero que falta' ((Tarea-Guardada $e 'configmap-entorno-des').motivo.Contains('montajes') -or (Prompt-De $e 'configmap-entorno-des' 2).Contains('montajes'))
}

# ---- (f) plataforma ----
$Pruebas['c9 (f1) plataforma: R* que queda en un fichero, un yml sin una clave de primer nivel o con un elemento sin una clave hacen la tarea invalida; un .env no se mira como yml'] = {
  $e = Nuevo-Escenario 'f1'
  Planes-Buenos $e
  $ref = Ficheros-Referencia
  Plan $e $IdProps @{ '.plataforma/ci/props.env' = $ref['.plataforma/ci/props.env'] }
  Plan $e $IdValues @{ '.plataforma/cd/values.yaml' = "configMapType: file`n" }
  Plan $e $IdCdPro @{ '.plataforma/cd/pro/cd.yml' = "- id_ci: <PENDIENTE: id_ci>`n  ficheros_config:`n    - config/pro/variables`n- id_ci: <PENDIENTE: id_ci>`n" }
  Plan $e $IdCdPre @{ '.plataforma/cd/pre/cd.yml' = "- id_ci: <PENDIENTE: id_ci>`n  ficheros_config:`n    - config/pre/variables`n- id_ci: <PENDIENTE: id_ci>`n  ficheros_config:`n    - config/pre/variables`n    - config/pre/secretos`n" }
  Plan $e $IdFlujo @{ '.github/workflows/cd.yml' = "no es un yml: y da igual`n" }
  foreach ($par in @(@($IdProps, '.plataforma/ci/props.env'), @($IdValues, '.plataforma/cd/values.yaml'), @($IdCdPro, '.plataforma/cd/pro/cd.yml'))) {
    Plan $e $par[0] @{ $par[1] = (Adapta-Plataforma $par[1] $ref[$par[1]]) } $null $true
  }
  [void](Corre $e)
  $n = @{}
  foreach ($l in @(Llamadas-De $e)) { $n[$l.Id] = 1 + [int]$n[$l.Id] }
  Igual 'props.env con precios: dos llamadas' 2 $n[$IdProps]
  Comprueba 'su motivo dice que queda precios' ((Prompt-De $e $IdProps 2) -match 'precios')
  Igual 'values.yaml sin applicationName: dos llamadas' 2 $n[$IdValues]
  Comprueba 'su motivo nombra la clave' ((Prompt-De $e $IdValues 2).Contains('applicationName'))
  Igual 'pro/cd.yml con un elemento sin ficheros_config: dos llamadas' 2 $n[$IdCdPro]
  Comprueba 'su motivo nombra la clave del elemento' ((Prompt-De $e $IdCdPro 2).Contains('ficheros_config'))
  Igual 'pre/cd.yml con dos elementos (el de referencia lleva uno): vale a la primera' 1 $n[$IdCdPre]
  Igual 'el workflow que no es yml valido pero lo mira como yml: dos llamadas' 2 $n[$IdFlujo]
}

$Pruebas['c9 (f2) plataforma: un .env no pasa la comprobacion de yml aunque no tenga las claves de la referencia; un fichero vacio es invalido'] = {
  $e = Nuevo-Escenario 'f2'
  Planes-Buenos $e
  Plan $e $IdProps @{ '.plataforma/ci/props.env' = "OTRA=`"cosa`"`n" }
  Plan $e $IdValues @{ '.plataforma/cd/values.yaml' = '' }
  [void](Corre $e)
  Igual 'props.env: una sola llamada, aunque no tenga las claves de la referencia' 1 @(Llamadas-De $e | Where-Object { $_.Id -eq $IdProps }).Count
  Igual 'values.yaml vacio: dos llamadas y atascada' 'atascada' (Tarea-Guardada $e $IdValues).estado
  Igual 'sus dos llamadas' 2 @(Llamadas-De $e | Where-Object { $_.Id -eq $IdValues }).Count
  Comprueba 'los config/<entorno>/ (que tampoco son yml) pasan a la primera: una llamada por entorno' (@(Llamadas-De $e | Where-Object { $_.Id -like 'configmap-entorno-*' }).Count -eq 3)
}

$Pruebas['c9 (f3) plataforma: los <PENDIENTE: ...> llegan a PENDIENTE.md con fichero:linea; el prompt lleva la referencia con precios ya cambiado'] = {
  $e = Nuevo-Escenario 'f3'
  Planes-Buenos $e
  [void](Corre $e)
  $s = Seccion (Pendiente $e) 'Pendientes en los ficheros'
  Comprueba 'el id_ci de pre, con su fichero y su linea' ($s -match '\.plataforma/cd/pre/cd\.yml:1\b[^\n]*<PENDIENTE: id_ci>') $s
  Comprueba 'los dos de pro, en sus lineas' ($s -match '\.plataforma/cd/pro/cd\.yml:1\b' -and $s -match '\.plataforma/cd/pro/cd\.yml:5\b') $s
  Comprueba 'un valor pendiente de variables, tambien' ($s -match 'config/des/variables:1\b[^\n]*<PENDIENTE>') $s
  $p = Prompt-De $e $IdProps
  Comprueba 'el prompt lleva el texto de referencia ya con pedidos' ($p.Contains('ANALISIS_CLAVE="acme-lote-pedidos"') -and -not ($p -match 'precios'))
  Comprueba 'y el pom del migrado (lo lee de su carpeta)' ($p.Contains($e.Migrado))
  Comprueba 'ningun fichero del repo nuevo lleva precios, con ninguna forma' (@(Ficheros-De $e.Destino | Where-Object { [System.IO.File]::ReadAllText($_.FullName) -match '(?i)precios' }).Count -eq 0)
  Comprueba 'los ficheros sueltos se copian sin IA y con el cambio de nombre' ((Lee-Destino $e 'README.md').Contains('PEDIDOS') -and (Lee-Destino $e 'README.md').Contains('acme-cm-lote-pedidos') -and (Lee-Destino $e 'docs/notas.txt').Contains('Pedidos'))
  Comprueba 'y no hay llamada para ellos' (-not ((Ids-De $e) -match 'readme|notas'))
}

# ---- (g) revision ----
$Pruebas['c9 (g1) revision: un hallazgo con una cita que no sale se descarta y uno bueno llega a PENDIENTE.md'] = {
  $e = Nuevo-Escenario 'g1'
  Planes-Buenos $e
  $malo = [ordered]@{ fichero = 'config/pre/variables'; linea = 1; cita = 'una cita que no esta en ningun sitio'; problema = 'Problema inventado.' }
  $bueno = [ordered]@{ fichero = 'config/pre/variables'; linea = 2; cita = 'env.lote-pedidos-endpoint'; problema = 'El endpoint de pre apunta a otro entorno.' }
  Plan $e 'configmap-revision-pre' $null (ConvertTo-Json -InputObject @{ hallazgos = @($malo, $bueno) } -Depth 4)
  [void](Corre $e)
  Igual 'la revision de pre queda hecha' 'hecha' (Tarea-Guardada $e 'configmap-revision-pre').estado
  $p = Pendiente $e
  Comprueba 'el bueno sale con su fichero y su linea' ($p.Contains('config/pre/variables:2') -and $p.Contains('El endpoint de pre apunta a otro entorno.'))
  Comprueba 'el malo no sale' (-not $p.Contains('Problema inventado.'))
  Comprueba 'la revision va despues de las demas: es lo ultimo que se llama' ((@(Llamadas-De $e | ForEach-Object { $_.Id }) | Select-Object -Last 4 | Where-Object { $_ -like 'configmap-revision-*' }).Count -eq 4)
  Comprueba 'y la primera es la de variables' ((@(Llamadas-De $e)[0]).Id -eq 'configmap-variables-1')
  Comprueba 'el prompt de la revision lleva la tabla y la referencia' ((Prompt-De $e 'configmap-revision-pre').Contains('- env.cliente = <PENDIENTE>') -and (Prompt-De $e 'configmap-revision-pre').Contains('pfx.variables.limits.cpu'))
}

$Pruebas['c9 (g2) revision: una lectura que cambia un fichero lo deja deshecho y la tarea queda invalida (atascada tras el segundo intento)'] = {
  $e = Nuevo-Escenario 'g2'
  Planes-Buenos $e
  $antes = (Ficheros-Entorno 'pre' (Ficheros-Referencia))['config/pre/recursos']
  Plan $e 'configmap-revision-pre' @{ 'config/pre/recursos' = 'tocado por la revision'; 'config/pre/nuevo' = 'otro' } '{"hallazgos": []}'
  [void](Corre $e)
  Igual 'el fichero esta como estaba' $antes (Lee-Destino $e 'config/pre/recursos')
  Comprueba 'y el que creo ya no esta' (-not (Existe-Destino $e 'config/pre/nuevo'))
  Igual 'la tarea queda atascada' 'atascada' (Tarea-Guardada $e 'configmap-revision-pre').estado
  Comprueba 'con un motivo que dice que toco ficheros' ((Tarea-Guardada $e 'configmap-revision-pre').motivo -match 'toc')
  Comprueba 'PENDIENTE.md la lista' ((Seccion (Pendiente $e) 'Tareas atascadas').Contains('configmap-revision-pre'))
}

# ---- (h) relanzar ----
$Pruebas['c9 (h1) relanzar: sin cambios en las entradas no hay ni una llamada; un fichero cambiado a mano se conserva y se dice; un cambio en el inventario solo rehace lo suyo'] = {
  $e = Nuevo-Escenario 'h1'
  Planes-Buenos $e
  [void](Corre $e)
  $n = @(Llamadas-De $e).Count
  Comprueba 'la primera pasada llama' ($n -ge 13) "$n"
  $x = Corre $e
  Igual 'segunda pasada: ninguna llamada nueva' $n @(Llamadas-De $e).Count
  Igual 'sale con 0' 0 $x.R.Codigo
  Escribe $e.Destino 'config/pre/variables' "pfx.variables.env.a-mano=1`n"
  $x = Corre $e
  Igual 'con un fichero cambiado a mano: ninguna llamada' $n @(Llamadas-De $e).Count
  Igual 'el fichero sigue como lo dejo el usuario' "pfx.variables.env.a-mano=1`n" (Lee-Destino $e 'config/pre/variables')
  Comprueba 'la consola lo dice' ($x.Consola -match 'config/pre/variables' -and $x.Consola -match 'cambiado')
  Comprueba 'y PENDIENTE.md' ((Seccion (Pendiente $e) 'Ficheros que has cambiado').Contains('config/pre/variables'))
  Escribe $e.Inv 'PRO/app.properties' "ruta.entrada=/data/pro/nueva`nlote.pedidos.endpoint=https://pedidos.acme.test/api`ncliente=acme-pro`nurl.auth=https://auth.acme.test/token`nurl.auth.clave=$SecretoPro`nmax.reintentos=3`n"
  $v = [ordered]@{}
  foreach ($k in $Valores['pro'].Keys) { $v[$k] = $Valores['pro'][$k] }
  $v['env.ruta-entrada'] = '/data/pro/nueva'
  Plan $e 'configmap-entorno-pro' (Ficheros-Entorno 'pro' (Ficheros-Referencia) $v)
  $m = @(Llamadas-De $e).Count
  [void](Corre $e)
  Igual 'cambia el inventario de pro: solo se rehacen su entorno y su revision' 'configmap-entorno-pro,configmap-revision-pro' (Ids-Nuevos $e $m)
  Comprueba 'y el valor nuevo esta en su fichero' ((Lee-Destino $e 'config/pro/variables').Contains('/data/pro/nueva'))
  Igual 'lo que cambio el usuario sigue igual' "pfx.variables.env.a-mano=1`n" (Lee-Destino $e 'config/pre/variables')
  Remove-Item -LiteralPath (Get-Ruta $e.Destino '.plataforma/ci/props.env') -Force
  $m = @(Llamadas-De $e).Count
  [void](Corre $e)
  Igual 'un fichero que falta se escribe otra vez: su tarea y la revision de la plataforma' "configmap-plataforma-plataforma-ci-props-env,configmap-revision-plataforma" (Ids-Nuevos $e $m)
  Comprueba 'y esta' (Existe-Destino $e '.plataforma/ci/props.env')
}

$Pruebas['c9 (h5) relanzar: un fichero que el usuario ha cambiado no se rehace ni cuando cambian las entradas de su tarea'] = {
  $e = Nuevo-Escenario 'h5'
  Planes-Buenos $e
  [void](Corre $e)
  Escribe $e.Destino 'config/pre/variables' "pfx.variables.env.a-mano=1`n"
  Escribe $e.Inv 'PRE/app.properties' "ruta.entrada=/data/pre/nueva`nlote.pedidos.endpoint=https://pedidos.pre.acme.test/api`nurl.auth=https://auth.pre.acme.test/token`nurl.auth.clave=$SecretoPre`nmax.reintentos=5`n"
  $m = @(Llamadas-De $e).Count
  $x = Corre $e
  Igual 'cambia el inventario de pre pero el usuario cambio su fichero: ninguna llamada' '' (Ids-Nuevos $e $m)
  Igual 'el fichero sigue como lo dejo el usuario' "pfx.variables.env.a-mano=1`n" (Lee-Destino $e 'config/pre/variables')
  Comprueba 'y PENDIENTE.md lo dice' ((Seccion (Pendiente $e) 'Ficheros que has cambiado').Contains('config/pre/variables'))
}

$Pruebas['c9 (h2) relanzar: un fichero suelto que cambia el usuario se conserva y se dice; PENDIENTE.md se escribe siempre'] = {
  $e = Nuevo-Escenario 'h2'
  Planes-Buenos $e
  [void](Corre $e)
  Escribe $e.Destino 'README.md' "lo he escrito yo`n"
  Escribe $e.Destino 'PENDIENTE.md' "mis notas`n"
  Escribe $e.Ref 'docs/notas.txt' "Notas nuevas de Precios.`n"
  Escribe $e.Ref 'docs/otras.txt' "Otras de Precios.`n"
  $x = Corre $e
  Igual 'el README del usuario se conserva' "lo he escrito yo`n" (Lee-Destino $e 'README.md')
  Comprueba 'y se dice' ($x.Consola -match 'README\.md' -and (Seccion (Pendiente $e) 'Ficheros que has cambiado').Contains('README.md'))
  Igual 'el suelto que no ha tocado se escribe otra vez' "Notas nuevas de Pedidos.`n" (Lee-Destino $e 'docs/notas.txt')
  Igual 'y el nuevo tambien' "Otras de Pedidos.`n" (Lee-Destino $e 'docs/otras.txt')
  Comprueba 'PENDIENTE.md se escribe otra vez' ((Pendiente $e).StartsWith('# '))
}

$Pruebas['c9 (h3) relanzar: una carpeta que ya existe y no es del script para sin tocar nada'] = {
  $e = Nuevo-Escenario 'h3'
  Planes-Buenos $e
  Escribe $e.Destino 'mio.txt' "mio`n"
  $x = Corre $e
  Igual 'sale con 1' 1 $x.R.Codigo
  Comprueba ('dice "Ya existe <ruta>: mu' + [char]0xE9 + 'vela o b' + [char]0xF3 + 'rrala"') ($x.Consola.Contains('Ya existe ' + $e.Destino + ': mu' + [char]0xE9 + 'vela o b' + [char]0xF3 + 'rrala')) $x.Consola
  Igual 'no hay mas que su fichero' 'mio.txt' ((@(Get-ChildItem -LiteralPath $e.Destino -Force) | ForEach-Object { $_.Name }) -join ',')
  Igual 'ninguna llamada' 0 @(Llamadas-De $e).Count
  Comprueba 'ni datos/configmap.json' (-not (Test-Path -LiteralPath (Join-Path $e.Datos 'configmap.json')))
}

$Pruebas['c9 (h4) sin inventario valido o sin referencia: para con un mensaje y no crea nada'] = {
  $e = Nuevo-Escenario 'h4'
  $x = Corre ([pscustomobject]@{ Plantilla = $e.Plantilla; Migrado = $e.Migrado; Ref = $e.Ref; Inv = (Join-Path $e.Raiz 'no-existe'); Destino = $e.Destino; Datos = $e.Datos; Registros = $e.Registros })
  Igual 'inventario que no existe: sale con 1' 1 $x.R.Codigo
  Comprueba 'y no crea el repo' (-not (Test-Path -LiteralPath $e.Destino))
  $y = Corre ([pscustomobject]@{ Plantilla = $e.Plantilla; Migrado = $e.Migrado; Ref = $e.Inv; Inv = $e.Inv; Destino = $e.Destino; Datos = $e.Datos; Registros = $e.Registros })
  Igual 'una referencia sin config/: sale con 1' 1 $y.R.Codigo
  Comprueba 'y lo dice' ($y.Consola -match 'config') $y.Consola
}

# ---- (i) migracion.ps1 ----
# Un escenario de migracion.ps1: los repos con git, el original con una clase, y los ajustes de la carpeta de la prueba (Copilot, Maven y Java de mentira).
function Migra-Escenario([string]$Nombre) {
  $e = Nuevo-Escenario $Nombre @{ Git = $true }
  Escribe $e.Original 'pom.xml' "<project><artifactId>original</artifactId></project>`n"
  Escribe $e.Original 'src/main/java/com/acme/old/Clase1.java' "package com.acme.old;`n`npublic class Clase1 {`n}`n"
  Inicia-Repo $e.Original
  $aj = [ordered]@{ CopilotExe = (Join-Path $falsos 'c9-copilot.ps1'); MvnExe = (Join-Path $falsos 'mvn.ps1'); JavaExe = (Join-Path $falsos 'java.ps1'); SegundosPorLlamada = 60 }
  Escribe $e.Home 'ajustes.json' (ConvertTo-Json -InputObject $aj)
  Planes-Buenos $e
  return $e
}

# El estado.json de una pasada ya cerrada (a mano: lo minimo que lee migracion.ps1), con el commit del migrado como el del cierre.
function Estado-Cerrado($E) {
  $salida = Join-Path $E.Migrado 'migracion-acme-lote-pedidos'
  $head = (GitEn $E.Migrado @('rev-parse', 'HEAD'))
  [void](GitEn $E.Migrado @('worktree', 'add', '-q', '-b', 'rescate/main-20261121-0000', ($E.Migrado + '-rescate')))
  $s = [ordered]@{
    version = 1; batch = 'acme-lote-pedidos'; legacy = $E.Original; migrado = $E.Migrado; plantilla = $E.Plantilla; worktree = ($E.Migrado + '-rescate')
    rama = 'rescate/main-20261121-0000'; ramaOrigen = 'main'; javaLegacy = ''; lanzadores = ''; modelo = 'modelo-x'; aptitud = 'modelo-x'; respuesta = 'corregir'
    fase = 'hecha'; creado = '2026-11-21T10:00:00'; actualizado = '2026-11-21T10:00:00'; fin = '2026-11-21T10:30:00'; parada = $null; pruebaLocal = $null
    cierre = [ordered]@{ antes = $head; sha = $head; cuando = '2026-11-21T10:30:00'; juntada = $false; hecho = $true; deshacer = 'git reset'; avisos = @(); revisar = @() }
  }
  Escribe $salida 'datos/estado.json' (ConvertTo-Json -InputObject $s -Depth 6)
  return (Join-Path (Join-Path $salida 'datos') 'estado.json')
}

function Migra-C9($E, [string[]]$A, [string[]]$Entrada = @(''), [switch]$SinModelo) {
  $env:RESCATE_HOME = $E.Home
  $m = @('-Modelo', 'modelo-x')
  if ($SinModelo) { $m = @() }
  try { return (Lanzar (Join-Path $raiz 'migracion.ps1') (@('-Legacy', $E.Original, '-Migrado', $E.Migrado, '-Plantilla', $E.Plantilla) + $m + $A) '' $Entrada) }
  finally { $env:RESCATE_HOME = '' }
}
# Las carpetas de datos y registros de migracion.ps1 (dentro del migrado).
function Datos-Migra($E) { return (Join-Path (Join-Path $E.Migrado 'migracion-acme-lote-pedidos') 'datos') }

$Pruebas['c9 (i1) migracion.ps1 -ConfigMap: solo hace esta fase; pregunta la referencia la primera vez y la guarda en ajustes.json; el inventario va a estado.json'] = {
  $e = Migra-Escenario 'i1'
  $est = Estado-Cerrado $e
  $r = Migra-C9 $e @('-ConfigMap', '-Inventario', $e.Inv) @($e.Ref)
  Igual 'sale con 0' 0 $r.Codigo
  Comprueba 'deja el repo nuevo con su PENDIENTE.md' (Test-Path -LiteralPath (Get-Ruta $e.Destino 'PENDIENTE.md')) $r.Salida
  Comprueba 'la consola dice donde ha quedado y cuantos pendientes hay' ($r.Salida.Contains($e.Destino) -and $r.Salida -match 'pendientes') $r.Salida
  $aj = Lee-Json (Join-Path $e.Home 'ajustes.json')
  Igual 'ConfigMapReferencia queda en ajustes.json' $e.Ref "$($aj.ConfigMapReferencia)"
  $s = Lee-Json $est
  Igual 'Inventario queda en estado.json' $e.Inv "$($s.inventario)"
  Igual 'la fase de la pasada sigue siendo hecha' 'hecha' "$($s.fase)"
  Comprueba 'no ha hecho nada mas: ni lecturas de clases ni tareas de otras fases' (@(Get-ChildItem -LiteralPath (Join-Path (Split-Path $est -Parent) 'tareas') -File -ErrorAction SilentlyContinue | Where-Object { $_.Name -notlike 'configmap-*' }).Count -eq 0)
  Comprueba 'las llamadas son solo de configmap' (@(Llamadas-De $e | Where-Object { $_.Id -notlike 'configmap-*' }).Count -eq 0)
  $n = @(Llamadas-De $e).Count
  $r2 = Migra-C9 $e @('-ConfigMap')
  Igual 'sin -Inventario ni referencia: usa lo guardado, sale con 0' 0 $r2.Codigo
  Igual 'y sin cambios, ninguna llamada' $n @(Llamadas-De $e).Count
}

$Pruebas['c9 (i2) migracion.ps1 -ConfigMap: sin inventario (ni guardado) para con un mensaje; con -Cierre o con otro modo no se mezcla'] = {
  $e = Migra-Escenario 'i2'
  [void](Estado-Cerrado $e)
  $r = Migra-C9 $e @('-ConfigMap', '-ConfigMapReferencia', $e.Ref)
  Igual 'sin inventario: sale con 1' 1 $r.Codigo
  Comprueba 'y dice que falta -Inventario' ($r.Salida -match '-Inventario') $r.Salida
  Comprueba 'no crea el repo' (-not (Test-Path -LiteralPath $e.Destino))
  foreach ($f in @('-Cierre', '-SoloInforme', '-Si', '-Practicas', '-Reglas', '-RevisarTodo')) {
    $m = Migra-C9 $e @('-ConfigMap', '-Inventario', $e.Inv, '-ConfigMapReferencia', $e.Ref, $f)
    Comprueba "-ConfigMap con $f : sale con 1 y dice que solo hace esta fase" ($m.Codigo -eq 1 -and $m.Salida -match 'solo hace esta fase') "$($m.Codigo): $(Cola $m.Salida)"
  }
}

$Pruebas['c9 (i4) migracion.ps1 -Cierre: con las dos rutas hace el repo de configmap al final; sin -Inventario dice la linea y no lo hace'] = {
  $e = Migra-Escenario 'i4'
  [void](Estado-Cerrado $e)
  Escribe $e.Home 'ajustes.json' (ConvertTo-Json -InputObject ([ordered]@{ CopilotExe = (Join-Path $falsos 'c9-copilot.ps1'); MvnExe = (Join-Path $falsos 'mvn.ps1'); JavaExe = (Join-Path $falsos 'java.ps1'); SegundosPorLlamada = 60; ConfigMapReferencia = $e.Ref }))
  $r = Migra-C9 $e @('-Cierre')
  Igual 'sin -Inventario: sale con 0' 0 $r.Codigo
  Comprueba 'dice como pedir el repo de configmap' ($r.Salida.Contains('Para el repo de configmap: relanza con -ConfigMap -Inventario <carpeta del inventario del original>')) $r.Salida
  Comprueba 'y no lo crea' (-not (Test-Path -LiteralPath $e.Destino))
  $r2 = Migra-C9 $e @('-Cierre', '-Inventario', $e.Inv)
  Igual 'con las dos rutas: sale con 0' 0 $r2.Codigo
  Comprueba 'el repo esta hecho' (Test-Path -LiteralPath (Get-Ruta $e.Destino 'PENDIENTE.md')) $r2.Salida
  Comprueba 'y no repite la linea de ayuda' (-not $r2.Salida.Contains('Para el repo de configmap'))
  $r3 = Migra-C9 $e @('-Cierre')
  Comprueba 'con el inventario ya guardado (sin -Inventario): lo vuelve a hacer, sin llamadas nuevas' ($r3.Codigo -eq 0 -and -not $r3.Salida.Contains('Para el repo de configmap'))
}

$Pruebas['c9 (i3) migracion.ps1 -Cierre sin nada que juntar (la rama de rescate ya esta en tu rama): sale con 0, dice como pedir el repo de configmap y no lo hace; con el repo hecho no repite la linea'] = {
  $e = Migra-Escenario 'i3'
  [void](Estado-Cerrado $e)
  Escribe $e.Home 'ajustes.json' (ConvertTo-Json -InputObject ([ordered]@{ CopilotExe = (Join-Path $falsos 'c9-copilot.ps1'); MvnExe = (Join-Path $falsos 'mvn.ps1'); JavaExe = (Join-Path $falsos 'java.ps1'); SegundosPorLlamada = 60; ConfigMapReferencia = $e.Ref }))
  [void](GitEn $e.Migrado @('worktree', 'remove', '--force', ($e.Migrado + '-rescate')))
  $r = Migra-C9 $e @('-Cierre')
  Igual 'sale con 0' 0 $r.Codigo
  Comprueba 'pasa por la salida de nada que juntar' ($r.Salida -match 'no hay nada que juntar') $r.Salida
  Comprueba 'dice como pedir el repo de configmap' ($r.Salida.Contains('Para el repo de configmap: relanza con -ConfigMap -Inventario <carpeta del inventario del original>')) $r.Salida
  Comprueba 'y no lo crea' (-not (Test-Path -LiteralPath $e.Destino))
  $h = Migra-C9 $e @('-ConfigMap', '-Inventario', $e.Inv)
  Igual 'con -ConfigMap -Inventario se hace' 0 $h.Codigo
  Comprueba 'el repo esta hecho' (Test-Path -LiteralPath (Get-Ruta $e.Destino 'PENDIENTE.md')) $h.Salida
  $r2 = Migra-C9 $e @('-Cierre')
  Comprueba 'con el repo hecho, la misma salida no repite la linea' ($r2.Codigo -eq 0 -and $r2.Salida -match 'no hay nada que juntar' -and -not $r2.Salida.Contains('Para el repo de configmap')) $r2.Salida
}

$Pruebas['c9 (i5) migracion.ps1 -Cierre: una excepcion del repo de configmap avisa con la ruta del registro, sin error interno, y el codigo de salida es el del cierre'] = {
  $e = Migra-Escenario 'i5'
  $est = Estado-Cerrado $e
  Escribe $e.Home 'ajustes.json' (ConvertTo-Json -InputObject ([ordered]@{ CopilotExe = (Join-Path $falsos 'c9-copilot.ps1'); MvnExe = (Join-Path $falsos 'mvn.ps1'); JavaExe = (Join-Path $falsos 'java.ps1'); SegundosPorLlamada = 60; ConfigMapReferencia = $e.Ref; ConfigMapSecretos = '(' }))
  $r = Migra-C9 $e @('-Cierre', '-Inventario', $e.Inv)
  Igual 'sale con 0 (el del cierre)' 0 $r.Codigo
  Comprueba 'avisa de que el repo de configmap no se ha hecho' ($r.Salida -match 'repo de configmap no se ha hecho') $r.Salida
  Comprueba 'con la ruta del registro' ($r.Salida -match 'configmap-error\.log') $r.Salida
  Comprueba 'que existe' (Test-Path -LiteralPath (Join-Path (Join-Path (Split-Path (Datos-Migra $e) -Parent) 'registros') 'configmap-error.log'))
  Comprueba 'no es un error interno' ($r.Salida -notmatch 'Error interno' -and $null -eq (Lee-Json $est).parada) "$($r.Salida) / $((Lee-Json $est).parada | ConvertTo-Json -Compress)"
}

# ---- (j) lo que encontro la revision independiente ----
$Pruebas['c9 (j1) nombres de secretos: se miran todos los trozos de la clave (password, token, credencial, private, apikey); user solo al final o seguido de name; y un valor con credenciales dentro es secreto'] = {
  foreach ($n in @('spring.security.user.name', 'x.password.value', 'x.password.file', 'ftp.credencial', 'ftp.credential', 'api.token', 'private.key', 'x.apikey', 'x.api-key', 'sftp.user', 'sftp.username', 'x.username.y', 'db.usuario', 'env.clave-x')) { Comprueba "$n es secreto" (Test-NombreSecretoConfigMap $n) }
  foreach ($n in @('env.ruta-entrada', 'spring.application.name', 'env.cliente', 'user.home', 'x.users.count', 'env.url-auth', 'max.reintentos', 'lote.pedidos.endpoint')) { Comprueba "$n no es secreto" (-not (Test-NombreSecretoConfigMap $n)) }
  foreach ($v in @('https://svc:Pa55@pedidos.pre.acme.test/api', 'jdbc:oracle:thin:usr/Zx9Secret@host:1521/svc', 'usr/Zx9Secret@host')) { Comprueba "el valor $v lleva credenciales" (Test-ValorSecretoConfigMap $v) }
  foreach ($v in @('https://pedidos.pre.acme.test/api', '/data/pre/entrada', 'https://user@host/path', 'user@acme.test', 'a/b', '5', '')) { Comprueba "el valor '$v' no lleva credenciales" (-not (Test-ValorSecretoConfigMap $v)) }
}

$Pruebas['c9 (j2) secretos: un valor comun (usuario sftp = lote, que sale en el nombre del repo) no es prueba de nada: no se borra ningun fichero y la clave va a PENDIENTE.md sin su valor'] = {
  $e = Nuevo-Escenario 'j2'
  Escribe $e.Inv 'PRE/app.properties' ("ruta.entrada=/data/pre/entrada`nlote.pedidos.endpoint=https://pedidos.pre.acme.test/api`nurl.auth=https://auth.pre.acme.test/token`nurl.auth.clave=$SecretoPre`nmax.reintentos=5`nsftp.user=lote`n")
  Planes-Buenos $e
  $x = Corre $e
  Igual 'sale con 0' 0 $x.R.Codigo
  Igual 'ninguna atascada' 0 $x.R.Atascadas
  foreach ($id in @('configmap-entorno-des', 'configmap-entorno-pre', 'configmap-entorno-pro')) { Igual "$id queda hecha" 'hecha' (Tarea-Guardada $e $id).estado }
  Comprueba 'no se borra ningun fichero: estan los cuatro de pre' (@('variables', 'secretos', 'montajes', 'recursos' | Where-Object { Existe-Destino $e "config/pre/$_" }).Count -eq 4)
  Comprueba 'ni se dice que se ha borrado' ($x.Consola -notmatch 'Borrado' -and $x.Consola -notmatch 'llevaba el valor')
  $p = Pendiente $e
  $s = Seccion $p 'Secretos que no se pueden vigilar'
  Comprueba 'PENDIENTE.md nombra la clave con el motivo, sin su valor' ($s.Contains('sftp.user') -and $s.Contains('revisa a mano: su valor es demasiado com' + [char]0xFA + 'n para vigilarlo')) $p
  Comprueba 'y no dice que llevaba el valor de un secreto' (-not $p.Contains('llevaba el valor'))
  Igual 'el secreto de verdad (el de url.auth.clave) no sale en ningun sitio' 0 (Sale-Valor $e $SecretoPre $x.Consola)
}

$Pruebas['c9 (j3) secretos: un fichero que el usuario ha cambiado no se borra nunca, aunque lleve el valor de un secreto: solo se avisa (sin el valor)'] = {
  $e = Nuevo-Escenario 'j3'
  Planes-Buenos $e
  [void](Corre $e)
  Escribe $e.Destino 'config/pre/variables' ("pfx.variables.env.a-mano=1`npfx.variables.env.otra=$SecretoPre`n")
  $m = @(Llamadas-De $e).Count
  $x = Corre $e
  Comprueba 'el fichero sigue, como lo dejo el usuario' ((Existe-Destino $e 'config/pre/variables') -and (Lee-Destino $e 'config/pre/variables').Contains('a-mano=1'))
  Comprueba 'la consola avisa de ese fichero y dice que no lo borra' ($x.Consola -match 'config/pre/variables' -and $x.Consola -match 'no lo borro') $x.Consola
  Comprueba 'sin dar el valor' (-not $x.Consola.Contains($SecretoPre) -and -not (Pendiente $e).Contains($SecretoPre))
  Comprueba 'no dice que lo ha borrado' ($x.Consola -notmatch 'Borrado' -and -not (Pendiente $e).Contains('llevaba el valor'))
  Comprueba 'PENDIENTE.md lo pone en su seccion' ((Seccion (Pendiente $e) 'Ficheros tuyos con el valor de un secreto').Contains('config/pre/variables'))
  Igual 'ninguna llamada nueva' $m @(Llamadas-De $e).Count
}

$Pruebas['c9 (j4) secretos: el valor cuenta solo como palabra entera: pegado a letras o cifras no es una fuga; solo, si lo es'] = {
  $inv = "ruta.entrada=/data/pre/entrada`nlote.pedidos.endpoint=https://pedidos.pre.acme.test/api`nurl.auth=https://auth.pre.acme.test/token`nurl.auth.clave=$SecretoPre`nmax.reintentos=5`nsftp.password=Zq81Tx`n"
  $e = Nuevo-Escenario 'j4a'
  Escribe $e.Inv 'PRE/app.properties' $inv
  Planes-Buenos $e
  $f = Ficheros-Entorno 'pre' (Ficheros-Referencia) $Valores['pre']
  $f['config/pre/montajes'] += "# AZq81TxB y xZq81Tx9`n"
  Plan $e 'configmap-entorno-pre' $f
  [void](Corre $e)
  Igual 'pegado a letras y cifras: la tarea queda hecha' 'hecha' (Tarea-Guardada $e 'configmap-entorno-pre').estado
  Comprueba 'y el fichero esta' (Existe-Destino $e 'config/pre/montajes')
  $e = Nuevo-Escenario 'j4b'
  Escribe $e.Inv 'PRE/app.properties' $inv
  Planes-Buenos $e
  $f = Ficheros-Entorno 'pre' (Ficheros-Referencia) $Valores['pre']
  $f['config/pre/montajes'] += "clave=Zq81Tx`n"
  Plan $e 'configmap-entorno-pre' $f
  $x = Corre $e
  Igual 'como palabra entera: atascada' 'atascada' (Tarea-Guardada $e 'configmap-entorno-pre').estado
  Comprueba 'el fichero se ha borrado' (-not (Existe-Destino $e 'config/pre/montajes'))
  Comprueba 'el motivo (este si) dice que llevaba el valor de un secreto, sin darlo' ((Tarea-Guardada $e 'configmap-entorno-pre').motivo -match 'llevaba el valor de un secreto' -and -not (Tarea-Guardada $e 'configmap-entorno-pre').motivo.Contains('Zq81Tx'))
  Igual 'el valor no sale en ningun sitio' 0 (Sale-Valor $e 'Zq81Tx' $x.Consola)
}

$Pruebas['c9 (j16) secretos: pegado a letras o cifras por un solo lado (aZx9q, Zx9qb) no es una fuga; suelto (Zx9q) si, y se borra'] = {
  $inv = "ruta.entrada=/data/pre/entrada`nlote.pedidos.endpoint=https://pedidos.pre.acme.test/api`nurl.auth=https://auth.pre.acme.test/token`nurl.auth.clave=$SecretoPre`nmax.reintentos=5`nsftp.password=Zx9q`n"
  # una pasada de pre en la que la IA anade una linea a montajes y otra a recursos
  $Prueba = {
    param([string]$Nombre, [string]$Montajes, [string]$Recursos)
    $e = Nuevo-Escenario $Nombre
    Escribe $e.Inv 'PRE/app.properties' $inv
    Planes-Buenos $e
    $f = Ficheros-Entorno 'pre' (Ficheros-Referencia) $Valores['pre']
    $f['config/pre/montajes'] += $Montajes
    $f['config/pre/recursos'] += $Recursos
    Plan $e 'configmap-entorno-pre' $f
    $x = Corre $e
    return [pscustomobject]@{ E = $e; X = $x }
  }
  $a = & $Prueba 'j16a' "x=aZx9q`n" "y=Zx9qb`n"
  Igual 'pegado solo a la izquierda y solo a la derecha: la tarea queda hecha' 'hecha' (Tarea-Guardada $a.E 'configmap-entorno-pre').estado
  Comprueba 'el fichero con aZx9q no se borra' (Existe-Destino $a.E 'config/pre/montajes')
  Comprueba 'el fichero con Zx9qb no se borra' (Existe-Destino $a.E 'config/pre/recursos')
  Comprueba 'no se dice que se haya borrado nada' ($a.X.Consola -notmatch 'Borrado' -and $a.X.Consola -notmatch 'llevaba el valor') $a.X.Consola
  Comprueba 'ni se marca en PENDIENTE.md' (-not (Pendiente $a.E).Contains('llevaba el valor') -and -not (Pendiente $a.E).Contains('Ficheros borrados por llevar'))
  $b = & $Prueba 'j16b' "x=Zx9q`n" ''
  Igual 'control, el valor suelto: la tarea queda atascada' 'atascada' (Tarea-Guardada $b.E 'configmap-entorno-pre').estado
  Comprueba 'el fichero con Zx9q suelto se ha borrado' (-not (Existe-Destino $b.E 'config/pre/montajes'))
  Comprueba 'y el motivo dice que llevaba el valor de un secreto, sin darlo' ((Tarea-Guardada $b.E 'configmap-entorno-pre').motivo -match 'llevaba el valor de un secreto' -and -not (Tarea-Guardada $b.E 'configmap-entorno-pre').motivo.Contains('Zx9q'))
  Igual 'el valor no sale en ningun sitio' 0 (Sale-Valor $b.E 'Zx9q' $b.X.Consola)
}

$Pruebas['c9 (j5) secretos: un valor con credenciales dentro (esquema://usuario:clave@host, usuario/clave@host) es secreto aunque su nombre no lo diga: no va al prompt y la variable se pide como secreto'] = {
  $e = Nuevo-Escenario 'j5'
  Escribe $e.Inv 'PRE/app.properties' ("ruta.entrada=/data/pre/entrada`nlote.pedidos.endpoint=https://svc:Pa55@pedidos.pre.acme.test/api`nurl.auth=jdbc:oracle:thin:usr/Zx9Secret@host:1521/svc`nurl.auth.clave=$SecretoPre`nmax.reintentos=5`n")
  Planes-Buenos $e
  foreach ($env in @('des', 'pre', 'pro')) { Plan $e "configmap-entorno-$env" (Ficheros-Entorno $env (Ficheros-Referencia) $Valores[$env] @('env.lote-pedidos-endpoint', 'env.url-auth')) }
  $x = Corre $e
  foreach ($v in @('Pa55', 'Zx9Secret')) { Igual "'$v' no sale en ningun sitio" 0 (Sale-Valor $e $v $x.Consola) }
  $pre = Prompt-De $e 'configmap-entorno-pre'
  Comprueba 'el prompt de pre las lleva como secretas, sin valor' ($pre.Contains('- env.lote-pedidos-endpoint (secreto, sin valor)') -and $pre.Contains('- env.url-auth (secreto, sin valor)')) $pre
  Igual 'pre queda hecha' 'hecha' (Tarea-Guardada $e 'configmap-entorno-pre').estado
  $s = Seccion (Pendiente $e) 'Entorno PRE'
  Comprueba 'PENDIENTE.md las da por secretas (hay que pedir el Secret), no como valor puesto' ($s -match '(?m)^\| env\.lote-pedidos-endpoint \|[^|]*\| secreto: hay que pedir el Secret \|' -and $s -match '(?m)^\| env\.url-auth \|[^|]*\| secreto: hay que pedir el Secret \|') $s
}

$Pruebas['c9 (j6) cobertura (a): el valor cuenta como palabra entera en la linea de su variable y una linea de comentario no cuenta'] = {
  $e = Nuevo-Escenario 'j6'
  Planes-Buenos $e
  $v = [ordered]@{}
  foreach ($k in $Valores['pre'].Keys) { $v[$k] = $Valores['pre'][$k] }
  $v['env.reintentos'] = '500'
  Plan $e 'configmap-entorno-pre' (Ficheros-Entorno 'pre' (Ficheros-Referencia) $v)
  $f = Ficheros-Entorno 'pre' (Ficheros-Referencia) $Valores['pre']
  $f['config/pre/variables'] = ($f['config/pre/variables'] -replace 'reintentos=5', 'reintentos=99') + "# env.reintentos = 5`n"
  Plan $e 'configmap-entorno-pre' $f $null $true
  [void](Corre $e)
  Igual 'dos llamadas: la primera (reintentos=500) no vale' 2 @(Llamadas-De $e | Where-Object { $_.Id -eq 'configmap-entorno-pre' }).Count
  Comprueba 'el motivo de la primera nombra la variable' ((Prompt-De $e 'configmap-entorno-pre' 2).Contains('env.reintentos'))
  $t = Tarea-Guardada $e 'configmap-entorno-pre'
  Igual 'la segunda (reintentos=99 y un comentario con el 5) tampoco: atascada' 'atascada' $t.estado
  Comprueba 'y el motivo nombra la variable' ($t.motivo.Contains('env.reintentos')) $t.motivo
}

$Pruebas['c9 (j7) cobertura (d): el nombre de una variable, una clave o un valor del inventario con el nombre del batch de referencia no cuenta como resto; un resto de verdad si'] = {
  $y = "a:`n  x: `${env.precios-endpoint}`n  y: `${env.ruta-entrada}`n"
  $e = Nuevo-Escenario 'j7' @{ Yml = $y }
  Escribe $e.Inv 'PRE/app.properties' "ruta.entrada=/data/pre/entrada`nprecios.endpoint=https://precios.pre.acme.test/api`n"
  Planes-Buenos $e
  Plan $e 'configmap-variables-1' $null (Respuesta-Variables ([ordered]@{ 'env.precios-endpoint' = 'precios.endpoint'; 'env.ruta-entrada' = 'ruta.entrada' }))
  foreach ($env in @('des', 'pre', 'pro')) {
    $v = [ordered]@{ 'env.precios-endpoint' = $(if ($env -eq 'pre') { 'https://precios.pre.acme.test/api' } else { '<PENDIENTE>' }); 'env.ruta-entrada' = $(if ($env -eq 'pre') { '/data/pre/entrada' } else { '<PENDIENTE>' }) }
    Plan $e "configmap-entorno-$env" (Ficheros-Entorno $env (Ficheros-Referencia) $v)
  }
  $malo = Ficheros-Entorno 'pro' (Ficheros-Referencia) ([ordered]@{ 'env.precios-endpoint' = '<PENDIENTE>'; 'env.ruta-entrada' = '<PENDIENTE>' })
  $malo['config/pro/montajes'] = (Ficheros-Referencia)['config/pro/montajes']
  Plan $e 'configmap-entorno-pro' $malo
  [void](Corre $e)
  Igual 'pre queda hecha a la primera' 'hecha' (Tarea-Guardada $e 'configmap-entorno-pre').estado
  Igual 'con una sola llamada' 1 @(Llamadas-De $e | Where-Object { $_.Id -eq 'configmap-entorno-pre' }).Count
  Igual 'des tambien' 1 @(Llamadas-De $e | Where-Object { $_.Id -eq 'configmap-entorno-des' }).Count
  Comprueba 'el fichero lleva el nombre de la variable y el valor tal cual' ((Lee-Destino $e 'config/pre/variables').Contains('env.precios-endpoint=https://precios.pre.acme.test/api'))
  Igual 'pro (montajes sin adaptar: lleva precios de verdad) se reintenta' 2 @(Llamadas-De $e | Where-Object { $_.Id -eq 'configmap-entorno-pro' }).Count
  Comprueba 'y su motivo pide cambiar precios por pedidos' ((Prompt-De $e 'configmap-entorno-pro' 2) -match 'precios' -and (Prompt-De $e 'configmap-entorno-pro' 2) -match 'config/pro/montajes')
}

$Pruebas['c9 (j8) escrituras fuera de sitio: lo que una ronda cambia fuera de sus destinos se deshace (se borra si es nuevo, se restaura si existia) y se apunta en configmap.json y en una linea de consola por ronda'] = {
  $e = Nuevo-Escenario 'j8'
  Planes-Buenos $e
  $ref = Ficheros-Referencia
  $f = Ficheros-Entorno 'pre' $ref $Valores['pre']
  $f['docs/extra-de-la-ia.txt'] = 'extra'
  $f['.plataforma/cd/values.yaml'] = 'basura de pre'
  Plan $e 'configmap-entorno-pre' $f
  # props.env va en la segunda ronda (Paralelo es 4: des, pre, pro y el workflow van en la primera): lo de pre ya es de una ronda anterior
  Plan $e $IdProps @{ '.plataforma/ci/props.env' = (Adapta-Plataforma '.plataforma/ci/props.env' $ref['.plataforma/ci/props.env']); 'config/pre/variables' = 'basura de props' }
  $x = Corre $e
  Comprueba 'el fichero nuevo fuera de sitio se ha borrado' (-not (Existe-Destino $e 'docs/extra-de-la-ia.txt'))
  Comprueba 'el de la ronda siguiente que se escribio antes de tiempo, tambien: el bueno es el de su tarea' ((Lee-Destino $e '.plataforma/cd/values.yaml').Contains('applicationName'))
  Comprueba 'el que existia (config/pre/variables) esta como lo dejo su tarea' ((Lee-Destino $e 'config/pre/variables').Contains('pfx.variables.env.ruta-entrada=/data/pre/entrada'))
  Igual 'las tareas no se invalidan: pre queda hecha' 'hecha' (Tarea-Guardada $e 'configmap-entorno-pre').estado
  Igual 'y props.env' 'hecha' (Tarea-Guardada $e $IdProps).estado
  $l = @($x.Consola -split "`n" | Where-Object { $_ -match 'fuera de lo suyo' })
  Igual 'una linea de consola por ronda con cambios' 2 $l.Count
  Comprueba 'la primera nombra los ficheros' ($l[0].Contains('docs/extra-de-la-ia.txt')) $x.Consola
  $j = Lee-Json (Join-Path $e.Datos 'configmap.json')
  Comprueba 'la segunda nombra el de la ronda siguiente' ($l.Count -gt 1 -and $l[1].Contains('config/pre/variables')) $x.Consola
  Comprueba 'configmap.json los apunta' (@($j.fueraDeSitio) -contains 'docs/extra-de-la-ia.txt' -and @($j.fueraDeSitio) -contains 'config/pre/variables') ($j.fueraDeSitio | ConvertTo-Json -Compress)
}

$Pruebas['c9 (j9) --deny-tool=shell: todas las llamadas de configmap lo llevan y los argumentos de Copilot quedan como estaban'] = {
  $e = Nuevo-Escenario 'j9'
  Planes-Buenos $e
  $antes = @($Cfg.CopilotArgs) -join ' '
  [void](Corre $e)
  $l = @(Llamadas-De $e)
  Comprueba 'hay llamadas' ($l.Count -ge 13) "$($l.Count)"
  Igual 'todas llevan --deny-tool=shell' $l.Count @($l | Where-Object { $_.Flags -match '(^| )--deny-tool=shell( |$)' }).Count
  Igual 'y los argumentos de Copilot de despues son los de antes' $antes (@($Cfg.CopilotArgs) -join ' ')
}

$Pruebas['c9 (j10) el migrado: si git status cambia durante la fase se avisa con los ficheros y no se deshace nada; sin cambios no se avisa'] = {
  $e = Nuevo-Escenario 'j10' @{ Git = $true }
  Planes-Buenos $e
  $f = Ficheros-Entorno 'pre' (Ficheros-Referencia) $Valores['pre']
  $f['../acme-lote-pedidos/NUEVO-DE-LA-IA.txt'] = 'x'
  $f['../acme-lote-pedidos/src/main/resources/application.yml'] = "tocado`n"
  Plan $e 'configmap-entorno-pre' $f
  $x = Corre $e
  Comprueba 'avisa con los dos ficheros' ($x.Consola -match 'ha cambiado el migrado' -and $x.Consola -match 'NUEVO-DE-LA-IA\.txt' -and $x.Consola -match 'application\.yml') $x.Consola
  Comprueba 'y no los deshace' ((Test-Path -LiteralPath (Join-Path $e.Migrado 'NUEVO-DE-LA-IA.txt')) -and (Get-Content -LiteralPath (Join-Path $e.Migrado 'src/main/resources/application.yml') -Raw).StartsWith('tocado'))
  $e2 = Nuevo-Escenario 'j10b' @{ Git = $true }
  Planes-Buenos $e2
  $y = Corre $e2
  Comprueba 'sin cambios en el migrado no hay aviso' ($y.Consola -notmatch 'ha cambiado el migrado') $y.Consola
}

$Pruebas['c9 (j11) migracion.ps1 -ConfigMap sin estado.json previo: inventario y modelo quedan en datos/configmap.json; el relanzamiento los usa (sin -Inventario ni -Modelo) y conserva las atascadas sin -Reintentar'] = {
  $e = Migra-Escenario 'j11'
  $mal = [ordered]@{}
  foreach ($k in $ParesBuenos.Keys) { $mal[$k] = $ParesBuenos[$k] }
  $mal['env.reintentos'] = 'no.existe'
  Plan $e 'configmap-variables-1' $null (Respuesta-Variables $mal)
  $r = Migra-C9 $e @('-ConfigMap', '-Inventario', $e.Inv, '-ConfigMapReferencia', $e.Ref)
  $dat = Datos-Migra $e
  Igual 'la primera sale con 0' 0 $r.Codigo
  Comprueba 'no crea estado.json (no hay pasada)' (-not (Test-Path -LiteralPath (Join-Path $dat 'estado.json')))
  $j = Lee-Json (Join-Path $dat 'configmap.json')
  Igual 'configmap.json lleva el inventario' $e.Inv "$($j.inventario)"
  Igual 'y el modelo' 'modelo-x' "$($j.modelo)"
  Igual 'la tarea de variables queda atascada' 'atascada' (Lee-Json (Join-Path (Join-Path $dat 'tareas') 'configmap-variables-1.json')).estado
  $n = @(Llamadas-De $e).Count
  $r2 = Migra-C9 $e @('-ConfigMap') -SinModelo
  Igual 'relanzada sin -Inventario ni -Modelo: sale con 0' 0 $r2.Codigo
  Comprueba 'no pregunta el modelo: usa el guardado' ($r2.Salida -match 'Modelo: modelo-x' -and $r2.Salida -notmatch 'Modelo de Copilot') $r2.Salida
  Igual 'sin llamadas nuevas: la atascada se conserva' $n @(Llamadas-De $e).Count
  $r3 = Migra-C9 $e @('-ConfigMap', '-Reintentar') -SinModelo
  Igual 'con -Reintentar vuelve a llamar a la atascada (dos llamadas mas de variables)' 4 @(Llamadas-De $e | Where-Object { $_.Id -eq 'configmap-variables-1' }).Count
}

$Pruebas['c9 (j12) PENDIENTE.md sale del estado final: una tarea de entorno atascada o un fichero borrado dejan sus variables pendientes, no con valor puesto'] = {
  $e = Nuevo-Escenario 'j12'
  Planes-Buenos $e
  $v = [ordered]@{}
  foreach ($k in $Valores['pre'].Keys) { $v[$k] = $Valores['pre'][$k] }
  $v['env.url-auth-clave'] = $SecretoPre
  Plan $e 'configmap-entorno-pre' (Ficheros-Entorno 'pre' (Ficheros-Referencia) $v)
  $sin = Ficheros-Entorno 'pro' (Ficheros-Referencia) $Valores['pro']
  $sin.Remove('config/pro/montajes')
  Plan $e 'configmap-entorno-pro' $sin
  [void](Corre $e)
  Igual 'pre atascada (escribio el valor del secreto y se borro el fichero)' 'atascada' (Tarea-Guardada $e 'configmap-entorno-pre').estado
  Igual 'pro atascada (falta un fichero)' 'atascada' (Tarea-Guardada $e 'configmap-entorno-pro').estado
  $p = Pendiente $e
  foreach ($env in @('PRE', 'PRO')) {
    $s = Seccion $p "Entorno $env"
    Comprueba "$env : ninguna variable sale como valor puesto" ($s -notmatch 'valor puesto') $s
    Comprueba "$env : env.ruta-entrada sale pendiente" ($s -match '(?m)^\| env\.ruta-entrada \|[^|]*\| pendiente \|') $s
  }
  $j = Lee-Json (Join-Path $e.Datos 'configmap.json')
  $pro = @($j.entornos | Where-Object { $_.nombre -eq 'pro' })[0]
  Comprueba 'configmap.json dice lo mismo' (@($pro.variables | Where-Object { $_.estado -eq 'valor' }).Count -eq 0) ($pro | ConvertTo-Json -Compress -Depth 4)
}

$Pruebas['c9 (j13) ocultar: la cita y el problema de un hallazgo, y datos/configmap.json entero, salen sin el valor de un secreto (tampoco escapado)'] = {
  $e = Nuevo-Escenario 'j13'
  Planes-Buenos $e
  [void](Corre $e)
  Escribe $e.Destino 'config/pre/montajes' "x=$SecretoPre`n"
  Remove-Item -LiteralPath (Join-Path (Join-Path $e.Datos 'tareas') 'configmap-revision-pre.json') -Force
  $h = [ordered]@{ fichero = 'config/pre/montajes'; linea = 1; cita = "x=$SecretoPre"; problema = "Lleva $SecretoPre en claro." }
  Plan $e 'configmap-revision-pre' $null (ConvertTo-Json -InputObject @{ hallazgos = @($h) } -Depth 4)
  $x = Corre $e
  $p = Pendiente $e
  Comprueba 'PENDIENTE.md tiene el hallazgo con el valor tapado' ($p.Contains('x=***') -and -not $p.Contains($SecretoPre)) $p
  $json = [System.IO.File]::ReadAllText((Join-Path $e.Datos 'configmap.json'))
  Comprueba 'configmap.json tiene el hallazgo con el valor tapado' ($json.Contains('x=***') -and -not $json.Contains($SecretoPre))
  Comprueba 'la consola tampoco lo lleva' (-not $x.Consola.Contains($SecretoPre))
  # un valor con comillas y signos que el JSON escapa
  $raro = 'pa"ss<w>rd&1'
  $CmSecretos.Add($raro)
  try {
    $ruta = Join-Path $e.Datos 'raro.json'
    Write-JsonConfigMap $ruta ([ordered]@{ a = "antes $raro despues"; b = @([ordered]@{ c = $raro }) })
    $t = [System.IO.File]::ReadAllText($ruta)
    $esc = (ConvertTo-Json -InputObject $raro).Trim('"')
    Comprueba 'un valor con comillas y signos no sale ni escapado' (-not $t.Contains($raro) -and -not $t.Contains($esc) -and $t.Contains('antes ***')) $t
  }
  finally { $CmSecretos.Remove($raro) | Out-Null }
}

$Pruebas['c9 (j14) cambiado a mano: pasar un fichero a CRLF (git en Windows) no cuenta como cambiado; un cambio de verdad si, tambien en CRLF'] = {
  $e = Nuevo-Escenario 'j14'
  Planes-Buenos $e
  [void](Corre $e)
  $r = Get-Ruta $e.Destino 'config/pre/variables'
  $t = [System.IO.File]::ReadAllText($r)
  [System.IO.File]::WriteAllText($r, $t.Replace("`n", "`r`n"))
  $n = @(Llamadas-De $e).Count
  $x = Corre $e
  Comprueba 'no dice que lo hayas cambiado' ($x.Consola -notmatch 'Has cambiado') $x.Consola
  Comprueba 'PENDIENTE.md: ninguno' ((Seccion (Pendiente $e) 'Ficheros que has cambiado').Trim() -eq 'Ninguno.')
  Igual 'ninguna llamada nueva' $n @(Llamadas-De $e).Count
  [System.IO.File]::WriteAllText($r, "a-mano=1`r`n")
  $y = Corre $e
  Comprueba 'un cambio de verdad se dice' ($y.Consola -match 'Has cambiado config/pre/variables') $y.Consola
}

$Pruebas['c9 (j15) carpeta de los entornos: sale de $Cfg.ConfigMapCarpeta, no de un literal'] = {
  $e = Nuevo-Escenario 'j15'
  Planes-Buenos $e
  Move-Item -LiteralPath (Join-Path $e.Ref 'config') -Destination (Join-Path $e.Ref 'entornos')
  foreach ($env in @('des', 'pre', 'pro')) {
    $f = Ficheros-Entorno $env (Ficheros-Referencia) $Valores[$env]
    $g = [ordered]@{}
    foreach ($k in $f.Keys) { $g[($k -replace '^config/', 'entornos/')] = $f[$k] }
    Plan $e "configmap-entorno-$env" $g
  }
  $antes = $Cfg.ConfigMapCarpeta
  $Cfg.ConfigMapCarpeta = 'entornos'
  try { $x = Corre $e } finally { $Cfg.ConfigMapCarpeta = $antes }
  Igual 'sale con 0' 0 $x.R.Codigo
  Comprueba 'los entornos estan en entornos/' ((Existe-Destino $e 'entornos/pre/variables') -and (Existe-Destino $e 'entornos/pro/secretos'))
  Comprueba 'y no hay carpeta config/' (-not (Existe-Destino $e 'config'))
  Igual 'pre hecha' 'hecha' (Tarea-Guardada $e 'configmap-entorno-pre').estado
  Comprueba 'el prompt dice la carpeta' ((Prompt-De $e 'configmap-entorno-pre').Contains('entornos/pre'))
  Igual 'el valor por defecto de la clave es config' 'config' $antes
}

# ---- m79: la referencia se lista como la ve git ----
$IdToolsA = 'configmap-plataforma-tools-a-py'

$Pruebas['m79 (a1) referencia git: lo ignorado (un .pyc) no se copia ni es tarea; lo nuevo sin commit y no ignorado, si; lo que ya no esta en disco, no'] = {
  $e = Nuevo-Escenario 'm79a1'
  Escribe $e.Ref '.gitignore' "__pycache__/`n"
  Escribe $e.Ref '.tools/a.py' "print('a de precios')`n"
  Inicia-Repo $e.Ref
  Escribe $e.Ref '.tools/__pycache__/x.pyc' "x`0y"
  Escribe $e.Ref 'docs/nuevo.txt' "Nuevo de Precios.`n"
  Remove-Item -LiteralPath (Get-Ruta $e.Ref 'docs/notas.txt') -Force
  $l = Get-FicherosReferenciaConfigMap $e.Ref
  $todos = @($l.Punto) + @($l.Sueltos)
  Comprueba 'el .pyc ignorado no esta en la lista' (@($todos | Where-Object { $_ -like '*.pyc' }).Count -eq 0) ($todos -join ',')
  Comprueba 'el fichero nuevo sin commit esta' ($l.Sueltos -ccontains 'docs/nuevo.txt') ($l.Sueltos -join ',')
  Comprueba 'el seguido que ya no esta en disco no esta' ($todos -cnotcontains 'docs/notas.txt')
  Comprueba 'el .tools/a.py que difiere es de la plataforma' ($l.Punto -ccontains '.tools/a.py') ($l.Punto -join ',')
  Planes-Buenos $e
  Plan $e $IdToolsA @{ '.tools/a.py' = "print('a de pedidos')`n" }
  $x = Corre $e
  Igual 'sale con 0' 0 $x.R.Codigo
  Comprueba 'el .pyc no esta en el repo nuevo' (-not (Existe-Destino $e '.tools/__pycache__/x.pyc'))
  Comprueba 'el fichero nuevo si, con el nombre cambiado' ((Existe-Destino $e 'docs/nuevo.txt') -and (Lee-Destino $e 'docs/nuevo.txt').Contains('Pedidos'))
  Comprueba 'y el que ya no esta en disco, no' (-not (Existe-Destino $e 'docs/notas.txt'))
  Comprueba 'ninguna llamada de Copilot por el .pyc' (-not ((Ids-De $e) -match 'pyc')) (Ids-De $e)
  Comprueba 'el .tools/a.py si es tarea' ((Ids-De $e) -match [regex]::Escape($IdToolsA)) (Ids-De $e)
  Comprueba 'el .pyc no sale en configmap.json' (-not [System.IO.File]::ReadAllText((Join-Path $e.Datos 'configmap.json')).Contains('x.pyc'))
}

$Pruebas['m79 (a2) referencia sin git: lista lo mismo que el disco, con su .gitignore sin efecto'] = {
  $e = Nuevo-Escenario 'm79a2'
  Escribe $e.Ref '.gitignore' "__pycache__/`n"
  Escribe $e.Ref '.tools/y.py' "print('y')`n"
  Escribe $e.Ref '.tools/__pycache__/z.txt' "z`n"
  $l = Get-FicherosReferenciaConfigMap $e.Ref
  $todos = @($l.Punto) + @($l.Sueltos) + @($l.Entornos.Values | ForEach-Object { $_ })
  $disco = @(Get-FicherosSinGit $e.Ref)
  Igual 'tantos como el disco' $disco.Count $todos.Count
  Comprueba 'y todos los del disco' (@($disco | Where-Object { $todos -cnotcontains $_ }).Count -eq 0) ($todos -join ',')
  Comprueba 'lo de __pycache__ sigue siendo de la plataforma (no hay git que lo ignore)' ($l.Punto -ccontains '.tools/__pycache__/z.txt') ($l.Punto -join ',')
}

# ---- m101: -ConfigMapComparar (lo que vale igual en varias referencias se pone solo) ----
# Un repo de configmap de comparar, junto a la referencia: sus ficheros con $Nombre (su ultimo trozo) en vez de precios y otro id_ci (cada proyecto tiene el suyo).
function Nuevo-Comparar($E, [string]$Nombre = 'acme-cm-lote-envios') {
  $parte = ($Nombre -split '-')[-1]
  $capital = $parte.Substring(0, 1).ToUpperInvariant() + $parte.Substring(1)
  $c = Join-Path $E.Raiz $Nombre
  foreach ($rel in @(Get-FicherosSinGit $E.Ref @('.git'))) {
    $t = (Lee $E.Ref $rel).Replace('precios', $parte).Replace('PRECIOS', $parte.ToUpperInvariant()).Replace('Precios', $capital)
    Escribe $c $rel ([regex]::Replace($t, 'id_ci: (\d+)', 'id_ci: ${1}0'))
  }
  return $c
}
function Anade-Linea([string]$Repo, [string]$Rel, [string]$Linea) { Escribe $Repo $Rel ((Lee $Repo $Rel) + $Linea + "`n") }
function Anade-En-Todas($E, [string]$Rel, [string]$Linea) {
  Anade-Linea $E.Ref $Rel $Linea
  Anade-Linea $E.Cmp $Rel $Linea
}
$Dato = 'pfx.variables.env.dato-a='
# El escenario de siempre y, en el fichero variables de cada entorno, una linea mas con <PENDIENTE> ($Dato): la IA la deja asi y ninguna tarea falla (una variable de la
# tabla con valor en el inventario no puede quedar pendiente; esta no es de la tabla). Con ella, los tres entornos tienen una marca de un solo valor.
# $Pre: lo que lleva esa linea en PRE (lo que la IA dejaria si PRE lo tuviera); en DES y PRO, <PENDIENTE>.
function Pon-Dato-M101($E, [string]$Pre = '<PENDIENTE>') {
  $ref = Ficheros-Referencia
  foreach ($env in @('des', 'pre', 'pro')) {
    $f = Ficheros-Entorno $env $ref
    $v = '<PENDIENTE>'
    if ($env -eq 'pre') { $v = $Pre }
    $f["config/$env/variables"] += $Dato + $v + "`n"
    Plan $E "configmap-entorno-$env" $f
  }
}
function Base-M101([string]$Nombre, [string]$Pre = '<PENDIENTE>') {
  $e = Nuevo-Escenario $Nombre
  Planes-Buenos $e
  Pon-Dato-M101 $e $Pre
  return $e
}
# Lo mismo con un repo de comparar (E.Cmp).
function Escenario-M101([string]$Nombre) {
  $e = Base-M101 $Nombre
  Add-Member -InputObject $e -NotePropertyName Cmp -NotePropertyValue (Nuevo-Comparar $e)
  return $e
}
# Las lineas de un fichero del repo nuevo, y el numero de la primera que empieza por $Prefijo (0 si ninguna).
function Lineas-Destino($E, [string]$Rel) { return @((Lee-Destino $E $Rel) -split '\r?\n') }
function Numero-Linea($E, [string]$Rel, [string]$Prefijo) {
  $ls = @(Lineas-Destino $E $Rel)
  for ($i = 0; $i -lt $ls.Count; $i++) { if ($ls[$i].StartsWith($Prefijo)) { return ($i + 1) } }
  return 0
}
function Titulos([string]$Texto) { return ((@([regex]::Matches($Texto, '(?m)^## (.*)$') | ForEach-Object { $_.Groups[1].Value }) -join ' | ')) }
# $SinPendiente: sin PENDIENTE.md (entre dos escenarios en carpetas distintas difiere por la ruta del repo nuevo, que lleva la frase de sin git).
function Hashes-Destino($E, [switch]$SinPendiente) {
  $h = @()
  foreach ($rel in @(Get-FicherosSinGit $E.Destino @('.git', '.rescate'))) {
    if ($SinPendiente -and $rel -ceq 'PENDIENTE.md') { continue }
    $h += ($rel + '=' + (Get-HashFicheroConfigMap (Join-Ruta $E.Destino $rel)))
  }
  return ($h -join ';')
}
$TituloComunes = 'Puesto porque es igual en las referencias'

$Pruebas['m101 (a) comparar: un valor igual en la referencia y en el de comparar sustituye al <PENDIENTE>; PENDIENTE.md y configmap.json lo apuntan; Copilot recibe las mismas llamadas'] = {
  $b = Base-M101 'm101-a0'
  $xb = Corre $b
  $e = Escenario-M101 'm101-a'
  Anade-En-Todas $e 'config/pre/variables' ($Dato + 'acme-plat')
  $x = Corre $e @($e.Cmp)
  Igual 'sale con 0' 0 $x.R.Codigo
  $n = Numero-Linea $e 'config/pre/variables' $Dato
  Comprueba 'pre: la linea lleva el valor de la plataforma' ((Lineas-Destino $e 'config/pre/variables') -ccontains ($Dato + 'acme-plat')) (Lee-Destino $e 'config/pre/variables')
  Comprueba 'des y pro (su referencia no tiene esa linea) siguen con <PENDIENTE>' ((Lineas-Destino $e 'config/des/variables') -ccontains ($Dato + '<PENDIENTE>') -and (Lineas-Destino $e 'config/pro/variables') -ccontains ($Dato + '<PENDIENTE>'))
  Igual 'un pendiente menos que sin comparar' ($xb.R.Pendientes - 1) $x.R.Pendientes
  $p = Pendiente $e
  $s = Seccion $p $TituloComunes
  Comprueba 'PENDIENTE.md lista la linea en la seccion nueva' ($s.Contains('`config/pre/variables:' + $n + '`')) $p
  Comprueba 'y dice que es igual en 2 repos' ($s -match 'son iguales en 2 repos de configmap \(la referencia y los de -ConfigMapComparar\)') $s
  Comprueba 'la seccion va justo despues de las de pendientes en los ficheros' ((Titulos $p).Contains('Pendientes en los ficheros | ' + $TituloComunes + ' | Hallazgos de la revisi' + [char]0xF3 + 'n')) (Titulos $p)
  Comprueba 'la linea ya no sale entre los pendientes de los ficheros' (-not (Seccion $p 'Pendientes en los ficheros').Contains('config/pre/variables:' + $n))
  $c = @((Lee-Json (Join-Path $e.Datos 'configmap.json')).comunes)
  Igual 'configmap.json lleva una entrada en comunes' 1 $c.Count
  Igual 'con su fichero' 'config/pre/variables' "$($c[0].fichero)"
  Igual 'su linea' $n "$($c[0].linea)"
  Igual 'y 2 referencias' 2 "$($c[0].referencias)"
  Igual 'Copilot recibe las mismas llamadas que sin comparar' (Ids-Nuevos $b 0) (Ids-Nuevos $e 0)
  Comprueba 'la consola lo cuenta' ($x.Consola.Contains(', 1 puestos por ser iguales en las referencias')) $x.Consola
  Comprueba 'y sin comparar no dice nada de eso' (-not $xb.Consola.Contains('puestos por ser iguales'))
}

$Pruebas['m101 (b) comparar: un valor distinto entre la referencia y la de comparar se queda <PENDIENTE>; la seccion dice Ninguno.'] = {
  $e = Escenario-M101 'm101-b'
  Anade-Linea $e.Ref 'config/pre/variables' ($Dato + 'acme-plat')
  Anade-Linea $e.Cmp 'config/pre/variables' ($Dato + 'otro-cliente')
  $x = Corre $e @($e.Cmp)
  Igual 'sale con 0' 0 $x.R.Codigo
  Comprueba 'pre sigue con <PENDIENTE>' ((Lineas-Destino $e 'config/pre/variables') -ccontains ($Dato + '<PENDIENTE>'))
  $p = Pendiente $e
  Comprueba 'con comparar y sin entradas, la seccion dice Ninguno.' ((Seccion $p $TituloComunes).Trim().EndsWith('Ninguno.')) $p
  Igual 'configmap.json: comunes vacio' 0 @((Lee-Json (Join-Path $e.Datos 'configmap.json')).comunes).Count
  Comprueba 'la consola dice 0 puestos' ($x.Consola.Contains(', 0 puestos por ser iguales en las referencias')) $x.Consola
}

$Pruebas['m101 (c) comparar: un valor igual en las dos pero con el nombre de una referencia (precios o envios) se queda <PENDIENTE>; el que no lo lleva se pone'] = {
  $e = Escenario-M101 'm101-c'
  Anade-En-Todas $e 'config/pre/variables' ($Dato + 'https://precios.acme.test/api')
  Anade-En-Todas $e 'config/pro/variables' ($Dato + 'https://envios.acme.test/api')
  Anade-En-Todas $e 'config/des/variables' ($Dato + 'acme-plat')
  $x = Corre $e @($e.Cmp)
  Comprueba 'pre (lleva precios, la parte de la referencia) sigue pendiente' ((Lineas-Destino $e 'config/pre/variables') -ccontains ($Dato + '<PENDIENTE>'))
  Comprueba 'pro (lleva envios, la parte de la de comparar) tambien' ((Lineas-Destino $e 'config/pro/variables') -ccontains ($Dato + '<PENDIENTE>'))
  Comprueba 'des (sin nombre de batch) se pone' ((Lineas-Destino $e 'config/des/variables') -ccontains ($Dato + 'acme-plat'))
}

$Pruebas['m101 (d) sin comparar: nada cambia: las marcas siguen, PENDIENTE.md no tiene la seccion y configmap.json lleva comunes vacio'] = {
  $e = Escenario-M101 'm101-d'
  Anade-En-Todas $e 'config/pre/variables' ($Dato + 'acme-plat')
  $x = Corre $e
  Igual 'sale con 0' 0 $x.R.Codigo
  Comprueba 'la marca sigue en pre' ((Lineas-Destino $e 'config/pre/variables') -ccontains ($Dato + '<PENDIENTE>'))
  $p = Pendiente $e
  Comprueba 'PENDIENTE.md no tiene la seccion' ($p -notmatch '(?m)^## Puesto porque') $p
  Igual 'las secciones de siempre, en su orden (y la de los valores por defecto, que este escenario tiene)' ('Entorno DES | Entorno PRE | Entorno PRO | Diferencias entre entornos | Con valor por defecto en el migrado | Pendientes en los ficheros | Hallazgos de la revisi' + [char]0xF3 + 'n | Tareas atascadas | Ficheros que has cambiado') (Titulos $p)
  $j = Lee-Json (Join-Path $e.Datos 'configmap.json')
  Comprueba 'configmap.json tiene el campo comunes, vacio' (($j.PSObject.Properties.Name -contains 'comunes') -and @($j.comunes).Count -eq 0)
  Comprueba 'la consola no habla de puestos' (-not $x.Consola.Contains('puestos por ser iguales'))
}

$Pruebas['m101 (e) comparar: un fichero que el usuario ha cambiado no se toca; los demas si'] = {
  $e = Escenario-M101 'm101-e'
  Anade-En-Todas $e 'config/pre/variables' ($Dato + 'acme-plat')
  Anade-En-Todas $e 'config/pro/variables' ($Dato + 'acme-plat')
  [void](Corre $e)
  Comprueba 'antes, la marca esta en pre y en pro' ((Lineas-Destino $e 'config/pre/variables') -ccontains ($Dato + '<PENDIENTE>'))
  $mio = (Lee-Destino $e 'config/pre/variables') + "# mio`n"
  [System.IO.File]::WriteAllText((Get-Ruta $e.Destino 'config/pre/variables'), $mio)
  $x = Corre $e @($e.Cmp)
  Igual 'el fichero cambiado queda como lo dejo el usuario' $mio (Lee-Destino $e 'config/pre/variables')
  Comprueba 'el otro se pone' ((Lineas-Destino $e 'config/pro/variables') -ccontains ($Dato + 'acme-plat'))
  Comprueba 'y avisa del cambiado' ($x.Consola.Contains('config/pre/variables')) $x.Consola
  $c = @((Lee-Json (Join-Path $e.Datos 'configmap.json')).comunes)
  Igual 'comunes solo lleva el de pro' 'config/pro/variables' (($c | ForEach-Object { $_.fichero }) -join ',')
}

$Pruebas['m101 (f) comparar: un valor que es un secreto del inventario, o lleva credenciales, se queda <PENDIENTE>; uno corriente de al lado se pone'] = {
  $e = Escenario-M101 'm101-f'
  $v = [ordered]@{}
  foreach ($k in $Valores['pre'].Keys) { $v[$k] = $Valores['pre'][$k] }
  $v['env.cliente'] = '<PENDIENTE>'
  $f = Ficheros-Entorno 'pre' (Ficheros-Referencia) $v
  $f['config/pre/variables'] += "pfx.variables.env.dato-x=tk<PENDIENTE>`npfx.variables.env.dato-y=<PENDIENTE>`npfx.variables.env.dato-z=<PENDIENTE>`n"
  Plan $e 'configmap-entorno-pre' $f
  # el secreto del inventario de pre va pegado a unas letras en la referencia (si no, saldria como palabra entera en lo legitimo y no se vigilaria)
  Anade-En-Todas $e 'config/pre/variables' ('pfx.variables.env.dato-x=tk' + $SecretoPre)
  Anade-En-Todas $e 'config/pre/variables' 'pfx.variables.env.dato-y=https://svc:Pa55@pedidos.pre.acme.test/api'
  Anade-En-Todas $e 'config/pre/variables' 'pfx.variables.env.dato-z=valor-comun'
  $x = Corre $e @($e.Cmp)
  Igual 'sale con 0' 0 $x.R.Codigo
  $l = Lineas-Destino $e 'config/pre/variables'
  Comprueba 'el valor del secreto del inventario no se pone' ($l -ccontains 'pfx.variables.env.dato-x=tk<PENDIENTE>') (Lee-Destino $e 'config/pre/variables')
  Comprueba 'el valor con credenciales dentro tampoco' ($l -ccontains 'pfx.variables.env.dato-y=<PENDIENTE>')
  Comprueba 'el corriente se pone' ($l -ccontains 'pfx.variables.env.dato-z=valor-comun')
  Igual 'el valor del secreto no sale en ningun fichero del repo nuevo' 0 @(Get-FicherosSinGit $e.Destino @('.git', '.rescate') | Where-Object { (Lee-Destino $e $_).Contains($SecretoPre) }).Count
  Comprueba 'ni en la consola' (-not $x.Consola.Contains($SecretoPre))
}

$Pruebas['m101 (g) comparar: dos marcas en la misma linea: si las dos capturas son iguales se ponen las dos; si una difiere la linea queda entera'] = {
  $e = Escenario-M101 'm101-g'
  $l = '"variable":"env.url-auth-clave","secreto":"secreto-comun","clave":"clave-comun"'
  Anade-En-Todas $e 'config/pre/secretos' $l
  $x = Corre $e @($e.Cmp)
  Comprueba 'las dos marcas de pre/secretos se ponen' ((Lineas-Destino $e 'config/pre/secretos') -ccontains $l) (Lee-Destino $e 'config/pre/secretos')
  Comprueba 'sale como una entrada, con su linea' ((Seccion (Pendiente $e) $TituloComunes).Contains('`config/pre/secretos:1`'))
  Comprueba 'des/secretos (otra referencia) sigue con sus dos marcas' ((Lee-Destino $e 'config/des/secretos').Contains('<PENDIENTE: nombre del Secret>') -and (Lee-Destino $e 'config/des/secretos').Contains('<PENDIENTE: clave del Secret>'))
  $e2 = Escenario-M101 'm101-g2'
  Anade-Linea $e2.Ref 'config/pre/secretos' $l
  Anade-Linea $e2.Cmp 'config/pre/secretos' '"variable":"env.url-auth-clave","secreto":"secreto-comun","clave":"otra-clave"'
  [void](Corre $e2 @($e2.Cmp))
  $t = Lee-Destino $e2 'config/pre/secretos'
  Comprueba 'con una distinta, la linea queda entera como estaba (ni la primera marca se pone)' ($t.Contains('"secreto":"<PENDIENTE: nombre del Secret>","clave":"<PENDIENTE: clave del Secret>"') -and -not $t.Contains('secreto-comun')) $t
}

$Pruebas['m101 (h) comparar: una referencia con dos lineas que casan deja la marca; y si la de comparar no tiene el fichero, tampoco se toca'] = {
  $e = Escenario-M101 'm101-h'
  Anade-Linea $e.Ref 'config/pre/variables' ($Dato + 'acme-plat')
  Anade-Linea $e.Ref 'config/pre/variables' ($Dato + 'acme-plat')
  Anade-Linea $e.Cmp 'config/pre/variables' ($Dato + 'acme-plat')
  Anade-En-Todas $e 'config/pro/variables' ($Dato + 'acme-plat')
  Remove-Item -LiteralPath (Get-Ruta $e.Cmp 'config/des/variables') -Force
  Anade-Linea $e.Ref 'config/des/variables' ($Dato + 'acme-plat')
  [void](Corre $e @($e.Cmp))
  Comprueba 'pre: la referencia tiene dos lineas que casan, se queda <PENDIENTE>' ((Lineas-Destino $e 'config/pre/variables') -ccontains ($Dato + '<PENDIENTE>'))
  Comprueba 'des: la de comparar no tiene el fichero, se queda <PENDIENTE>' ((Lineas-Destino $e 'config/des/variables') -ccontains ($Dato + '<PENDIENTE>'))
  Comprueba 'pro: una linea en cada una, se pone' ((Lineas-Destino $e 'config/pro/variables') -ccontains ($Dato + 'acme-plat'))
}

$Pruebas['m101 (i) comparar: relanzar no cambia ningun fichero ni llama a Copilot, y PENDIENTE.md sigue listando lo puesto (sale de comunes); un fichero que cambia el usuario sale de la lista'] = {
  $e = Escenario-M101 'm101-i'
  Anade-En-Todas $e 'config/pre/variables' ($Dato + 'acme-plat')
  [void](Corre $e @($e.Cmp))
  $h1 = Hashes-Destino $e
  $n = @(Llamadas-De $e).Count
  $p1 = Pendiente $e
  $x2 = Corre $e @($e.Cmp)
  Igual 'relanzar con comparar: mismos ficheros (hash)' $h1 (Hashes-Destino $e)
  Igual 'sin llamadas nuevas' $n @(Llamadas-De $e).Count
  Comprueba 'PENDIENTE.md sigue listando lo puesto' ((Seccion (Pendiente $e) $TituloComunes).Contains('`config/pre/variables:')) (Pendiente $e)
  Igual 'y es el mismo texto' $p1 (Pendiente $e)
  Igual 'configmap.json: una sola entrada, sin repetir' 1 @((Lee-Json (Join-Path $e.Datos 'configmap.json')).comunes).Count
  Comprueba 'la consola sigue contando 1 puesto' ($x2.Consola.Contains(', 1 puestos por ser iguales en las referencias')) $x2.Consola
  [void](Corre $e)
  Igual 'relanzar sin comparar: mismos ficheros' $h1 (Hashes-Destino $e)
  Comprueba 'y la seccion sigue, porque lo puesto esta en comunes' ((Seccion (Pendiente $e) $TituloComunes).Contains('`config/pre/variables:')) (Pendiente $e)
  Igual 'y comunes sigue con su entrada' 1 @((Lee-Json (Join-Path $e.Datos 'configmap.json')).comunes).Count
  [System.IO.File]::WriteAllText((Get-Ruta $e.Destino 'config/pre/variables'), ((Lee-Destino $e 'config/pre/variables') + "# mio`n"))
  [void](Corre $e @($e.Cmp))
  Igual 'si el usuario cambia el fichero, sale de comunes' 0 @((Lee-Json (Join-Path $e.Datos 'configmap.json')).comunes).Count
  Comprueba 'y de PENDIENTE.md (dice Ninguno.)' ((Seccion (Pendiente $e) $TituloComunes).Trim().EndsWith('Ninguno.')) (Pendiente $e)
}

$Pruebas['m101 (j) migracion.ps1 -ConfigMapComparar: "a,b" queda en ajustes.json, una ruta que no existe da 1, y sin el parametro se usa lo guardado (y una guardada que ya no existe se salta con aviso)'] = {
  $e = Migra-Escenario 'm101-j'
  Pon-Dato-M101 $e
  $c1 = Nuevo-Comparar $e 'acme-cm-lote-envios'
  $c2 = Nuevo-Comparar $e 'acme-cm-lote-otros'
  foreach ($r in @($e.Ref, $c1, $c2)) { Anade-Linea $r 'config/pre/variables' ($Dato + 'acme-plat') }
  $r1 = Migra-C9 $e @('-ConfigMap', '-Inventario', $e.Inv, '-ConfigMapReferencia', $e.Ref, '-ConfigMapComparar', ($c1 + ',' + $c2))
  Igual 'sale con 0' 0 $r1.Codigo
  $aj = Lee-Json (Join-Path $e.Home 'ajustes.json')
  Igual 'ajustes.json guarda la lista (resuelta)' ($c1 + '|' + $c2) (@($aj.ConfigMapComparar) -join '|')
  Igual 'y sigue con la referencia' $e.Ref "$($aj.ConfigMapReferencia)"
  Comprueba 'la linea se ha puesto en pre' ((Lineas-Destino $e 'config/pre/variables') -ccontains ($Dato + 'acme-plat')) $r1.Salida
  Comprueba 'la consola lo cuenta' ($r1.Salida.Contains('puestos por ser iguales en las referencias')) $r1.Salida
  $r2 = Migra-C9 $e @('-ConfigMap')
  Igual 'sin el parametro: sale con 0' 0 $r2.Codigo
  Comprueba 'usa lo guardado (la consola habla de lo puesto)' ($r2.Salida.Contains(', 1 puestos por ser iguales en las referencias')) $r2.Salida
  $mala = Join-Path $e.Raiz 'no-existe'
  $r3 = Migra-C9 $e @('-ConfigMap', '-ConfigMapComparar', ($c1 + ',' + $mala))
  Igual 'una ruta que no existe: sale con 1' 1 $r3.Codigo
  Comprueba 'y dice cual' ($r3.Salida.Contains('-ConfigMapComparar no es una carpeta que exista: ' + $mala)) $r3.Salida
  Igual 'ajustes.json no cambia' ($c1 + '|' + $c2) (@((Lee-Json (Join-Path $e.Home 'ajustes.json')).ConfigMapComparar) -join '|')
  Remove-Item -LiteralPath $c2 -Recurse -Force
  $r4 = Migra-C9 $e @('-ConfigMap')
  Igual 'con una guardada que ya no existe: sale con 0' 0 $r4.Codigo
  Comprueba 'avisa con la ruta' ($r4.Salida.Contains($c2)) $r4.Salida
  Comprueba 'y sigue con la otra' ($r4.Salida.Contains('puestos por ser iguales en las referencias')) $r4.Salida
}

$Pruebas['m101 (l) migracion.ps1 -Cierre -Inventario -ConfigMapComparar: el repo de configmap del final tambien pone lo comun, y deja la lista guardada'] = {
  $e = Migra-Escenario 'm101-l'
  Pon-Dato-M101 $e
  [void](Estado-Cerrado $e)
  Escribe $e.Home 'ajustes.json' (ConvertTo-Json -InputObject ([ordered]@{ CopilotExe = (Join-Path $falsos 'c9-copilot.ps1'); MvnExe = (Join-Path $falsos 'mvn.ps1'); JavaExe = (Join-Path $falsos 'java.ps1'); SegundosPorLlamada = 60; ConfigMapReferencia = $e.Ref }))
  $c1 = Nuevo-Comparar $e 'acme-cm-lote-envios'
  foreach ($r in @($e.Ref, $c1)) { Anade-Linea $r 'config/pre/variables' ($Dato + 'acme-plat') }
  $r1 = Migra-C9 $e @('-Cierre', '-Inventario', $e.Inv, '-ConfigMapComparar', $c1)
  Igual 'sale con 0' 0 $r1.Codigo
  Comprueba 'la linea se ha puesto en pre' ((Lineas-Destino $e 'config/pre/variables') -ccontains ($Dato + 'acme-plat')) $r1.Salida
  Igual 'ajustes.json guarda la lista' $c1 (@((Lee-Json (Join-Path $e.Home 'ajustes.json')).ConfigMapComparar) -join '|')
  $r2 = Migra-C9 $e @('-Cierre')
  Igual 'relanzado sin el parametro: sale con 0' 0 $r2.Codigo
  Comprueba 'usa lo guardado y sigue contando 1 puesto' ($r2.Salida.Contains(', 1 puestos por ser iguales en las referencias')) $r2.Salida
}

$Pruebas['m101 (k) comparar: con tres repos se compara en los tres (referencias = 3); la propia referencia, el destino y los repetidos (aunque cambien las mayusculas) se quitan'] = {
  $e = Escenario-M101 'm101-k'
  $c2 = Nuevo-Comparar $e 'acme-cm-lote-otros'
  foreach ($r in @($e.Ref, $e.Cmp, $c2)) { Anade-Linea $r 'config/pre/variables' ($Dato + 'acme-plat') }
  foreach ($r in @($e.Ref, $e.Cmp)) { Anade-Linea $r 'config/des/variables' ($Dato + 'acme-plat') }
  Anade-Linea $c2 'config/des/variables' ($Dato + 'distinto')
  $x = Corre $e @($e.Ref, $e.Destino, $e.Cmp, $e.Cmp.ToUpperInvariant(), $c2)
  Igual 'sale con 0' 0 $x.R.Codigo
  Comprueba 'pre: igual en los tres, se pone' ((Lineas-Destino $e 'config/pre/variables') -ccontains ($Dato + 'acme-plat'))
  Comprueba 'des: distinto en el tercero, se queda' ((Lineas-Destino $e 'config/des/variables') -ccontains ($Dato + '<PENDIENTE>'))
  $c = @((Lee-Json (Join-Path $e.Datos 'configmap.json')).comunes)
  Igual 'una entrada, con 3 referencias' '1:3' ("$($c.Count):$($c[0].referencias)")
  Comprueba 'PENDIENTE.md dice 3 repos' ((Seccion (Pendiente $e) $TituloComunes) -match 'iguales en 3 repos de configmap') (Pendiente $e)
}

$Pruebas['m101 (m) comparar: un yml con CRLF y sangria conserva su fin de linea y su sangria; la marca con texto (<PENDIENTE: id_ci>) tambien se pone'] = {
  $e = Escenario-M101 'm101-m'
  $rel = '.plataforma/cd/pre/cd.yml'
  $ref = "- id_ci: 41721`n  ficheros_config:`n    - config/pre/variables`n    - config/pre/secretos`n"
  Escribe $e.Ref $rel $ref
  Escribe $e.Cmp $rel $ref
  Plan $e $IdCdPre @{ $rel = "- id_ci: <PENDIENTE: id_ci>`r`n  ficheros_config:`r`n    - config/pre/variables`r`n    - config/pre/secretos`r`n" }
  $x = Corre $e @($e.Cmp)
  Igual 'sale con 0' 0 $x.R.Codigo
  Igual 'el yml queda con CRLF, su sangria y el valor' ("- id_ci: 41721`r`n  ficheros_config:`r`n    - config/pre/variables`r`n    - config/pre/secretos`r`n") (Lee-Destino $e $rel)
}

$Pruebas['m101 (n) Set-ComunesConfigMap: conserva la codificacion del fichero (Latin-1, UTF-8 con BOM y UTF-8 sin BOM) y no toca un binario'] = {
  $r = Join-Path $Dir 'm101-n'
  if (Test-Path -LiteralPath $r) { Remove-Item -LiteralPath $r -Recurse -Force }
  $nuevo = Join-Path $r 'acme-cm-lote-pedidos'
  $ref = Join-Path $r 'acme-cm-lote-precios'
  $cmp = Join-Path $r 'acme-cm-lote-envios'
  $l1 = [System.Text.Encoding]::GetEncoding(28591)
  $u8 = New-Object System.Text.UTF8Encoding($false)
  $bom = [byte[]](0xEF, 0xBB, 0xBF)
  $o = [string][char]0xF3
  $bin = [byte[]](1, 0) + $u8.GetBytes('<PENDIENTE>')
  foreach ($d in @($nuevo, $ref, $cmp)) { [void](New-Item -ItemType Directory -Path $d -Force) }
  foreach ($d in @($ref, $cmp)) {
    [System.IO.File]::WriteAllBytes((Join-Path $d 'a.properties'), $l1.GetBytes("texto=Gesti${o}n comun`n"))
    [System.IO.File]::WriteAllBytes((Join-Path $d 'b.properties'), ($bom + $u8.GetBytes("dato=valor-bom`n")))
    [System.IO.File]::WriteAllBytes((Join-Path $d 'c.properties'), $u8.GetBytes("dato=Gesti${o}n utf8`n"))
    [System.IO.File]::WriteAllBytes((Join-Path $d 'd.bin'), $bin)
  }
  [System.IO.File]::WriteAllBytes((Join-Path $nuevo 'a.properties'), $l1.GetBytes("texto=Gesti${o}n <PENDIENTE>`n"))
  [System.IO.File]::WriteAllBytes((Join-Path $nuevo 'b.properties'), ($bom + $u8.GetBytes("dato=<PENDIENTE>`n")))
  [System.IO.File]::WriteAllBytes((Join-Path $nuevo 'c.properties'), $u8.GetBytes("dato=<PENDIENTE>`n"))
  [System.IO.File]::WriteAllBytes((Join-Path $nuevo 'd.bin'), $bin)
  $parte = Get-ParteDistintiva 'acme-cm-lote-precios' 'acme-cm-lote-pedidos'
  $script:CmSecretos.Clear()
  $res = @(Set-ComunesConfigMap $nuevo 'acme-cm-lote-pedidos' $ref $parte @($cmp) @())
  Igual 'se ponen 3 lineas (a, b y c; el binario no cuenta)' 3 $res.Count
  $hex = { param($bytes) return ((@($bytes) | ForEach-Object { $_.ToString('x2') }) -join '') }
  Igual 'Latin-1 sigue en Latin-1' (& $hex $l1.GetBytes("texto=Gesti${o}n comun`n")) (& $hex ([System.IO.File]::ReadAllBytes((Join-Path $nuevo 'a.properties'))))
  Igual 'UTF-8 con BOM sigue con BOM' (& $hex ($bom + $u8.GetBytes("dato=valor-bom`n"))) (& $hex ([System.IO.File]::ReadAllBytes((Join-Path $nuevo 'b.properties'))))
  Igual 'UTF-8 sin BOM sigue sin BOM' (& $hex $u8.GetBytes("dato=Gesti${o}n utf8`n")) (& $hex ([System.IO.File]::ReadAllBytes((Join-Path $nuevo 'c.properties'))))
  Igual 'el binario queda igual' (& $hex $bin) (& $hex ([System.IO.File]::ReadAllBytes((Join-Path $nuevo 'd.bin'))))
  Igual 'sin comparar no hace nada' 0 @(Set-ComunesConfigMap $nuevo 'acme-cm-lote-pedidos' $ref $parte @() @()).Count
}

$Pruebas['m101 (o) Set-ComunesConfigMap: un valor vacio, solo de blancos o con otra marca en todas las referencias no se pone'] = {
  $r = Join-Path $Dir 'm101-o'
  if (Test-Path -LiteralPath $r) { Remove-Item -LiteralPath $r -Recurse -Force }
  $nuevo = Join-Path $r 'acme-cm-lote-pedidos'
  $ref = Join-Path $r 'acme-cm-lote-precios'
  $cmp = Join-Path $r 'acme-cm-lote-envios'
  $u8 = New-Object System.Text.UTF8Encoding($false)
  foreach ($d in @($nuevo, $ref, $cmp)) { [void](New-Item -ItemType Directory -Path $d -Force) }
  $refs = [ordered]@{ vacio = "dato=`n"; blancos = "dato=   ;`n"; marca = "dato=<PENDIENTE: pedir a plataforma>`n" }
  $nuevos = [ordered]@{ vacio = "dato=<PENDIENTE>`n"; blancos = "dato=<PENDIENTE>;`n"; marca = "dato=<PENDIENTE>`n" }
  foreach ($d in @($ref, $cmp)) { foreach ($k in $refs.Keys) { [System.IO.File]::WriteAllBytes((Join-Path $d "$k.properties"), $u8.GetBytes($refs[$k])) } }
  foreach ($k in $nuevos.Keys) { [System.IO.File]::WriteAllBytes((Join-Path $nuevo "$k.properties"), $u8.GetBytes($nuevos[$k])) }
  $parte = Get-ParteDistintiva 'acme-cm-lote-precios' 'acme-cm-lote-pedidos'
  $script:CmSecretos.Clear()
  $res = @(Set-ComunesConfigMap $nuevo 'acme-cm-lote-pedidos' $ref $parte @($cmp) @())
  Igual 'no se pone ninguna' 0 $res.Count
  foreach ($k in $nuevos.Keys) { Igual "$k sigue con su <PENDIENTE>" $nuevos[$k] ([System.IO.File]::ReadAllText((Join-Path $nuevo "$k.properties"))) }
}

# ---- m111: -ConfigMapSinInventario (un entorno sin carpeta en el inventario toma los valores de otro) ----
# En el escenario de siempre DES no tiene carpeta en el inventario (PRE y PRO si): todas sus lineas salen <PENDIENTE>. Base-M101 con $Pre pone en PRE una linea mas ($Dato) con valor.
$TituloSinInv = 'Puesto de PRE porque DES no tiene inventario'
$AvisoDes = 'DES no tiene inventario: si usa los valores de otro entorno, relanza con -ConfigMapSinInventario <ese entorno>.'
# La frase de PENDIENTE.md bajo Entorno DES: la de siempre, o la que dice que toma los valores de PRE.
$FraseDesVieja = 'No hay carpeta de este entorno en el inventario: todos los valores quedan pendientes.'
$FraseDesFuente = 'No hay carpeta de este entorno en el inventario: toma los valores de PRE donde su l' + [char]0xED + 'nea casa (mira ' + [char]0xAB + 'Puesto de PRE porque DES no tiene inventario' + [char]0xBB + '). La tabla dice lo que sali' + [char]0xF3 + ' del inventario.'
# Anade lineas al fichero variables de cada entorno de $PorEntorno (entorno -> texto) en el plan de la IA.
function Plan-Lineas($E, [hashtable]$PorEntorno) {
  $ref = Ficheros-Referencia
  foreach ($env in $PorEntorno.Keys) {
    $f = Ficheros-Entorno $env $ref
    $f["config/$env/variables"] += $PorEntorno[$env]
    Plan $E "configmap-entorno-$env" $f
  }
}
function Json-Datos($E) { return (Lee-Json (Join-Path $E.Datos 'configmap.json')) }
# El inventario que lee Set-SinInventarioConfigMap: los entornos con carpeta y los que no.
function Inv-Falso([string[]]$Con, [string[]]$Sin) {
  $i = [ordered]@{}
  foreach ($x in $Con) { $i[$x] = [pscustomobject]@{ Entorno = $x; Tiene = $true } }
  foreach ($x in $Sin) { $i[$x] = [pscustomobject]@{ Entorno = $x; Tiene = $false } }
  return $i
}

$Pruebas['m111 (a) sin inventario: con -ConfigMapSinInventario pre, cada <PENDIENTE> de DES con pareja en PRE se pone; PENDIENTE.md y configmap.json lo apuntan; Copilot recibe las mismas llamadas'] = {
  $b = Base-M101 'm111-a0' 'acme-plat'
  $xb = Corre $b
  $e = Base-M101 'm111-a' 'acme-plat'
  $x = Corre $e @() 'pre'
  Igual 'sale con 0' 0 $x.R.Codigo
  $l = Lineas-Destino $e 'config/des/variables'
  foreach ($k in @('ruta-entrada=/data/pre/entrada', 'lote-pedidos-endpoint=https://pedidos.pre.acme.test/api', 'reintentos=5', 'url-auth=https://auth.pre.acme.test/token', 'dato-a=acme-plat')) {
    Comprueba "des: la linea de $k se pone" ($l -ccontains ('pfx.variables.env.' + $k)) (Lee-Destino $e 'config/des/variables')
  }
  Comprueba 'des: cliente (pendiente tambien en PRE) sigue <PENDIENTE>' ($l -ccontains 'pfx.variables.env.cliente=<PENDIENTE>')
  Comprueba 'pro (tiene inventario) no cambia: su dato sigue <PENDIENTE>' ((Lineas-Destino $e 'config/pro/variables') -ccontains ($Dato + '<PENDIENTE>'))
  Comprueba 'des/secretos: sus dos marcas siguen (en PRE tambien estan pendientes)' ((Lee-Destino $e 'config/des/secretos').Contains('<PENDIENTE: nombre del Secret>'))
  Igual 'cinco pendientes menos que sin el parametro' ($xb.R.Pendientes - 5) $x.R.Pendientes
  $p = Pendiente $e
  $s = Seccion $p $TituloSinInv
  $n = Numero-Linea $e 'config/des/variables' 'pfx.variables.env.ruta-entrada='
  Comprueba 'PENDIENTE.md lista la linea en la seccion nueva' ($s.Contains('`config/des/variables:' + $n + '`')) $p
  Igual 'y lista las cinco' 5 ([regex]::Matches($s, '(?m)^- `config/des/variables:\d+`\s*$')).Count
  Comprueba 'la seccion va despues de la de pendientes en los ficheros' ((Titulos $p).Contains('Pendientes en los ficheros | ' + $TituloSinInv + ' | Hallazgos de la revisi' + [char]0xF3 + 'n')) (Titulos $p)
  Comprueba 'la linea ya no sale entre los pendientes de los ficheros' (-not (Seccion $p 'Pendientes en los ficheros').Contains('config/des/variables:' + $n))
  $j = Json-Datos $e
  Igual 'configmap.json: la fuente' 'pre' "$($j.sinInventario.fuente)"
  $c = @($j.sinInventario.lista)
  Igual 'cinco entradas' 5 $c.Count
  Igual 'la primera: fichero, linea, entorno y fuente' ('config/des/variables|' + $n + '|des|pre') "$($c[0].fichero)|$($c[0].linea)|$($c[0].entorno)|$($c[0].fuente)"
  Igual 'comunes no se mezcla: vacio' 0 @($j.comunes).Count
  Igual 'Copilot recibe las mismas llamadas que sin el parametro' (Ids-Nuevos $b 0) (Ids-Nuevos $e 0)
  Comprueba 'la consola lo cuenta' ($x.Consola.Contains(', 5 puestos de pre')) $x.Consola
  Comprueba 'y no pide el parametro' (-not $x.Consola.Contains('relanza con -ConfigMapSinInventario'))
  $d = Seccion $p 'Entorno DES'
  Comprueba 'Entorno DES: la frase dice que toma los valores de PRE y donde mirar' ($d.Contains($FraseDesFuente)) $d
  Comprueba 'y ya no dice que todos quedan pendientes' (-not $d.Contains('todos los valores quedan pendientes'))
  Comprueba 'PRE y PRO (con inventario) no llevan ninguna de las dos' (-not (Seccion $p 'Entorno PRE').Contains('No hay carpeta') -and -not (Seccion $p 'Entorno PRO').Contains('No hay carpeta'))
  Comprueba 'sin el parametro no dice nada de eso' (-not $xb.Consola.Contains('puestos de pre'))
}

$Pruebas['m111 (b) sin inventario: si la linea de PRE es un secreto, esta vacia, sigue <PENDIENTE> o lleva el nombre de una referencia, la de DES se queda <PENDIENTE>; la corriente de al lado se pone'] = {
  $e = Nuevo-Escenario 'm111-b'
  Planes-Buenos $e
  $pre = "pfx.variables.env.dato-s=https://svc:Pa55@pedidos.pre.acme.test/api`npfx.variables.env.dato-e=`npfx.variables.env.dato-p=<PENDIENTE>`npfx.variables.env.dato-r=https://envios.pre.acme.test/api`npfx.variables.env.dato-ok=valor-pre`n"
  $des = (@('dato-s', 'dato-e', 'dato-p', 'dato-r', 'dato-ok') | ForEach-Object { "pfx.variables.env.$_=<PENDIENTE>`n" }) -join ''
  Plan-Lineas $e @{ pre = $pre; des = $des }
  Add-Member -InputObject $e -NotePropertyName Cmp -NotePropertyValue (Nuevo-Comparar $e)
  $x = Corre $e @($e.Cmp) 'pre'
  Igual 'sale con 0' 0 $x.R.Codigo
  $l = Lineas-Destino $e 'config/des/variables'
  Comprueba 'un secreto en PRE (credenciales dentro): DES se queda' ($l -ccontains 'pfx.variables.env.dato-s=<PENDIENTE>') (Lee-Destino $e 'config/des/variables')
  Comprueba 'un valor vacio en PRE: DES se queda' ($l -ccontains 'pfx.variables.env.dato-e=<PENDIENTE>')
  Comprueba 'un <PENDIENTE> en PRE: DES se queda' ($l -ccontains 'pfx.variables.env.dato-p=<PENDIENTE>')
  Comprueba 'el nombre de una referencia (envios) en PRE: DES se queda' ($l -ccontains 'pfx.variables.env.dato-r=<PENDIENTE>')
  Comprueba 'el valor corriente se pone' ($l -ccontains 'pfx.variables.env.dato-ok=valor-pre')
  Igual 'el valor con credenciales no sale en DES' 0 @($l | Where-Object { $_.Contains('Pa55') }).Count
  Igual 'configmap.json: 5 puestos (los 4 de siempre y el corriente)' 5 @((Json-Datos $e).sinInventario.lista).Count
}

$Pruebas['m111 (c) sin inventario: un fichero de DES que el usuario ha cambiado no se toca'] = {
  $e = Base-M101 'm111-c' 'acme-plat'
  [void](Corre $e)
  $mio = (Lee-Destino $e 'config/des/variables') + "# mio`n"
  [System.IO.File]::WriteAllText((Get-Ruta $e.Destino 'config/des/variables'), $mio)
  $x = Corre $e @() 'pre'
  Igual 'sale con 0' 0 $x.R.Codigo
  Igual 'el fichero cambiado queda como lo dejo el usuario' $mio (Lee-Destino $e 'config/des/variables')
  Igual 'no hay puestos' 0 @((Json-Datos $e).sinInventario.lista).Count
  Comprueba 'PENDIENTE.md no tiene la seccion' ((Pendiente $e) -notmatch '(?m)^## Puesto de') (Pendiente $e)
  Comprueba 'avisa del cambiado' ($x.Consola.Contains('config/des/variables')) $x.Consola
}

$Pruebas['m111 (d) sin inventario: una fuente que no existe, o que tampoco tiene inventario, avisa con el motivo y no cambia nada'] = {
  $b = Base-M101 'm111-d0' 'acme-plat'
  [void](Corre $b)
  $e = Base-M101 'm111-d' 'acme-plat'
  $x = Corre $e @() 'nada'
  Igual 'sale con 0' 0 $x.R.Codigo
  Comprueba 'avisa de que no es un entorno de la referencia' ($x.Consola.Contains('-ConfigMapSinInventario nada: no es un entorno de la referencia (des, pre, pro). No pongo nada.')) $x.Consola
  Igual 'nada cambia: mismos ficheros que sin el parametro' (Hashes-Destino $b -SinPendiente) (Hashes-Destino $e -SinPendiente)
  Igual 'configmap.json: sin puestos' 0 @((Json-Datos $e).sinInventario.lista).Count
  Comprueba 'Entorno DES sigue con la frase de siempre' ((Seccion (Pendiente $e) 'Entorno DES').Contains($FraseDesVieja)) (Seccion (Pendiente $e) 'Entorno DES')
  $e2 = Base-M101 'm111-d2' 'acme-plat'
  $x2 = Corre $e2 @() 'des'
  Comprueba 'una fuente sin inventario: avisa del motivo' ($x2.Consola.Contains('-ConfigMapSinInventario des: no tiene inventario. No pongo nada.')) $x2.Consola
  Igual 'y nada cambia' (Hashes-Destino $b -SinPendiente) (Hashes-Destino $e2 -SinPendiente)
  Comprueba 'una fuente con otras mayusculas (PRE) vale' ((Corre (Base-M101 'm111-d3' 'acme-plat') @() 'PRE').Consola.Contains(', 5 puestos de pre'))
}

$Pruebas['m111 (e) sin inventario: sin el parametro, la ultima linea dice como pedirlo; nada cambia ni se toca PENDIENTE.md'] = {
  $e = Base-M101 'm111-e' 'acme-plat'
  $x = Corre $e
  Igual 'sale con 0' 0 $x.R.Codigo
  Comprueba 'la linea Info sugiere el parametro' ($x.Consola.Contains($AvisoDes)) $x.Consola
  Igual 'una sola vez (solo DES esta sin inventario)' 1 ([regex]::Matches($x.Consola, 'no tiene inventario')).Count
  Comprueba 'va al final, despues del resumen' ($x.Consola.IndexOf($AvisoDes) -gt $x.Consola.IndexOf('Repo de configmap hecho')) $x.Consola
  Comprueba 'des sigue entero' ((Lineas-Destino $e 'config/des/variables') -ccontains 'pfx.variables.env.ruta-entrada=<PENDIENTE>')
  Comprueba 'PENDIENTE.md no tiene la seccion' ((Pendiente $e) -notmatch '(?m)^## Puesto de') (Pendiente $e)
  Comprueba 'Entorno DES sigue con la frase de siempre' ((Seccion (Pendiente $e) 'Entorno DES').Contains($FraseDesVieja)) (Seccion (Pendiente $e) 'Entorno DES')
  $j = Json-Datos $e
  Comprueba 'configmap.json lleva sinInventario, vacio' (($j.PSObject.Properties.Name -contains 'sinInventario') -and @($j.sinInventario.lista).Count -eq 0)
}

$Pruebas['m111 (f) migracion.ps1 -ConfigMapSinInventario: queda en ajustes.json y vale al relanzar sin darlo; lo puesto se conserva (configmap.json y PENDIENTE.md) aunque ya no haya parametro'] = {
  $e = Migra-Escenario 'm111-f'
  Pon-Dato-M101 $e 'acme-plat'
  $json = Join-Path (Datos-Migra $e) 'configmap.json'
  $r1 = Migra-C9 $e @('-ConfigMap', '-Inventario', $e.Inv, '-ConfigMapReferencia', $e.Ref, '-ConfigMapSinInventario', 'pre')
  Igual 'sale con 0' 0 $r1.Codigo
  Igual 'ajustes.json guarda la fuente' 'pre' "$((Lee-Json (Join-Path $e.Home 'ajustes.json')).ConfigMapSinInventario)"
  Comprueba 'des: ruta-entrada se ha puesto' ((Lineas-Destino $e 'config/des/variables') -ccontains 'pfx.variables.env.ruta-entrada=/data/pre/entrada') $r1.Salida
  Comprueba 'la consola lo cuenta' ($r1.Salida.Contains(', 5 puestos de pre')) $r1.Salida
  $h1 = Hashes-Destino $e
  $n = @(Llamadas-De $e).Count
  $p1 = Pendiente $e
  $r2 = Migra-C9 $e @('-ConfigMap')
  Igual 'sin el parametro: sale con 0' 0 $r2.Codigo
  Comprueba 'usa lo guardado: sigue contando 5 puestos de pre' ($r2.Salida.Contains(', 5 puestos de pre')) $r2.Salida
  Comprueba 'y no pide el parametro' (-not $r2.Salida.Contains('relanza con -ConfigMapSinInventario'))
  Igual 'relanzar: mismos ficheros' $h1 (Hashes-Destino $e)
  Igual 'sin llamadas nuevas a Copilot' $n @(Llamadas-De $e).Count
  Igual 'y el mismo PENDIENTE.md' $p1 (Pendiente $e)
  Escribe $e.Home 'ajustes.json' (ConvertTo-Json -InputObject ([ordered]@{ CopilotExe = (Join-Path $falsos 'c9-copilot.ps1'); MvnExe = (Join-Path $falsos 'mvn.ps1'); JavaExe = (Join-Path $falsos 'java.ps1'); SegundosPorLlamada = 60; ConfigMapReferencia = $e.Ref }))
  $r3 = Migra-C9 $e @('-ConfigMap')
  Igual 'sin parametro ni lo guardado: sale con 0' 0 $r3.Codigo
  Igual 'lo puesto sigue en configmap.json' 5 @((Lee-Json $json).sinInventario.lista).Count
  Comprueba 'y en PENDIENTE.md' ((Seccion (Pendiente $e) $TituloSinInv).Contains('`config/des/variables:')) (Pendiente $e)
  Igual 'los ficheros no cambian' $h1 (Hashes-Destino $e)
  Comprueba 'y dice como pedirlo' ($r3.Salida.Contains($AvisoDes)) $r3.Salida
}

$Pruebas['m111 (g) Set-SinInventarioConfigMap: conserva los saltos de linea (CRLF), la sangria y la codificacion del fichero (Latin-1, UTF-8 con BOM y UTF-8 sin BOM) y no toca un binario'] = {
  $r = Join-Path $Dir 'm111-g'
  if (Test-Path -LiteralPath $r) { Remove-Item -LiteralPath $r -Recurse -Force }
  $l1 = [System.Text.Encoding]::GetEncoding(28591)
  $u8 = New-Object System.Text.UTF8Encoding($false)
  $bom = [byte[]](0xEF, 0xBB, 0xBF)
  $o = [string][char]0xF3
  $bin = [byte[]](1, 0) + $u8.GetBytes('<PENDIENTE>')
  $w = { param($rel, [byte[]]$b) $f = Join-Path $r $rel; [void](New-Item -ItemType Directory -Path (Split-Path $f -Parent) -Force); [System.IO.File]::WriteAllBytes($f, $b) }
  & $w 'config/pre/a.properties' $l1.GetBytes("texto=Gesti${o}n comun`n")
  & $w 'config/cert/a.properties' $l1.GetBytes("texto=Gesti${o}n <PENDIENTE>`n")
  & $w 'config/pre/b.properties' ($bom + $u8.GetBytes("dato=valor-bom`n"))
  & $w 'config/cert/b.properties' ($bom + $u8.GetBytes("dato=<PENDIENTE>`n"))
  & $w 'config/pre/c.properties' $u8.GetBytes("dato=Gesti${o}n utf8`n")
  & $w 'config/cert/c.properties' $u8.GetBytes("dato=<PENDIENTE>`n")
  & $w 'config/pre/d.bin' $bin
  & $w 'config/cert/d.bin' $bin
  & $w 'config/pre/e.yml' $u8.GetBytes("a:`r`n  b: valor`r`n  c: otro`r`n")
  & $w 'config/cert/e.yml' $u8.GetBytes("a:`r`n  b: <PENDIENTE>`r`n  c: <PENDIENTE>`r`n")
  $script:CmSecretos.Clear()
  $res = @(Set-SinInventarioConfigMap $r 'pre' (Inv-Falso @('pre') @('cert')) @() @())
  Igual 'se ponen 5 lineas (a, b, c y dos de e; el binario no cuenta)' 5 $res.Count
  $hex = { param($bytes) return ((@($bytes) | ForEach-Object { $_.ToString('x2') }) -join '') }
  Igual 'Latin-1 sigue en Latin-1' (& $hex $l1.GetBytes("texto=Gesti${o}n comun`n")) (& $hex ([System.IO.File]::ReadAllBytes((Join-Path $r 'config/cert/a.properties'))))
  Igual 'UTF-8 con BOM sigue con BOM' (& $hex ($bom + $u8.GetBytes("dato=valor-bom`n"))) (& $hex ([System.IO.File]::ReadAllBytes((Join-Path $r 'config/cert/b.properties'))))
  Igual 'UTF-8 sin BOM sigue sin BOM' (& $hex $u8.GetBytes("dato=Gesti${o}n utf8`n")) (& $hex ([System.IO.File]::ReadAllBytes((Join-Path $r 'config/cert/c.properties'))))
  Igual 'el binario queda igual' (& $hex $bin) (& $hex ([System.IO.File]::ReadAllBytes((Join-Path $r 'config/cert/d.bin'))))
  Igual 'el yml con CRLF y sangria queda con CRLF, su sangria y los valores' (& $hex $u8.GetBytes("a:`r`n  b: valor`r`n  c: otro`r`n")) (& $hex ([System.IO.File]::ReadAllBytes((Join-Path $r 'config/cert/e.yml'))))
  Igual 'la fuente no cambia' (& $hex $u8.GetBytes("a:`r`n  b: valor`r`n  c: otro`r`n")) (& $hex ([System.IO.File]::ReadAllBytes((Join-Path $r 'config/pre/e.yml'))))
}

$Pruebas['m111 (h) Set-SinInventarioConfigMap: cada entorno sin inventario toma los de su pareja en la fuente; sin pareja, un cambiado por el usuario o fuera de config/<entorno>/ no se toca'] = {
  $r = Join-Path $Dir 'm111-h'
  if (Test-Path -LiteralPath $r) { Remove-Item -LiteralPath $r -Recurse -Force }
  Escribe $r 'config/pre/variables' "uno=a`ndos=b`ntres=<PENDIENTE>`n"
  Escribe $r 'config/cert/variables' "uno=<PENDIENTE>`ndos=<PENDIENTE>`ntres=<PENDIENTE>`n"
  Escribe $r 'config/qa/variables' "uno=<PENDIENTE>`n"
  Escribe $r 'config/qa/solo-qa' "x=<PENDIENTE>`n"
  Escribe $r 'config/pro/variables' "uno=<PENDIENTE>`n"
  Escribe $r '.plataforma/cd/x.yml' "x: <PENDIENTE>`n"
  Escribe $r 'PENDIENTE.md' "uno=<PENDIENTE>`n"
  $script:CmSecretos.Clear()
  $inv = Inv-Falso @('pre', 'pro') @('cert', 'qa')
  $res = @(Set-SinInventarioConfigMap $r 'PRE' $inv @() @('config/cert/variables'))
  Igual 'cert (cambiado por el usuario) no se toca' "uno=<PENDIENTE>`ndos=<PENDIENTE>`ntres=<PENDIENTE>`n" (Lee $r 'config/cert/variables')
  Igual 'qa toma uno de pre' "uno=a`n" (Lee $r 'config/qa/variables')
  Igual 'sin pareja en pre: queda' "x=<PENDIENTE>`n" (Lee $r 'config/qa/solo-qa')
  Igual 'pro (con inventario) no se toca' "uno=<PENDIENTE>`n" (Lee $r 'config/pro/variables')
  Igual 'lo de fuera de config/<entorno>/ no se toca' "x: <PENDIENTE>`n" (Lee $r '.plataforma/cd/x.yml')
  Igual 'PENDIENTE.md no se toca' "uno=<PENDIENTE>`n" (Lee $r 'PENDIENTE.md')
  Igual 'una entrada: fichero, linea, entorno y fuente (con el nombre de la referencia)' 'config/qa/variables|1|qa|pre' (($res | ForEach-Object { "$($_.fichero)|$($_.linea)|$($_.entorno)|$($_.fuente)" }) -join ',')
  $res2 = @(Set-SinInventarioConfigMap $r 'pre' $inv @() @())
  Igual 'sin cambiados, cert toma los suyos (uno y dos; tres sigue pendiente en PRE)' "uno=a`ndos=b`ntres=<PENDIENTE>`n" (Lee $r 'config/cert/variables')
  Igual 'y devuelve dos entradas de cert, en orden' 'cert:1,cert:2' (($res2 | ForEach-Object { "$($_.entorno):$($_.linea)" }) -join ',')
  Igual 'sin fuente no hace nada' 0 @(Set-SinInventarioConfigMap $r '' $inv @() @()).Count
}

# ---- m104: variables con valor por defecto (${X:valor}) que siguen <PENDIENTE> y que ninguna referencia pone ----
$TituloDefecto = 'Con valor por defecto en el migrado'
$TextoProd = ': ninguna referencia la pone; si ese valor vale en produccion, quita su linea.'
$TextoDes = ': es de desarrollo; hay que darle valor.'

$Pruebas['m104 (a) defecto: un ${X:valor} que sigue <PENDIENTE> y que ninguna referencia pone sale con el texto de quitar la linea; un ${X} sin defecto no sale; ningun fichero cambia'] = {
  $e = Nuevo-Escenario 'm104-a'
  Planes-Buenos $e
  $x = Corre $e
  Igual 'sale con 0' 0 $x.R.Codigo
  $p = Pendiente $e
  $s = Seccion $p $TituloDefecto
  Comprueba 'env.cliente (por defecto acme)' ($s.Contains('- `env.cliente` (por defecto `acme`)' + $TextoProd)) $p
  Comprueba 'env.reintentos (por defecto 3)' ($s.Contains('- `env.reintentos` (por defecto `3`)' + $TextoProd)) $p
  Igual 'solo esas dos lineas' 2 ([regex]::Matches($s, '(?m)^- ')).Count
  Comprueba 'las variables sin defecto (env.ruta-entrada, env.url-auth) no salen' (-not $s.Contains('env.ruta-entrada') -and -not $s.Contains('env.url-auth'))
  Comprueba 'la seccion va antes de la de pendientes en los ficheros' ((Titulos $p).Contains('Diferencias entre entornos | ' + $TituloDefecto + ' | Pendientes en los ficheros')) (Titulos $p)
  Comprueba 'la consola lo cuenta' ($x.Consola.Contains(', 2 con valor por defecto (mira PENDIENTE.md)')) $x.Consola
  Comprueba 'ninguna linea se borra: el <PENDIENTE> de cliente sigue en des' ((Lineas-Destino $e 'config/des/variables') -ccontains 'pfx.variables.env.cliente=<PENDIENTE>')
  $h1 = Hashes-Destino $e
  [void](Corre $e)
  Igual 'relanzar: mismos ficheros' $h1 (Hashes-Destino $e)
  Comprueba 'y la seccion sigue' ((Seccion (Pendiente $e) $TituloDefecto).Contains('`env.cliente`'))
}

$Pruebas['m104 (b) defecto: un defecto de desarrollo (localhost, 127.0.0.1, example, dummy, changeit o la palabra test o dev) sale como "es de desarrollo"; los demas, como de produccion'] = {
  $e = Nuevo-Escenario 'm104-b' @{ Yml = $YmlBase.Replace('${env.cliente:acme}', '${env.cliente:localhost}') }
  Planes-Buenos $e
  $x = Corre $e
  $s = Seccion (Pendiente $e) $TituloDefecto
  Comprueba 'env.cliente (localhost): es de desarrollo' ($s.Contains('- `env.cliente` (por defecto `localhost`)' + $TextoDes)) $s
  Comprueba 'env.reintentos (3): sigue con el texto de produccion' ($s.Contains('- `env.reintentos` (por defecto `3`)' + $TextoProd)) $s
  foreach ($d in @('LOCALHOST:8080', 'jdbc:h2:mem://127.0.0.1/x', 'http://www.Example.org', 'dummy-user', 'ChangeIt', 'test', 'dev', 'mi-dev-db', 'a_test_b', 'https://pedidos.acme.test/api')) {
    Comprueba "$d es de desarrollo" (Test-DefectoDesarrolloConfigMap $d)
  }
  foreach ($d in @('acme', '3', 'pro', 'development', 'latest', 'contest', '')) {
    Comprueba "'$d' no es de desarrollo" (-not (Test-DefectoDesarrolloConfigMap $d))
  }
}

$Pruebas['m104 (c) defecto: si el nombre de la variable sale en un fichero de la referencia o de un repo de comparar, no sale (alguna referencia la pone)'] = {
  $e = Escenario-M101 'm104-c1'
  Anade-Linea $e.Ref 'config/pre/variables' 'pfx.variables.env.cliente=acme-plat'
  [void](Corre $e)
  $s = Seccion (Pendiente $e) $TituloDefecto
  Comprueba 'cliente sale en la referencia: no sale' (-not $s.Contains('env.cliente')) $s
  Comprueba 'reintentos, que no sale en ninguna, si' ($s.Contains('`env.reintentos`')) $s
  $e2 = Escenario-M101 'm104-c2'
  Anade-Linea $e2.Cmp 'config/pro/variables' 'pfx.variables.env.reintentos=3'
  $x2 = Corre $e2 @($e2.Cmp)
  $s2 = Seccion (Pendiente $e2) $TituloDefecto
  Comprueba 'reintentos sale en un repo de comparar: no sale' (-not $s2.Contains('env.reintentos')) $s2
  Comprueba 'cliente, que no sale en ninguno, si' ($s2.Contains('`env.cliente`')) $s2
  Comprueba 'la consola cuenta 1' ($x2.Consola.Contains(', 1 con valor por defecto (mira PENDIENTE.md)')) $x2.Consola
  $e3 = Escenario-M101 'm104-c3'
  Anade-Linea $e3.Ref 'config/pre/variables' 'pfx.variables.env.cliente=acme-plat'
  Anade-Linea $e3.Cmp 'config/pro/variables' 'pfx.variables.env.reintentos=3'
  $x3 = Corre $e3 @($e3.Cmp)
  Comprueba 'con las dos cubiertas no hay seccion' ((Pendiente $e3) -notmatch '(?m)^## Con valor por defecto') (Titulos (Pendiente $e3))
  Comprueba 'ni lo dice la consola' (-not $x3.Consola.Contains('con valor por defecto')) $x3.Consola
}

$Pruebas['m104 (d) defecto: sin <PENDIENTE> en ningun fichero no sale, y un ${X} sin defecto tampoco aunque siga pendiente; la consola no dice nada'] = {
  $e = Nuevo-Escenario 'm104-d'
  Planes-Buenos $e
  $ref = Ficheros-Referencia
  foreach ($env in @('des', 'pre', 'pro')) {
    $v = [ordered]@{}
    foreach ($k in $Valores[$env].Keys) { $v[$k] = $Valores[$env][$k] }
    $v['env.cliente'] = "cliente-$env"
    if ($env -ne 'pre') { $v['env.reintentos'] = '3' }
    Plan $e "configmap-entorno-$env" (Ficheros-Entorno $env $ref $v)
  }
  $x = Corre $e
  Igual 'sale con 0' 0 $x.R.Codigo
  Comprueba 'quedan <PENDIENTE> en los ficheros (los de variables sin defecto)' ($x.R.Pendientes -gt 0)
  Comprueba 'cliente y reintentos (con defecto) ya tienen valor: la seccion no esta' ((Pendiente $e) -notmatch '(?m)^## Con valor por defecto') (Titulos (Pendiente $e))
  Comprueba 'la consola no dice nada' (-not $x.Consola.Contains('con valor por defecto')) $x.Consola
}

$Pruebas['m104 (e) Get-DefectosConfigMap: ${X:valor} y ${X:} cuentan (con su defecto); ${X}, lo que se resuelve dentro de los ficheros y lo que sale tambien sin defecto no; vale el primero (sin perfil antes)'] = {
  $r = Join-Path $Dir 'm104-e'
  if (Test-Path -LiteralPath $r) { Remove-Item -LiteralPath $r -Recurse -Force }
  Escribe $r 'src/main/resources/application-pro.yml' @'
a:
  uno: ${x.uno:de-pro}
  tres: ${x.tres:t3}
'@
  Escribe $r 'src/main/resources/application.yml' @'
a:
  uno: ${x.uno:primero}
  dos: ${x.dos:}
  cuatro: ${x.cuatro}
  cinco: ${x.cinco:a:b}
  tres: ${x.tres}
  seis: ${a.uno:zzz}
  siete: ${x.siete:${x.cuatro}}
'@
  $d = @(Get-DefectosConfigMap $r)
  Igual 'x.cinco (con dos puntos), x.dos (vacio) y x.uno (el de sin perfil), en orden' 'x.cinco=a:b|x.dos=|x.uno=primero' (($d | ForEach-Object { "$($_.variable)=$($_.defecto)" }) -join '|')
}

$Pruebas['m104 (f) defecto: un defecto con credenciales sale como (por defecto: secreto) y uno vacio como vacio, sin su valor; el de una variable secreta tambien se calla'] = {
  $yml = $YmlBase.Replace('${env.cliente:acme}', '${env.cliente:https://svc:Pa55@pedidos.acme.net/api}').Replace('${env.reintentos:3}', '${env.reintentos:}').Replace('${env.url-auth-clave}', '${env.url-auth-clave:changeit}')
  $e = Nuevo-Escenario 'm104-f' @{ Yml = $yml }
  Planes-Buenos $e
  $x = Corre $e
  Igual 'sale con 0' 0 $x.R.Codigo
  $p = Pendiente $e
  $s = Seccion $p $TituloDefecto
  Comprueba 'cliente: secreto, con el texto de produccion' ($s.Contains('- `env.cliente` (por defecto: secreto)' + $TextoProd)) $s
  Comprueba 'reintentos: vacio' ($s.Contains('- `env.reintentos` (por defecto: vacio)' + $TextoProd)) $s
  Comprueba 'url-auth-clave: nombre de secreto, no ensena el valor y es de desarrollo (changeit)' ($s.Contains('- `env.url-auth-clave` (por defecto: secreto)' + $TextoDes)) $s
  Comprueba 'el valor con credenciales no sale en PENDIENTE.md' (-not $p.Contains('Pa55'))
  Comprueba 'ni changeit' (-not $p.Contains('changeit'))
}

# ---- m115: PENDIENTE.md fuera de git, una tabla que dice la verdad y pro nunca de otro entorno ----
$FraseCommit = 'PENDIENTE.md ya esta en un commit del repo de configmap: sacalo con git rm --cached PENDIENTE.md y un commit.'
# La frase de sin git: la ruta del repo nuevo y lo que hay que hacer.
function Frase-SinGit($E) { return ($E.Destino + ' no es un repo git. Antes de subirlo: clona en otra carpeta el repo de configmap de este batch, mueve su carpeta .git aqui y relanza -ConfigMap (dejara PENDIENTE.md fuera de git). Despues, git status te dice que cambia frente al remoto.') }
function Frase-SinTomar([string]$Entorno) { return ($Entorno.ToUpperInvariant() + ' no toma valores de otro entorno (-ConfigMapSinInventario): pide sus valores.') }
function Exclude-De([string]$Repo) { return [System.IO.File]::ReadAllText((Join-Path (Join-Path (Join-Path $Repo '.git') 'info') 'exclude')) }
function Lineas-De-Texto([string]$Texto, [string]$Linea) { return @($Texto -split '\r?\n' | Where-Object { $_ -ceq $Linea }).Count }
# El estado de una variable en la tabla de un entorno de PENDIENTE.md (la ultima columna de su fila), o '' si no sale.
function Estado-Tabla([string]$Pendiente, [string]$Entorno, [string]$Variable) {
  $s = Seccion $Pendiente ('Entorno ' + $Entorno.ToUpperInvariant())
  $m = [regex]::Match($s, '(?m)^\| ' + [regex]::Escape($Variable) + ' \| .*? \| ([^|]*) \|\s*$')
  return $m.Groups[1].Value
}

$Pruebas['m115 (a) repo git: tras git init, PENDIENTE.md queda en info/exclude (una sola vez) y git status no lo lista; ya no habla de que no es un repo; sin llamadas a Copilot'] = {
  $e = Nuevo-Escenario 'm115-a'
  Planes-Buenos $e
  $x1 = Corre $e
  Igual 'la primera pasada sale con 0' 0 $x1.R.Codigo
  Comprueba 'sin git, la primera dice que no es un repo git' ($x1.Consola.Contains('no es un repo git')) $x1.Consola
  $n = @(Llamadas-De $e).Count
  [void](GitEn $e.Destino @('init', '-q'))
  $x2 = Corre $e
  Igual 'la segunda sale con 0' 0 $x2.R.Codigo
  Igual 'la segunda no llama a Copilot' $n @(Llamadas-De $e).Count
  Igual 'info/exclude lleva PENDIENTE.md una vez' 1 (Lineas-De-Texto (Exclude-De $e.Destino) 'PENDIENTE.md')
  $st = GitEn $e.Destino @('status', '--porcelain', '--untracked-files=all')
  Comprueba 'git status no lista PENDIENTE.md' (-not $st.Contains('PENDIENTE.md')) $st
  Comprueba 'git status si lista los ficheros del repo (el exclude es solo de PENDIENTE.md)' ($st.Contains('config/des/variables')) $st
  Comprueba 'con git ya no dice que no es un repo git (ni en la consola ni en PENDIENTE.md)' (-not $x2.Consola.Contains('no es un repo git') -and -not (Pendiente $e).Contains('no es un repo git')) $x2.Consola
  Comprueba 'y no avisa de commit: no esta en ninguno' (-not $x2.Consola.Contains('git rm --cached')) $x2.Consola
  $x3 = Corre $e
  Igual 'la tercera no repite la linea' 1 (Lineas-De-Texto (Exclude-De $e.Destino) 'PENDIENTE.md')
  Igual 'la tercera no llama a Copilot' $n @(Llamadas-De $e).Count
  Igual 'y sale con 0' 0 $x3.R.Codigo
}

$Pruebas['m115 (b) sin git: la consola (al final) y el principio de PENDIENTE.md dicen que no es un repo git y como traer el .git; no se crea ningun .git'] = {
  $e = Nuevo-Escenario 'm115-b'
  Planes-Buenos $e
  $x = Corre $e
  Igual 'sale con 0' 0 $x.R.Codigo
  $f = Frase-SinGit $e
  Comprueba 'la consola lleva la frase entera' ($x.Consola.Contains($f)) $x.Consola
  Comprueba 'y va despues del resumen' ($x.Consola.LastIndexOf($f) -gt $x.Consola.IndexOf('Repo de configmap hecho')) $x.Consola
  $p = Pendiente $e
  $princ = (@($p -split '\r?\n') | Select-Object -First 4) -join "`n"
  Comprueba 'PENDIENTE.md lleva la misma frase al principio (tras el titulo)' ($princ.Contains($f)) $princ
  Igual 'una sola vez en PENDIENTE.md' 1 ([regex]::Matches($p, [regex]::Escape('no es un repo git'))).Count
  Comprueba 'no hace git init' (-not (Test-Path -LiteralPath (Join-Path $e.Destino '.git')))
  $n = @(Llamadas-De $e).Count
  $x2 = Corre $e
  Comprueba 'relanzar sin git lo dice otra vez' ($x2.Consola.Contains($f))
  Igual 'sin llamadas nuevas a Copilot' $n @(Llamadas-De $e).Count
}

$Pruebas['m115 (c) PENDIENTE.md ya en un commit: avisa de git rm --cached PENDIENTE.md; una vez sacado, ya no avisa; en los dos casos queda en info/exclude'] = {
  $e = Nuevo-Escenario 'm115-c'
  Planes-Buenos $e
  [void](Corre $e)
  Inicia-Repo $e.Destino
  Comprueba 'PENDIENTE.md esta en el commit' ((GitEn $e.Destino @('ls-files')).Contains('PENDIENTE.md'))
  $n = @(Llamadas-De $e).Count
  $x = Corre $e
  Igual 'sale con 0' 0 $x.R.Codigo
  Comprueba 'la consola dice como sacarlo' ($x.Consola.Contains($FraseCommit)) $x.Consola
  Comprueba 'y va despues del resumen' ($x.Consola.LastIndexOf($FraseCommit) -gt $x.Consola.IndexOf('Repo de configmap hecho')) $x.Consola
  Igual 'info/exclude lleva PENDIENTE.md una vez' 1 (Lineas-De-Texto (Exclude-De $e.Destino) 'PENDIENTE.md')
  Igual 'sin llamadas nuevas a Copilot' $n @(Llamadas-De $e).Count
  [void](GitEn $e.Destino @('rm', '-q', '--cached', 'PENDIENTE.md'))
  [void](GitEn $e.Destino @('commit', '-q', '-m', 'saca PENDIENTE.md'))
  $y = Corre $e
  Comprueba 'sacado del commit, ya no avisa' (-not $y.Consola.Contains('git rm --cached')) $y.Consola
  Igual 'y sigue una sola vez en info/exclude' 1 (Lineas-De-Texto (Exclude-De $e.Destino) 'PENDIENTE.md')
  Comprueba 'git status no lo lista' (-not (GitEn $e.Destino @('status', '--porcelain')).Contains('PENDIENTE.md'))
}

$Pruebas['m115 (d) puesto a mano: un <PENDIENTE> cambiado por un valor sale puesto a mano (compruebalo) y en configmap.json a mano; un secreto, un comentario o lo puesto sin IA no; sin llamadas a Copilot'] = {
  $e = Nuevo-Escenario 'm115-d'
  Planes-Buenos $e
  $x1 = Corre $e
  Igual 'la primera pasada sale con 0' 0 $x1.R.Codigo
  $p1 = Pendiente $e
  Igual 'antes: env.cliente en PRE esta pendiente' 'pendiente' (Estado-Tabla $p1 'pre' 'env.cliente')
  Igual 'antes: env.cliente en DES esta pendiente' 'pendiente' (Estado-Tabla $p1 'des' 'env.cliente')
  $mio = (Lee-Destino $e 'config/pre/variables').Replace('pfx.variables.env.cliente=<PENDIENTE>', 'pfx.variables.env.cliente=acme-pre-a-mano')
  Comprueba 'el valor a mano ha cambiado el fichero' ($mio.Contains('env.cliente=acme-pre-a-mano'))
  [System.IO.File]::WriteAllText((Get-Ruta $e.Destino 'config/pre/variables'), $mio)
  $coment = (Lee-Destino $e 'config/des/variables') + "# pfx.variables.env.ruta-entrada=/data/des/entrada`n"
  [System.IO.File]::WriteAllText((Get-Ruta $e.Destino 'config/des/variables'), $coment)
  $n = @(Llamadas-De $e).Count
  $x2 = Corre $e
  Igual 'la segunda sale con 0' 0 $x2.R.Codigo
  Igual 'el numero de pendientes del resumen baja en uno' ($x1.R.Pendientes - 1) $x2.R.Pendientes
  Igual 'el fichero sigue con tu valor' $mio (Lee-Destino $e 'config/pre/variables')
  Igual 'Copilot no se llama' $n @(Llamadas-De $e).Count
  $p2 = Pendiente $e
  Igual 'PRE: env.cliente sale puesto a mano (compruebalo)' 'puesto a mano (compruebalo)' (Estado-Tabla $p2 'pre' 'env.cliente')
  Igual 'DES: env.cliente sigue pendiente (nadie lo ha tocado)' 'pendiente' (Estado-Tabla $p2 'des' 'env.cliente')
  Igual 'DES: una linea de comentario con valor no cuenta' 'pendiente' (Estado-Tabla $p2 'des' 'env.ruta-entrada')
  Igual 'PRE: lo que salio del inventario sigue como valor puesto' 'valor puesto' (Estado-Tabla $p2 'pre' 'env.ruta-entrada')
  Igual 'PRE: el secreto sigue secreto' 'secreto: hay que pedir el Secret' (Estado-Tabla $p2 'pre' 'env.url-auth-clave')
  $sec = (Lee-Destino $e 'config/pre/secretos').Replace('<PENDIENTE: nombre del Secret>', 'acme-secreto')
  [System.IO.File]::WriteAllText((Get-Ruta $e.Destino 'config/pre/secretos'), $sec)
  $x3 = Corre $e
  Igual 'con el nombre del Secret puesto a mano: sale con 0' 0 $x3.R.Codigo
  Igual 'el secreto no cambia de estado (no es puesto a mano)' 'secreto: hay que pedir el Secret' (Estado-Tabla (Pendiente $e) 'pre' 'env.url-auth-clave')
  Igual 'y env.cliente sigue puesto a mano' 'puesto a mano (compruebalo)' (Estado-Tabla (Pendiente $e) 'pre' 'env.cliente')
  $v = @((Json-Datos $e).entornos | Where-Object { $_.nombre -ceq 'pre' })[0].variables
  Igual 'configmap.json: env.cliente en PRE, estado a mano' 'a mano' "$(@($v | Where-Object { $_.variable -ceq 'env.cliente' })[0].estado)"
  Igual 'configmap.json: el secreto sigue secreto' 'secreto' "$(@($v | Where-Object { $_.variable -ceq 'env.url-auth-clave' })[0].estado)"
  Igual 'configmap.json: lo del inventario sigue valor' 'valor' "$(@($v | Where-Object { $_.variable -ceq 'env.ruta-entrada' })[0].estado)"
}

# El escenario de siempre con PRO sin carpeta en el inventario (y DES, como siempre): la IA deja <PENDIENTE> en todo PRO.
function Escenario-Pro([string]$Nombre) {
  $e = Nuevo-Escenario $Nombre
  Remove-Item -LiteralPath (Join-Path $e.Inv 'PRO') -Recurse -Force
  Planes-Buenos $e
  $pares = [ordered]@{}
  foreach ($k in $ParesBuenos.Keys) { $pares[$k] = $ParesBuenos[$k] }
  $pares['env.cliente'] = 'ninguna'   # su clave solo estaba en el inventario de PRO
  Plan $e 'configmap-variables-1' $null (Respuesta-Variables $pares)
  Plan $e 'configmap-entorno-pro' (Ficheros-Entorno 'pro' (Ficheros-Referencia) $Valores['des'])
  return $e
}

$Pruebas['m115 (e) -ConfigMapSinInventario: un entorno pro sin inventario no toma valores de otro (queda <PENDIENTE>, con el aviso en consola y en PENDIENTE.md); DES, que no es pro, los toma como hoy y su tabla no dice a mano'] = {
  $e = Escenario-Pro 'm115-e'
  $x = Corre $e @() 'pre'
  Igual 'sale con 0' 0 $x.R.Codigo
  $f = Frase-SinTomar 'pro'
  Comprueba 'la consola dice que PRO no toma valores de otro entorno' ($x.Consola.Contains($f)) $x.Consola
  Igual 'y lo dice una vez' 1 ([regex]::Matches($x.Consola, [regex]::Escape($f))).Count
  $lp = Lineas-Destino $e 'config/pro/variables'
  foreach ($k in @('ruta-entrada', 'lote-pedidos-endpoint', 'reintentos', 'url-auth')) {
    Comprueba "pro: $k sigue <PENDIENTE>" ($lp -ccontains "pfx.variables.env.$k=<PENDIENTE>") (Lee-Destino $e 'config/pro/variables')
  }
  $ld = Lineas-Destino $e 'config/des/variables'
  Comprueba 'des (no es pro): ruta-entrada toma el valor de PRE, como hoy' ($ld -ccontains 'pfx.variables.env.ruta-entrada=/data/pre/entrada') (Lee-Destino $e 'config/des/variables')
  Comprueba 'des: y url-auth tambien' ($ld -ccontains 'pfx.variables.env.url-auth=https://auth.pre.acme.test/token')
  $lista = @((Json-Datos $e).sinInventario.lista)
  Comprueba 'configmap.json: hay puestos y todos son de des' ($lista.Count -gt 0 -and @($lista | Where-Object { $_.entorno -cne 'des' }).Count -eq 0) (($lista | ForEach-Object { "$($_.entorno):$($_.fichero)" }) -join ' ')
  $p = Pendiente $e
  Comprueba 'PENDIENTE.md: Entorno PRO lleva la misma frase' ((Seccion $p 'Entorno PRO').Contains($f)) $p
  Comprueba 'y Entorno DES no' (-not (Seccion $p 'Entorno DES').Contains($f))
  Comprueba 'y Entorno DES dice que toma los valores de PRE como hoy' ((Seccion $p 'Entorno DES').Contains($FraseDesFuente)) (Seccion $p 'Entorno DES')
  Igual 'DES: lo que puso el script no es a mano: la tabla sigue pendiente' 'pendiente' (Estado-Tabla $p 'des' 'env.ruta-entrada')
  Igual 'PRO: la tabla sigue pendiente' 'pendiente' (Estado-Tabla $p 'pro' 'env.ruta-entrada')
  $y = Corre $e
  Comprueba 'sin -ConfigMapSinInventario no hay aviso de pro' (-not $y.Consola.Contains($f)) $y.Consola
}

$Pruebas['m115 (e2) Set-SinInventarioConfigMap: pro, prod y produccion (con cualquier mayuscula) sin inventario no toman nada y avisan; cert y otro nombre parecido (proxy, preprod) siguen tomando'] = {
  $r = Join-Path $Dir 'm115-e2'
  if (Test-Path -LiteralPath $r) { Remove-Item -LiteralPath $r -Recurse -Force }
  Escribe $r 'config/pre/variables' "uno=a`n"
  $sin = @('pro', 'PROD', 'Produccion', 'cert', 'proxy', 'preprod')
  foreach ($s in $sin) { Escribe $r "config/$s/variables" "uno=<PENDIENTE>`n" }
  $script:CmSecretos.Clear()
  $todo = @(Set-SinInventarioConfigMap $r 'pre' (Inv-Falso @('pre') $sin) @() @() *>&1)
  $res = @($todo | Where-Object { $_ -is [System.Management.Automation.PSCustomObject] })
  $txt = ((@($todo | Where-Object { $_ -isnot [System.Management.Automation.PSCustomObject] }) | ForEach-Object { "$_" }) -join "`n")
  Igual 'toman cert, proxy y preprod (en el orden del inventario)' 'cert,proxy,preprod' (($res | ForEach-Object { $_.entorno }) -join ',')
  foreach ($s in @('pro', 'PROD', 'Produccion')) {
    Igual "$s no se toca" "uno=<PENDIENTE>`n" (Lee $r "config/$s/variables")
    Comprueba "$s avisa" ($txt.Contains((Frase-SinTomar $s))) $txt
  }
  foreach ($s in @('cert', 'proxy', 'preprod')) {
    Igual "$s toma el valor" "uno=a`n" (Lee $r "config/$s/variables")
    Comprueba "$s no avisa de eso" (-not $txt.Contains((Frase-SinTomar $s))) $txt
  }
}

$Pruebas['m115 (f) Set-Excluidos: sin lineas anade .rescate/, target/ y migracion-*/ como siempre (byte a byte, sin repetir); con lineas anade solo esas, una vez'] = {
  $nuevo = {
    param($nombre)
    $d = Join-Path $Dir $nombre
    if (Test-Path -LiteralPath $d) { Remove-Item -LiteralPath $d -Recurse -Force }
    [void](New-Item -ItemType Directory -Path $d -Force)
    [void](GitEn $d @('init', '-q'))
    return $d
  }
  $r = & $nuevo 'm115-f1'
  $base = Exclude-De $r
  Set-Excluidos $r
  $uno = $base + "`n.rescate/`ntarget/`n" + "`nmigracion-*/`n"
  Igual 'sin lineas: lo de siempre, byte a byte' $uno (Exclude-De $r)
  Set-Excluidos $r
  Igual 'una segunda llamada no cambia nada' $uno (Exclude-De $r)
  $r2 = & $nuevo 'm115-f2'
  $base2 = Exclude-De $r2
  [System.IO.File]::AppendAllText((Join-Path $r2 '.git/info/exclude'), "`n.rescate/`ntarget/`n")
  Set-Excluidos $r2
  Igual 'con .rescate/ ya puesto: solo anade migracion-*/' ($base2 + "`n.rescate/`ntarget/`n" + "`nmigracion-*/`n") (Exclude-De $r2)
  $r3 = & $nuevo 'm115-f3'
  $base3 = Exclude-De $r3
  Set-Excluidos $r3 @('PENDIENTE.md')
  Igual 'con una linea: solo esa (ni .rescate/ ni target/ ni migracion-*/)' ($base3 + "`nPENDIENTE.md`n") (Exclude-De $r3)
  Set-Excluidos $r3 @('PENDIENTE.md')
  Igual 'repetida: no cambia' ($base3 + "`nPENDIENTE.md`n") (Exclude-De $r3)
  Set-Excluidos $r3 @('PENDIENTE.md', 'otra.txt')
  Igual 'con dos, una ya puesta: anade solo la que falta' ($base3 + "`nPENDIENTE.md`n" + "`notra.txt`n") (Exclude-De $r3)
  $r4 = & $nuevo 'm115-f4'
  [System.IO.File]::AppendAllText((Join-Path $r4 '.git/info/exclude'), "PENDIENTE.md`r`n")
  $crlf = Exclude-De $r4
  Set-Excluidos $r4 @('PENDIENTE.md')
  Igual 'la linea puesta con CRLF cuenta como puesta' $crlf (Exclude-De $r4)
}

$Pruebas['m115 (g) migracion.ps1 (llamada a Set-Excluidos): el exclude del migrado queda con .rescate/, target/ y migracion-*/ una vez, como siempre'] = {
  $e = Migra-Escenario 'm115-g'
  $base = Exclude-De $e.Migrado
  $r = Migra-C9 $e @('-ConfigMap', '-Inventario', $e.Inv, '-ConfigMapReferencia', $e.Ref)
  Igual 'sale con 0' 0 $r.Codigo
  $esperado = $base + "`n.rescate/`ntarget/`n" + "`nmigracion-*/`n"
  Igual 'exclude: lo de antes y las tres lineas, byte a byte' $esperado (Exclude-De $e.Migrado)
  $r2 = Migra-C9 $e @('-ConfigMap')
  Igual 'relanzar sale con 0' 0 $r2.Codigo
  Igual 'y no lo cambia' $esperado (Exclude-De $e.Migrado)
}

$Pruebas['m115 (h) sin -ConfigMapSinInventario: para un entorno pro sin inventario la consola dice que pida sus valores y no sugiere el parametro; DES (no es pro) sigue con la sugerencia de hoy'] = {
  $e = Escenario-Pro 'm115-h'
  $x = Corre $e
  Igual 'sale con 0' 0 $x.R.Codigo
  $pide = 'PRO no tiene inventario: pide sus valores (produccion nunca toma los de otro entorno).'
  Comprueba 'PRO: la consola dice que pida sus valores' ($x.Consola.Contains($pide)) $x.Consola
  Comprueba 'y va despues del resumen' ($x.Consola.IndexOf($pide) -gt $x.Consola.IndexOf('Repo de configmap hecho')) $x.Consola
  Comprueba 'PRO: no sugiere -ConfigMapSinInventario' (-not $x.Consola.Contains('PRO no tiene inventario: si usa los valores de otro entorno')) $x.Consola
  Comprueba 'DES: sigue con la sugerencia de hoy' ($x.Consola.Contains($AvisoDes)) $x.Consola
  Igual 'DES: la sugerencia sale una vez' 1 ([regex]::Matches($x.Consola, [regex]::Escape('relanza con -ConfigMapSinInventario'))).Count
  $y = Corre $e @() 'pre'
  Comprueba 'con -ConfigMapSinInventario no sale ni lo uno ni lo otro (como hoy: solo el aviso de pro de m115 (e))' (-not $y.Consola.Contains('pide sus valores (produccion') -and -not $y.Consola.Contains('relanza con -ConfigMapSinInventario')) $y.Consola
}

# ---- cierre-config: comprobaciones sin IA (avisos en configmap.json, PENDIENTE.md y consola; nunca cambian el codigo de salida) ----
$TituloCompr = 'Comprobaciones sin IA'
function Json-Compr($E) { return (Lee-Json (Join-Path $E.Datos 'comprobaciones-configmap.json')) }
function Avisos-De($E, [string]$Tipo = '') {
  $c = @((Json-Compr $E).comprobaciones | Where-Object { $_ })
  if ($Tipo) { $c = @($c | Where-Object { $_.tipo -ceq $Tipo }) }
  return $c
}
function Claves-De($Avisos, [string]$Campo = 'clave') { return (@($Avisos | ForEach-Object { $_.$Campo }) -join ',') }
function Entornos-De($Aviso) { return (@($Aviso.entornos) -join ',') }
# Lo que el inventario del escenario lleva de mas en la carpeta $Env (PRE, PRO).
function Anade-Inventario($E, [string]$Env, [string]$Extra) { Anade-Linea $E.Inv "$Env/app.properties" $Extra }
# Los valores de $Valores[$Env] con los cambios de $Cambios (variable -> valor).
function Valores-Con([string]$Env, [hashtable]$Cambios) {
  $v = [ordered]@{}
  foreach ($k in $Valores[$Env].Keys) { $v[$k] = $Valores[$Env][$k] }
  foreach ($k in $Cambios.Keys) { $v[$k] = $Cambios[$k] }
  return $v
}

$JavaCierre = @'
package acme;
import org.springframework.beans.factory.annotation.Value;
public class Servicio {
  @Value("${env.ruta-entrada}") String a;
  @Value("${env.solo-en-dos}") String b;
  @Value("${env.nadie}") String c;
  @Value("${env.con-defecto:5}") String d;
  @Value("${lote.entrada}") String e;
  @Value("${lote.relajada}") String f;
  String g = System.getenv("ENV_NADIE_GETENV");
  String h = System.getenv("ENV_EXACTA");
}
'@

$Pruebas['cierre (a1) codigo-sin-valor: un ${k} de @Value (sin defecto) o un getenv que no es propiedad del migrado ni variable del configmap en todos los entornos avisa con fichero:linea y los entornos que faltan; lo demas no'] = {
  $e = Nuevo-Escenario 'cierre-a1'
  Escribe $e.Migrado 'src/main/java/acme/Servicio.java' $JavaCierre
  Planes-Buenos $e
  $extra = "pfx.variables.LOTE_RELAJADA=1`npfx.variables.ENV_EXACTA=1`n"
  Plan-Lineas $e @{ des = ("pfx.variables.env.solo-en-dos=1`n" + $extra); pre = ("pfx.variables.env.solo-en-dos=1`n" + $extra); pro = $extra }
  $x = Corre $e
  Igual 'sale con 0' 0 $x.R.Codigo
  $a = @(Avisos-De $e 'codigo-sin-valor')
  Igual 'avisa de estas tres, en el orden del codigo (no de env.con-defecto, lote.entrada, lote.relajada ni ENV_EXACTA)' 'env.solo-en-dos,env.nadie,ENV_NADIE_GETENV' (Claves-De $a)
  Igual 'env.solo-en-dos solo falta en pro' 'pro' (Entornos-De $a[0])
  Igual 'env.nadie falta en los tres' 'des,pre,pro' (Entornos-De $a[1])
  Igual 'con su fichero y su linea' 'src/main/java/acme/Servicio.java:6' "$($a[1].fichero):$($a[1].linea)"
  Igual 'el getenv, en su linea' 10 $a[2].linea
  Igual 'la variable que falta' 'env.nadie' $a[1].variable
  Igual 'ninguna otra comprobacion avisa (lo que lee el codigo no sobra)' 3 @(Avisos-De $e).Count
}

$Pruebas['cierre (b1) inventario-sin-destino: una clave del inventario sin pareja, que no es propiedad del migrado ni exenta, avisa con sus entornos; el valor de un secreto no sale'] = {
  $e = Nuevo-Escenario 'cierre-b1'
  Planes-Buenos $e
  Anade-Inventario $e 'PRE' "huerfana.clave=1`nlote.endpoint=https://x.acme.test`nlote.precios.viejo=1`nsecreta.password=SECRETO-HUERFANO-9"
  Anade-Inventario $e 'PRO' 'otra.huerfana=zz'
  $x = Corre $e
  Igual 'sale con 0' 0 $x.R.Codigo
  $a = @(Avisos-De $e 'inventario-sin-destino')
  Igual 'avisa de las tres sin destino (lote.endpoint es propiedad del migrado, lote.precios.viejo esta exenta y las seis emparejadas tienen variable)' 'huerfana.clave,otra.huerfana,secreta.password' (Claves-De $a)
  Igual 'huerfana.clave esta en pre' 'pre' (Entornos-De $a[0])
  Igual 'otra.huerfana esta en pro' 'pro' (Entornos-De $a[1])
  Igual 'el valor del secreto sin pareja no sale en ningun sitio' 0 (Sale-Valor $e 'SECRETO-HUERFANO-9' $x.Consola)
}

$Pruebas['cierre (b3) inventario-sin-destino: una clave que el migrado lee como variable (env.<clave>, sin pareja de la IA) no avisa: su valor lo mira codigo-sin-valor'] = {
  $e = Nuevo-Escenario 'cierre-b3' @{ Yml = ($YmlBase + "`nnegocio:`n  uri: `${env.huerfana.clave}`n") }
  $nuevas = @('env.huerfana.clave')
  Planes-Buenos $e $nuevas
  $p = [ordered]@{}
  foreach ($k in $ParesBuenos.Keys) { $p[$k] = $ParesBuenos[$k] }
  foreach ($k in $nuevas) { $p[$k] = 'ninguna' }
  Plan $e 'configmap-variables-1' $null (Respuesta-Variables $p)
  Anade-Inventario $e 'PRE' "huerfana.clave=1`notra.huerfana=2"
  $x = Corre $e
  Igual 'sale con 0' 0 $x.R.Codigo
  Igual 'solo avisa de otra.huerfana' 'otra.huerfana' (Claves-De @(Avisos-De $e 'inventario-sin-destino'))
}

$Pruebas['cierre (b4) inventario-sin-destino: solo avisa una a una de las claves que el original lee (codigo, sus propiedades, getenv, prefijos y las de Spring); las demas van en un aviso con cuantas son'] = {
  $e = Nuevo-Escenario 'cierre-b4'
  Planes-Buenos $e
  Escribe $e.Original 'src/main/java/acme/Viejo.java' "package acme;`n@ConfigurationProperties(prefix = `"leida.prefijo`")`npublic class Viejo {`n  @Value(`"`${leida.valor}`") String a;`n  String b = System.getenv(`"LEIDA_ENV_VAR`");`n}`n"
  Escribe $e.Original 'src/main/resources/application.properties' "del.original=7`nnegocio.url=`${url.negocio}`n"
  $relleno = (1..10 | ForEach-Object { 'relleno.k{0:d2}=1' -f $_ }) -join "`n"
  Anade-Inventario $e 'PRE' ("huerfana.clave=1`nleida.valor=2`nleida.prefijo.x=3`nspring.data.base.uri=4`nleida.env.var=5`ndel.original=6`nurl.negocio=8`nmas.huerfana=9`n" + $relleno)
  Anade-Inventario $e 'PRO' 'otra.huerfana=zz'
  $x = Corre $e
  Igual 'sale con 0' 0 $x.R.Codigo
  $a = @(Avisos-De $e 'inventario-sin-destino')
  Igual 'una a una, las que lee el original' 'del.original,leida.env.var,leida.prefijo.x,leida.valor,spring.data.base.uri,url.negocio' (Claves-De @($a | Where-Object { $_.clave }))
  $resto = @($a | Where-Object { -not $_.clave })
  Igual 'y un solo aviso con las demas' 1 $resto.Count
  Igual 'con cuantas son y las diez primeras' '13 claves del inventario que el original no lee (ni su codigo ni sus propiedades): no se comprueban una a una (huerfana.clave, mas.huerfana, otra.huerfana, relleno.k01, relleno.k02, relleno.k03, relleno.k04, relleno.k05, relleno.k06, relleno.k07 y 3 mas)' $resto[0].mensaje
}

$Pruebas['cierre (b5) inventario-sin-destino: si el original no tiene codigo en src/main/java no se filtra nada'] = {
  $e = Nuevo-Escenario 'cierre-b5'
  Planes-Buenos $e
  Escribe $e.Original 'pom.xml' "<project/>`n"
  Escribe $e.Original 'src/main/resources/application.properties' "otra.cosa=1`n"
  Anade-Inventario $e 'PRE' "huerfana.clave=1`notra.huerfana=2"
  $x = Corre $e
  Igual 'sale con 0' 0 $x.R.Codigo
  Igual 'avisa de las dos, una a una' 'huerfana.clave,otra.huerfana' (Claves-De @(Avisos-De $e 'inventario-sin-destino'))
}

$Pruebas['cierre (b2) inventario-sin-destino: si la IA no empareja ninguna variable no se comprueba y sale un solo aviso'] = {
  $e = Nuevo-Escenario 'cierre-b2'
  $sinSecreta = @('env.cliente', 'env.lote-pedidos-endpoint', 'env.reintentos', 'env.ruta-entrada', 'env.url-auth')
  Planes-Buenos $e $sinSecreta
  $n = [ordered]@{}
  foreach ($k in $ParesBuenos.Keys) { $n[$k] = 'ninguna' }
  Plan $e 'configmap-variables-1' $null (Respuesta-Variables $n)
  $x = Corre $e
  Igual 'sale con 0' 0 $x.R.Codigo
  $a = @(Avisos-De $e 'inventario-sin-destino')
  Igual 'un solo aviso' 1 $a.Count
  Igual 'dice que no se comprueba' 'sin emparejar: no se comprueba' $a[0].mensaje
  Igual 'sin clave' '' $a[0].clave
}

$Pruebas['cierre (c0) tabla: el valor de una ruta del inventario que empieza por barras lleva una sola; lo demas queda como esta'] = {
  $inv = [pscustomobject]@{ Tiene = $true; Claves = (New-Object 'System.Collections.Generic.Dictionary[string,string]') }
  $inv.Claves['a'] = '///data/x'
  $inv.Claves['b'] = '//srv/x'
  $inv.Claves['c'] = '/data/x'
  $inv.Claves['d'] = 'data//x'
  $inv.Claves['e'] = 'sftp:///x'
  $vars = @('a', 'b', 'c', 'd', 'e') | ForEach-Object { [pscustomobject]@{ variable = $_ } }
  $pares = @{ a = 'a'; b = 'b'; c = 'c'; d = 'd'; e = 'e' }
  $t = @(Get-TablaEntornoConfigMap $vars $pares @{} $inv)
  Igual 'tres barras' '/data/x' $t[0].valor
  Igual 'dos barras' '/srv/x' $t[1].valor
  Igual 'una barra' '/data/x' $t[2].valor
  Igual 'barras en medio no se tocan' 'data//x' $t[3].valor
  Igual 'ni las de un esquema' 'sftp:///x' $t[4].valor
}

$Pruebas['cierre (c1) ruta-sftp: una ruta del inventario con /// sale con una barra: la tarea la da por buena, el prompt dice /x y no hay aviso'] = {
  $e = Nuevo-Escenario 'cierre-c1'
  Escribe $e.Inv 'PRE/app.properties' ((Lee $e.Inv 'PRE/app.properties').Replace('ruta.entrada=/data/pre/entrada', 'ruta.entrada=///data/pre/entrada'))
  Planes-Buenos $e
  $x = Corre $e
  Igual 'sale con 0' 0 $x.R.Codigo
  Igual 'la tarea de pre queda hecha' 'hecha' (Tarea-Guardada $e 'configmap-entorno-pre').estado
  $p = Prompt-De $e 'configmap-entorno-pre'
  Comprueba 'el prompt le dice /data/pre/entrada' ($p.Contains('- env.ruta-entrada = /data/pre/entrada')) (Cola $p)
  Comprueba 'y no lleva ///' (-not $p.Contains('///data'))
  Igual 'sin avisos de ruta-sftp' 0 @(Avisos-De $e 'ruta-sftp').Count
  $pre = @((Json-Datos $e).entornos | Where-Object { $_.nombre -ceq 'pre' })[0]
  Igual 'configmap.json guarda el valor con una barra' '/data/pre/entrada' @($pre.variables | Where-Object { $_.variable -ceq 'env.ruta-entrada' })[0].valor
}

$Pruebas['cierre (c2) ruta-sftp: un valor con // al principio o distinto del esperado avisa con su fichero y linea; el que ya vale no'] = {
  $e = Nuevo-Escenario 'cierre-c2'
  Escribe $e.Inv 'PRE/app.properties' ((Lee $e.Inv 'PRE/app.properties').Replace('ruta.entrada=/data/pre/entrada', 'ruta.entrada=//data/pre/entrada'))
  Planes-Buenos $e
  $f = Ficheros-Entorno 'pre' (Ficheros-Referencia) (Valores-Con 'pre' @{ 'env.ruta-entrada' = '///data/pre/entrada' })
  Plan $e 'configmap-entorno-pre' $f
  Plan $e 'configmap-entorno-pro' (Ficheros-Entorno 'pro' (Ficheros-Referencia) (Valores-Con 'pro' @{ 'env.ruta-entrada' = '/data/pro/entrada/extra' }))
  $x = Corre $e
  Igual 'sale con 0' 0 $x.R.Codigo
  Igual 'las dos tareas quedan hechas' 'hecha,hecha' ((Tarea-Guardada $e 'configmap-entorno-pre').estado + ',' + (Tarea-Guardada $e 'configmap-entorno-pro').estado)
  $a = @(Avisos-De $e 'ruta-sftp')
  Igual 'avisa de pre y de pro (des no tiene inventario)' 'pre,pro' (@($a | ForEach-Object { Entornos-De $_ }) -join ',')
  Igual 'la variable' 'env.ruta-entrada' $a[0].variable
  Igual 'la clave del inventario' 'ruta.entrada' $a[0].clave
  Igual 'fichero y linea de pre' ('config/pre/variables:' + (Numero-Linea $e 'config/pre/variables' 'pfx.variables.env.ruta-entrada=')) "$($a[0].fichero):$($a[0].linea)"
  Comprueba 'pre: dice que lleva // al principio' ($a[0].mensaje.Contains('al principio')) $a[0].mensaje
  Comprueba 'pro: dice que es otro valor' ($a[1].mensaje.Contains('otro valor')) $a[1].mensaje
}

$YmlFijo = @'
max:
  reintentos: 3
  otro: ${lote.entrada}
igual:
  valor: 7
url:
  auth:
    clave: fijo
'@

$Pruebas['cierre (d1) fijo-pre-pro: una clave del inventario con valores distintos que el migrado fija sin ${...} avisa; con ${...} o con el mismo valor no; ningun valor sale'] = {
  $yml = $YmlBase + "`n" + $YmlFijo
  $e = Nuevo-Escenario 'cierre-d1' @{ Yml = $yml }
  Planes-Buenos $e
  Anade-Inventario $e 'PRE' "max.otro=a`nigual.valor=7"
  Anade-Inventario $e 'PRO' "max.otro=b`nigual.valor=7"
  $x = Corre $e
  Igual 'sale con 0' 0 $x.R.Codigo
  $a = @(Avisos-De $e 'fijo-pre-pro')
  Igual 'avisa de max.reintentos y de url.auth.clave (no de max.otro, que lleva ${, ni de igual.valor, que vale lo mismo)' 'max.reintentos,url.auth.clave' (Claves-De $a)
  Igual 'los entornos con valores distintos' 'pre,pro' (Entornos-De $a[0])
  $linea = [array]::IndexOf(@($yml -split '\r?\n'), '  reintentos: 3') + 1
  Igual 'el fichero y la linea donde el migrado lo fija' "src/main/resources/application.yml:$linea" "$($a[0].fichero):$($a[0].linea)"
  Comprueba 'el mensaje dice que en pro se quedaria con el valor fijo' ($a[0].mensaje.Contains('en pro se quedar' + [char]0xED + 'a con el valor fijo')) $a[0].mensaje
  Igual 'el valor de los secretos no sale en ningun sitio (pre)' 0 (Sale-Valor $e $SecretoPre $x.Consola)
  Igual 'ni el de pro' 0 (Sale-Valor $e $SecretoPro $x.Consola)
  Igual 'solo esos dos avisos' 2 @(Avisos-De $e).Count
}

$JavaLee = @'
package acme;
public class Lector {
  @Value("${env.leida:x}") String a;
}
'@

$Pruebas['cierre (e1) sobra: una variable del configmap que ni el migrado ni el codigo leen ni la referencia pone avisa con sus entornos; una de la plataforma o una que lee el codigo (aunque tenga defecto) no'] = {
  $e = Nuevo-Escenario 'cierre-e1'
  Escribe $e.Migrado 'src/main/java/acme/Lector.java' $JavaLee
  Planes-Buenos $e
  Plan-Lineas $e @{ des = "pfx.variables.env.environment=des`npfx.variables.env.leida=1`n"; pre = "pfx.variables.env.huerfana=1`n"; pro = "pfx.variables.env.huerfana=1`n" }
  $x = Corre $e
  Igual 'sale con 0' 0 $x.R.Codigo
  $a = @(Avisos-De $e 'sobra')
  Igual 'avisa solo de env.huerfana' 'env.huerfana' (Claves-De $a 'variable')
  Igual 'en pre y pro' 'pre,pro' (Entornos-De $a[0])
  Igual 'ninguna otra comprobacion avisa' 1 @(Avisos-De $e).Count
}

$YmlRutas = @'
file:
  input: ${env.file-input:./in}
  output: .
  backup: C:\datos\copia
  tmp: /tmp/lote
  dir-salida: ${env.dir-salida:/data/salida}
  dir-copia: ${env.dir-copia:/data/copia}
salida:
  out: ./x
sftp:
  input-dir: .
  remote:
    path-out: ${env.sftp-path-out:./out}
'@

$Pruebas['cierre (f1) ruta-local: una propiedad de carpeta con defecto ., ./, C: o \ avisa; si el configmap pone su variable y la referencia no, tambien; con buen defecto, o la referencia la pone, o sin nombre de carpeta, no'] = {
  $e = Nuevo-Escenario 'cierre-f1' @{ Yml = ($YmlBase + "`n" + $YmlRutas) }
  $nuevas = @('env.file-input', 'env.dir-salida', 'env.dir-copia', 'env.sftp-path-out')
  Anade-Linea $e.Ref 'config/pre/variables' 'pfx.variables.env.dir-copia=x'
  Planes-Buenos $e $nuevas
  $p = [ordered]@{}
  foreach ($k in $ParesBuenos.Keys) { $p[$k] = $ParesBuenos[$k] }
  foreach ($k in $nuevas) { $p[$k] = 'ninguna' }
  Plan $e 'configmap-variables-1' $null (Respuesta-Variables $p)
  $x = Corre $e
  Igual 'sale con 0' 0 $x.R.Codigo
  Igual 'ninguna tarea atascada' 0 $x.R.Atascadas
  $a = @(Avisos-De $e 'ruta-local')
  Igual 'avisa de estas cinco, en el orden del migrado (las del SFTP o remotas no son locales: ni su defecto . ni que la referencia no las ponga)' 'file.input,file.input,file.output,file.backup,file.dir-salida' (Claves-De $a)
  Comprueba 'file.input: su defecto no es una carpeta del contenedor' ($a[0].mensaje.Contains('por defecto no es una carpeta del contenedor')) $a[0].mensaje
  Igual 'y su variable' 'env.file-input' $a[0].variable
  Comprueba 'file.input: tambien la referencia no la pone' ($a[1].mensaje.Contains('la referencia no la pone: qu' + [char]0xED + 'tala del configmap')) $a[1].mensaje
  Igual 'en los tres entornos' 'des,pre,pro' (Entornos-De $a[1])
  Comprueba 'file.output: defecto .' ($a[2].mensaje.Contains('por defecto no es una carpeta del contenedor')) $a[2].mensaje
  Comprueba 'file.backup: defecto con unidad y \' ($a[3].mensaje.Contains('por defecto no es una carpeta del contenedor')) $a[3].mensaje
  Comprueba 'file.dir-salida: la referencia no la pone' ($a[4].mensaje.Contains('la referencia no la pone')) $a[4].mensaje
  Igual 'con su fichero y linea' 'src/main/resources/application.yml' $a[0].fichero
}

$Pruebas['cierre (g1) configmap.json y comprobaciones-configmap.json: cada variable de un entorno lleva su valor ((secreto) la secreta, ninguno la pendiente); sin avisos no hay seccion y la consola dice 0'] = {
  $e = Nuevo-Escenario 'cierre-g1'
  Planes-Buenos $e
  $x = Corre $e
  Igual 'sale con 0' 0 $x.R.Codigo
  $j = Json-Datos $e
  $pre = @($j.entornos | Where-Object { $_.nombre -ceq 'pre' })[0]
  $fila = { param($n) @($pre.variables | Where-Object { $_.variable -ceq $n })[0] }
  Igual 'una variable con valor' '/data/pre/entrada' (& $fila 'env.ruta-entrada').valor
  Igual 'una secreta' '(secreto)' (& $fila 'env.url-auth-clave').valor
  Igual 'una pendiente: estado pendiente' 'pendiente' (& $fila 'env.cliente').estado
  Comprueba 'y sin campo valor' ($null -eq (& $fila 'env.cliente').PSObject.Properties['valor'])
  $des = @($j.entornos | Where-Object { $_.nombre -ceq 'des' })[0]
  Igual 'des (sin inventario): ninguna lleva valor salvo la secreta' '(secreto)' (@($des.variables | Where-Object { $null -ne $_.PSObject.Properties['valor'] } | ForEach-Object { $_.valor }) -join ',')
  Igual 'el valor del secreto no sale en ningun sitio' 0 (Sale-Valor $e $SecretoPre $x.Consola)
  Comprueba 'configmap.json no lleva la lista de comprobaciones' ($null -eq $j.PSObject.Properties['comprobaciones'])
  $c = Json-Compr $e
  Comprueba 'comprobaciones-configmap.json lleva el destino, la hora y una lista vacia' ($c.destino -ceq $e.Destino -and [System.IO.File]::ReadAllText((Join-Path $e.Datos 'comprobaciones-configmap.json')).Contains('"cuando": "20') -and $null -ne $c.PSObject.Properties['comprobaciones'] -and @($c.comprobaciones | Where-Object { $_ }).Count -eq 0)
  Comprueba 'PENDIENTE.md no tiene la seccion' ((Pendiente $e) -notmatch ('(?m)^## ' + $TituloCompr))
  Comprueba 'la consola dice 0 avisos' ($x.Consola.Contains('Comprobaciones sin IA: 0 avisos.')) $x.Consola
}

$Pruebas['cierre (h1) avisos: 12 avisos salen en comprobaciones-configmap.json, en PENDIENTE.md y en pantalla (10 y "y 2 mas"); no cambian el codigo de salida ni las tareas; relanzar da lo mismo'] = {
  $e = Nuevo-Escenario 'cierre-h1'
  $java = "package acme;`npublic class Muchas {`n" + ((1..12 | ForEach-Object { '  @Value("${env.faltaN}") String vN;'.Replace('N', "$_") }) -join "`n") + "`n}`n"
  Escribe $e.Migrado 'src/main/java/acme/Muchas.java' $java
  Planes-Buenos $e
  $x = Corre $e
  Igual 'sale con 0' 0 $x.R.Codigo
  Igual 'sin tareas atascadas' 0 $x.R.Atascadas
  Igual 'doce avisos en comprobaciones-configmap.json' 12 @(Avisos-De $e).Count
  Comprueba 'la consola cuenta 12' ($x.Consola.Contains('Comprobaciones sin IA: 12 avisos (PENDIENTE.md)')) $x.Consola
  Igual 'y ensena 10' 10 ([regex]::Matches($x.Consola, '(?m)^  - codigo-sin-valor: ')).Count
  Comprueba 'y dice y 2 mas' ($x.Consola.Contains('y 2 mas')) $x.Consola
  $p = Pendiente $e
  Igual 'PENDIENTE.md: una linea por aviso' 12 ([regex]::Matches((Seccion $p $TituloCompr), '(?m)^- codigo-sin-valor: ')).Count
  Comprueba 'la seccion va despues de las tareas atascadas y antes de los ficheros cambiados' ((Titulos $p).Contains('Tareas atascadas | ' + $TituloCompr + ' | Ficheros que has cambiado')) (Titulos $p)
  $h1 = Hashes-Destino $e
  $y = Corre $e
  Igual 'relanzar: sale con 0' 0 $y.R.Codigo
  Igual 'mismos ficheros' $h1 (Hashes-Destino $e)
  Igual 'y los mismos doce avisos' 12 @(Avisos-De $e).Count
}

$Pruebas['cierre (i1) avisos: si una comprobacion falla, la fase sigue con 0, avisa en la consola y deja su fichero y PENDIENTE.md sin avisos'] = {
  $e = Nuevo-Escenario 'cierre-i1'
  Planes-Buenos $e
  function Get-LecturasCodigoConfigMap { throw 'roto a proposito' }
  $x = Corre $e
  Igual 'sale con 0' 0 $x.R.Codigo
  Comprueba 'la consola lo dice' ($x.Consola.Contains('roto a proposito')) $x.Consola
  Igual 'su fichero sin avisos' 0 @(Avisos-De $e).Count
  Comprueba 'PENDIENTE.md existe' (Existe-Destino $e 'PENDIENTE.md')
}

# Un repo de configmap que ya existe y no es de esta herramienta: la fase para con 1 como hoy, y las comprobaciones solo lo leen.
function Nuevo-Existente($E) {
  Escribe $E.Destino 'config/pre/variables' "pfx.variables.env.ruta-entrada=/data/pre/entrada`n"
  Escribe $E.Destino 'config/pro/variables' "pfx.variables.env.ruta-entrada=/data/pro/entrada`n"
  Escribe $E.Destino 'README.md' "de otro`n"
}
function Hash-Fichero($Ruta) { return (Get-HashFicheroConfigMap $Ruta) }

$Pruebas['cierre (j1) Ya existe: la fase para con 1 sin tocar la carpeta, pero las comprobaciones corren, dejan su fichero y salen en pantalla; sin configmap.json previo no hay pares'] = {
  $e = Nuevo-Escenario 'cierre-j1'
  Escribe $e.Migrado 'src/main/java/acme/Servicio.java' $JavaCierre
  Nuevo-Existente $e
  $antes = Hashes-Destino $e
  $x = Corre $e
  Igual 'sale con 1, como hoy' 1 $x.R.Codigo
  Igual 'la ruta es la del repo que ya estaba' $e.Destino $x.R.Ruta
  Comprueba 'dice Ya existe y que no ha tocado nada' ($x.Consola.Contains('Ya existe') -and $x.Consola.Contains('No he tocado nada')) $x.Consola
  Igual 'la carpeta, con los mismos ficheros y los mismos hash (ni PENDIENTE.md ni .rescate)' $antes (Hashes-Destino $e)
  Igual 'ningun fichero mas en la carpeta' 3 @(Get-FicherosSinGit $e.Destino @('.git')).Count
  Igual 'ni llamadas a Copilot' 0 @(Llamadas-De $e).Count
  Comprueba 'no escribe configmap.json' (-not (Test-Path -LiteralPath (Join-Path $e.Datos 'configmap.json')))
  $c = Json-Compr $e
  Igual 'comprobaciones-configmap.json lleva el destino' $e.Destino $c.destino
  $a = @(Avisos-De $e 'codigo-sin-valor')
  Igual 'avisa de lo que lee el codigo y la carpeta no pone' 'env.ruta-entrada,env.solo-en-dos,env.nadie,lote.relajada,ENV_NADIE_GETENV,ENV_EXACTA' (Claves-De $a)
  Igual 'env.ruta-entrada solo falta en des (no tiene carpeta)' 'des' (Entornos-De $a[0])
  Igual 'las demas faltan en los tres' 'des,pre,pro' (Entornos-De $a[1])
  Igual 'sin parejas: un solo aviso de inventario-sin-destino' 'sin emparejar: no se comprueba' (Claves-De (Avisos-De $e 'inventario-sin-destino') 'mensaje')
  Igual 'y nada mas' 7 @(Avisos-De $e).Count
  Comprueba 'la consola cuenta los avisos' ($x.Consola -match 'Comprobaciones sin IA: \d+ avisos \(PENDIENTE.md\)') $x.Consola
}

$Pruebas['cierre (j2) Ya existe: con el configmap.json de una pasada anterior lee de ahi los pares; sin tocar la carpeta, configmap.json ni las llamadas'] = {
  $e = Nuevo-Escenario 'cierre-j2'
  Escribe $e.Migrado 'src/main/java/acme/Servicio.java' $JavaCierre
  Anade-Inventario $e 'PRE' 'huerfana.clave=1'
  Planes-Buenos $e
  [void](Corre $e)
  $normal = @(Avisos-De $e | ForEach-Object { $_.tipo + '/' + $_.clave } | Sort-Object -CaseSensitive)
  Comprueba 'la pasada normal avisa de la clave huerfana' ($normal -contains 'inventario-sin-destino/huerfana.clave') ($normal -join ',')
  # la carpeta pasa a ser de otro: el configmap.json guarda otro destino
  $rutaJson = Join-Path $e.Datos 'configmap.json'
  $j = Lee-Json $rutaJson
  $j.destino = $e.Raiz
  [System.IO.File]::WriteAllText($rutaJson, (ConvertTo-Json -InputObject $j -Depth 10))
  Remove-Item -LiteralPath (Join-Path $e.Datos 'comprobaciones-configmap.json')
  $hashes = Hashes-Destino $e
  $json = [System.IO.File]::ReadAllText($rutaJson)
  $llamadas = @(Llamadas-De $e).Count
  $x = Corre $e
  Igual 'sale con 1' 1 $x.R.Codigo
  Comprueba 'dice Ya existe' ($x.Consola.Contains('Ya existe')) $x.Consola
  Igual 'la carpeta queda igual (mismos ficheros y hash, PENDIENTE.md incluido)' $hashes (Hashes-Destino $e)
  Igual 'configmap.json queda igual' $json ([System.IO.File]::ReadAllText($rutaJson))
  Igual 'sin llamadas nuevas a Copilot' $llamadas @(Llamadas-De $e).Count
  $ya = @(Avisos-De $e | ForEach-Object { $_.tipo + '/' + $_.clave } | Sort-Object -CaseSensitive)
  Igual 'las mismas comprobaciones que en la pasada normal (con las parejas del configmap.json previo)' ($normal -join ',') ($ya -join ',')
  $m = @(Avisos-De $e 'inventario-sin-destino')[0].mensaje
  Comprueba 'y el aviso de inventario-sin-destino dice que las parejas son de la pasada anterior' ($m.Contains('parejas de la pasada anterior')) $m
}

Invoke-Banco $Pruebas 'tests/probar-configmap.ps1'
