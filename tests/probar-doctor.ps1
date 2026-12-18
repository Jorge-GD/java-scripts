# probar-doctor.ps1 - Pruebas de doctor.ps1 y de lib/sesiones.ps1 (contrato 8.6), con una carpeta -CopilotHome falsa que crea la propia
# prueba. Sin Copilot y sin red. Las reglas se prueban dentro de este proceso (Get-ResumenSesiones, Get-ConfigCopilot, Get-Diagnostico);
# la salida, los codigos y el rendimiento, lanzando doctor.ps1 en otro proceso. Solo ASCII.
param([string]$Dir = '', [string]$Solo = '', [switch]$Conservar)
. (Join-Path $PSScriptRoot 'comun-pruebas.ps1')

$script:NumCasa = 0
$script:NumSesion = 0
$script:NumLlamada = 0
$script:Ajustes = @{ effortLevel = 'medium'; model = 'modelo-prueba' }

# ============================== EVENTOS Y CARPETAS FALSAS ==============================
function Hace([double]$Horas) { return [DateTime]::UtcNow.AddHours(-$Horas) }

function Fecha([DateTime]$Cuando) {
  return $Cuando.ToUniversalTime().ToString("yyyy-MM-dd'T'HH:mm:ss.fff'Z'", [System.Globalization.CultureInfo]::InvariantCulture)
}

function Json($Objeto) { return (ConvertTo-Json -InputObject $Objeto -Compress -Depth 12) }

function Ev([string]$Tipo, $Datos) { return (Json ([ordered]@{ type = $Tipo; data = $Datos; id = 'ev'; parentId = $null })) }

function Ev-Inicio([string]$Cuando, [string]$Esfuerzo = '', [hashtable]$Mas = @{}) {
  $d = [ordered]@{ startTime = $Cuando }
  if ($Esfuerzo -ne '') { $d['reasoningEffort'] = $Esfuerzo }
  foreach ($k in $Mas.Keys) { $d[$k] = $Mas[$k] }
  return (Ev 'session.start' $d)
}

# Un cambio de modelo. Con -Esfuerzo '' no lleva la clave reasoningEffort.
function Ev-Cambio([string]$Esfuerzo) {
  $d = [ordered]@{ newModel = 'modelo-prueba' }
  if ($Esfuerzo -ne '') { $d['reasoningEffort'] = $Esfuerzo }
  return (Ev 'session.model_change' $d)
}

# El cierre de una sesion. -Salida es modelo -> tokens de salida; un $null en Sistema, Herramientas o Nano quita ese campo.
function Ev-Apagado($Salida = @{ 'modelo-prueba' = 100 }, $Sistema = 5000, $Herramientas = 3000, $Nano = $null) {
  $metricas = [ordered]@{}
  foreach ($m in $Salida.Keys) { $metricas[$m] = @{ usage = @{ outputTokens = $Salida[$m] } } }
  $d = [ordered]@{ modelMetrics = $metricas }
  if ($null -ne $Sistema) { $d['systemTokens'] = $Sistema }
  if ($null -ne $Herramientas) { $d['toolDefinitionsTokens'] = $Herramientas }
  if ($null -ne $Nano) { $d['totalNanoAiu'] = $Nano }
  return (Ev 'session.shutdown' $d)
}

function Ev-Herr([string]$Id, [string]$Nombre, [string]$Mcp = '') {
  $m = ''
  if ($Mcp -ne '') { $m = ',"mcpServerName":"' + $Mcp + '"' }
  return ('{"type":"tool.execution_start","data":{"toolCallId":"' + $Id + '","toolName":"' + $Nombre + '"' + $m + '}}')
}

function Ev-HerrFin([string]$Id, [bool]$Ok, [string]$Codigo = '') {
  if ($Ok) { return ('{"type":"tool.execution_complete","data":{"toolCallId":"' + $Id + '","success":true}}') }
  $e = ''
  if ($Codigo -ne '') { $e = ',"error":{"code":"' + $Codigo + '"}' }
  return ('{"type":"tool.execution_complete","data":{"toolCallId":"' + $Id + '","success":false' + $e + '}}')
}

# -Llamadas pares start/complete de una herramienta; los -Fallos primeros acaban con success falso y ese -Codigo.
function Ev-Llamadas([string]$Nombre, [int]$Llamadas, [int]$Fallos = 0, [string]$Codigo = 'failure', [string]$Mcp = '') {
  $l = New-Object System.Collections.ArrayList
  for ($i = 0; $i -lt $Llamadas; $i++) {
    $script:NumLlamada++
    $id = 'tc' + $script:NumLlamada
    [void]$l.Add((Ev-Herr $id $Nombre $Mcp))
    [void]$l.Add((Ev-HerrFin $id ($i -ge $Fallos) $Codigo))
  }
  return [string[]]@($l)
}

# -Veces permisos pedidos y resueltos de la orden -Identificador.
function Ev-Permisos([string]$Identificador, [int]$Veces, [string]$Resultado = 'approved', [string]$Tipo = 'shell', [string]$Texto = '') {
  $l = New-Object System.Collections.ArrayList
  for ($i = 0; $i -lt $Veces; $i++) {
    $script:NumLlamada++
    $id = 'rq' + $script:NumLlamada
    $pedido = [ordered]@{ kind = $Tipo; fullCommandText = ($Texto + $Identificador + ' --opcion'); commands = @(@{ identifier = $Identificador; readOnly = $false }) }
    [void]$l.Add((Ev 'permission.requested' ([ordered]@{ requestId = $id; permissionRequest = $pedido })))
    [void]$l.Add((Ev 'permission.completed' ([ordered]@{ requestId = $id; result = @{ kind = $Resultado } })))
  }
  return [string[]]@($l)
}

function Ev-Skill([string]$Ruta) { return (Ev 'skill.invoked' ([ordered]@{ name = 'habilidad'; path = $Ruta })) }
function Ev-Error([string]$Tipo) { return (Ev 'session.error' ([ordered]@{ errorType = $Tipo; message = 'texto' })) }
function Ev-Hook([bool]$Ok) { return (Ev 'hook.end' ([ordered]@{ success = $Ok })) }
function Ev-SubFalla { return (Ev 'subagent.failed' ([ordered]@{ agentName = 'agente'; error = 'texto' })) }
function Ev-Compacta { return (Ev 'session.compaction_start' @{}) }

# Escribe una sesion en <Casa>/session-state/<carpeta>/events.jsonl: el inicio, los eventos de -Extra y el cierre (salvo con -SinApagado).
# Devuelve el nombre de la carpeta.
function Sesion([string]$Casa, [string]$Esfuerzo = 'medium', [string[]]$Extra = @(), [string]$Apagado = '', [switch]$SinApagado, $Inicio = $null, [string]$Carpeta = '', [hashtable]$MasInicio = @{}) {
  $script:NumSesion++
  if ($null -eq $Inicio) { $Inicio = Hace 1 }
  if ($Carpeta -eq '') { $Carpeta = 'sesion-' + $script:NumSesion }
  $lineas = New-Object System.Collections.ArrayList
  [void]$lineas.Add((Ev-Inicio (Fecha $Inicio) $Esfuerzo $MasInicio))
  foreach ($e in $Extra) { [void]$lineas.Add($e) }
  if (-not $SinApagado) {
    if ($Apagado -eq '') { $Apagado = Ev-Apagado }
    [void]$lineas.Add($Apagado)
  }
  Escribe $Casa ('session-state/' + $Carpeta + '/events.jsonl') (([string]::Join("`n", @($lineas))) + "`n")
  return $Carpeta
}

# Una carpeta -CopilotHome nueva con settings.json, los servidores de -Mcp y las carpetas de -Skills.
function Nueva-Casa([hashtable]$Ajustes = $script:Ajustes, [string[]]$Mcp = @(), [string[]]$Skills = @()) {
  $script:NumCasa++
  $casa = Join-Ruta $Dir ('casa' + $script:NumCasa)
  [void](New-Item -ItemType Directory -Path (Join-Ruta $casa 'session-state') -Force)
  Escribe $casa 'settings.json' (Json $Ajustes)
  if ($Mcp.Count -gt 0) {
    $servidores = [ordered]@{}
    foreach ($n in $Mcp) { $servidores[$n] = @{ command = 'servidor-prueba'; args = @('--x') } }
    Escribe $casa 'mcp-config.json' (Json @{ mcpServers = $servidores })
  }
  foreach ($s in $Skills) { Escribe $casa ('skills/' + $s + '/SKILL.md') ('# ' + $s) }
  return $casa
}

# Lo que sale de leer la carpeta y aplicar las reglas, dentro de este proceso: { Resumen; Config; Filas (Id -> fila) }.
function Diagnostica([string]$Casa, [string[]]$Baratos = @('modelo-prueba'), [string]$Repo = '', [int]$Dias = 7) {
  $resumen = Get-ResumenSesiones -Dir (Join-Ruta $Casa 'session-state') -Dias $Dias
  $config = Get-ConfigCopilot -CopilotHome $Casa -Repo $Repo -ModelosBaratos $Baratos
  $filas = @{}
  foreach ($f in @(Get-Diagnostico -Resumen $resumen -Config $config)) { $filas[$f.Id] = $f }
  return [pscustomobject]@{ Resumen = $resumen; Config = $config; Filas = $filas }
}

function Est($D, [string]$Id) {
  if ($D.Filas.ContainsKey($Id)) { return [string]$D.Filas[$Id].Estado }
  return 'no hay fila'
}

# Un caso de una regla: monta la carpeta con el bloque -Monta (recibe la ruta de la casa) y mira el estado de la regla.
function Regla([string]$Id, [string]$Etiqueta, [string]$Esperado, [scriptblock]$Monta, [hashtable]$Ajustes = $script:Ajustes, [string[]]$Baratos = @('modelo-prueba'), [string[]]$Mcp = @(), [string[]]$Skills = @()) {
  $casa = Nueva-Casa -Ajustes $Ajustes -Mcp $Mcp -Skills $Skills
  [void]$Monta.Invoke($casa)
  Igual ($Id + ' ' + $Etiqueta) $Esperado (Est (Diagnostica $casa -Baratos $Baratos) $Id)
}

# ============================== CORRER doctor.ps1 ==============================
function Corre($Esc, [string]$Casa, [string[]]$Extra = @(), [string]$Salida = '', [double]$Segundos = 120) {
  if ($Salida -eq '') { $Salida = Join-Ruta $Dir ('salida' + $script:NumCasa + '-' + $script:NumSesion + '.txt') }
  $a = @('-CopilotHome', $Casa, '-Salida', $Salida) + @($Extra)
  return (Lanzar (Join-Path $Esc.Kit 'doctor.ps1') $a $Segundos)
}

# Las filas de la tabla de la salida: Id -> { Estado; Dato; Que }.
function Get-Filas([string]$Texto) {
  $filas = @{}
  foreach ($l in @($Texto -split "`r?`n")) {
    if ($l -cmatch '^(DR-\d\d)\s*\|') {
      $id = $Matches[1]
      $p = @($l -split '\s*\|\s*', 4)
      $filas[$id] = [pscustomobject]@{ Estado = $p[1]; Dato = $p[2]; Que = $p[3] }
    }
  }
  return $filas
}

function Get-Huellas([string[]]$Raices) {
  $lineas = New-Object System.Collections.ArrayList
  foreach ($raiz in $Raices) {
    foreach ($e in @(Get-ChildItem -LiteralPath $raiz -Recurse -Force)) {
      if ($e.PSIsContainer) { [void]$lineas.Add($e.FullName + '|carpeta') }
      else { [void]$lineas.Add($e.FullName + '|' + (Get-FileHash -LiteralPath $e.FullName -Algorithm SHA256).Hash) }
    }
  }
  return ([string]::Join("`n", @($lineas | Sort-Object)))
}

# Una sesion de 2.000 eventos: la mitad herramientas, y cada 20 resultados uno de 10 a 100 KB.
function Nuevo-TextoGrande([int]$Eventos) {
  $sb = New-Object System.Text.StringBuilder
  [void]$sb.Append('{"type":"session.start","data":{"startTime":"' + (Fecha (Hace 2)) + '","reasoningEffort":"medium"}}' + "`n")
  $relleno = 'x' * 300
  $azar = New-Object System.Random(7)
  $pares = 0
  for ($i = 0; $i -lt ($Eventos - 2); $i++) {
    switch ($i % 4) {
      0 { [void]$sb.Append('{"type":"tool.execution_start","data":{"toolCallId":"g' + $i + '","toolName":"view","arguments":{"path":"' + $relleno + '"}}}' + "`n") }
      1 {
        $pares++
        $grande = ''
        if ($pares % 20 -eq 0) { $grande = 'y' * $azar.Next(10240, 102400) }
        [void]$sb.Append('{"type":"tool.execution_complete","data":{"toolCallId":"g' + ($i - 1) + '","success":true,"result":{"content":"' + $grande + $relleno + '"}}}' + "`n")
      }
      2 { [void]$sb.Append('{"type":"assistant.message","data":{"content":"' + $relleno + '"}}' + "`n") }
      3 { [void]$sb.Append('{"type":"user.message","data":{"content":"' + $relleno + '"}}' + "`n") }
    }
  }
  [void]$sb.Append((Ev-Apagado @{ 'modelo-prueba' = 1000 } 9000 6000 2e9) + "`n")
  return $sb.ToString()
}

$ordenes = @('DR-01', 'DR-02', 'DR-03', 'DR-04', 'DR-05', 'DR-06', 'DR-07', 'DR-08', 'DR-09', 'DR-10', 'DR-11', 'DR-12', 'DR-13')

$casos = [ordered]@{

  'DOC-01 tres sesiones sin problemas: salida 0 y todas las reglas BIEN u OMITIDA' = {
    $esc = Nuevo-Escenario -Config @{ ModelosBaratos = @('modelo-prueba') }
    $casa = Nueva-Casa -Mcp @('servidor-uno') -Skills @('habilidad-uno')
    $uso = (Join-Ruta (Join-Ruta $casa 'skills') 'habilidad-uno/SKILL.md')
    foreach ($i in 1..3) {
      $extra = @(Ev-Llamadas 'view' 5 0 'failure' 'servidor-uno') + @(Ev-Skill $uso)
      [void](Sesion $casa -Extra $extra -Apagado (Ev-Apagado @{ 'modelo-prueba' = 100 } 5000 3000 1e9))
    }
    $salida = Join-Ruta $Dir 'doctor-01.txt'
    $r = Corre $esc $casa @() $salida
    Igual 'codigo' 0 $r.Codigo
    $filas = Get-Filas $r.Texto
    foreach ($id in $ordenes) {
      Comprueba ($id + ' sale en la tabla') $filas.ContainsKey($id)
      if ($filas.ContainsKey($id)) { Comprueba ($id + ' es BIEN u OMITIDA') (@('BIEN', 'OMITIDA') -contains $filas[$id].Estado) ('estado ' + $filas[$id].Estado) }
    }
    Igual 'DR-02 con ModelosBaratos' 'BIEN' $filas['DR-02'].Estado
    Comprueba 'la linea final' ($r.Texto -cmatch '(?m)^DOCTOR: 0 avisos, \d+ bien, \d+ omitidas en 3 sesiones de 7 dias\s*$') $r.Texto
    Comprueba 'el siguiente paso con modelo' ($r.Texto.Contains('Para recomendaciones con modelo (gastan creditos): /chronicle cost-tips y /chronicle improve'))
    Comprueba 'sin linea CREDITOS' ($r.Texto -cnotmatch '(?m)^CREDITOS')
    Comprueba 'la tabla lleva su cabecera' ($r.Texto -cmatch '(?m)^Id\s*\|\s*Estado\s*\|\s*Dato\s*\|\s*Que hacer')
    Comprueba 'escribio el fichero de -Salida' (Test-Path -LiteralPath $salida -PathType Leaf)
    # Sin -Salida: <DirTrabajo>/doctor/<fecha>/doctor.txt
    $r2 = Lanzar (Join-Path $esc.Kit 'doctor.ps1') @('-CopilotHome', $casa) 120
    Igual 'codigo sin -Salida' 0 $r2.Codigo
    $informes = @(Get-ChildItem -LiteralPath (Join-Ruta $esc.Trabajo 'doctor') -Recurse -File -Filter 'doctor.txt' -ErrorAction SilentlyContinue)
    Igual 'un doctor.txt por defecto' 1 $informes.Count
  }

  'DOC-02 cada regla en el umbral exacto no avisa y un paso por encima si' = {
    # DR-01: effortLevel
    foreach ($nivel in @('high', 'xhigh', 'max')) {
      Regla 'DR-01' ('effortLevel ' + $nivel) 'AVISO' { param($c) [void](Sesion $c) } -Ajustes @{ effortLevel = $nivel; model = 'modelo-prueba' }
    }
    Regla 'DR-01' 'effortLevel medium' 'BIEN' { param($c) [void](Sesion $c) } -Ajustes @{ effortLevel = 'medium'; model = 'modelo-prueba' }
    Regla 'DR-01' 'sin effortLevel' 'BIEN' { param($c) [void](Sesion $c) } -Ajustes @{ model = 'modelo-prueba' }
    # DR-02: model
    Regla 'DR-02' 'model barato' 'BIEN' { param($c) [void](Sesion $c) }
    Regla 'DR-02' 'model barato con otras mayusculas' 'BIEN' { param($c) [void](Sesion $c) } -Ajustes @{ model = 'Modelo-PRUEBA' }
    Regla 'DR-02' 'model caro' 'AVISO' { param($c) [void](Sesion $c) } -Ajustes @{ model = 'modelo-fuerte-prueba' }
    # DR-03: al 50 % no, con uno mas si
    Regla 'DR-03' '4 de 8 en high' 'BIEN' { param($c) foreach ($i in 1..4) { [void](Sesion $c -Esfuerzo 'high'); [void](Sesion $c -Esfuerzo 'medium') } }
    Regla 'DR-03' '5 de 8 en high' 'AVISO' { param($c) foreach ($i in 1..5) { [void](Sesion $c -Esfuerzo 'high') }; foreach ($i in 1..3) { [void](Sesion $c -Esfuerzo 'low') } }
    Regla 'DR-03' '3 de 3 en xhigh/max' 'AVISO' { param($c) [void](Sesion $c -Esfuerzo 'xhigh'); [void](Sesion $c -Esfuerzo 'max'); [void](Sesion $c -Esfuerzo 'HIGH') }
    # DR-03: manda el ultimo reasoningEffort de session.start y de session.model_change; un cambio sin esa clave conserva el anterior
    Regla 'DR-03' 'start high y model_change medium cuenta medium' 'BIEN' { param($c) [void](Sesion $c -Esfuerzo 'high' -Extra @(Ev-Cambio 'medium')) }
    Regla 'DR-03' 'start medium y model_change high cuenta high' 'AVISO' { param($c) [void](Sesion $c -Esfuerzo 'medium' -Extra @(Ev-Cambio 'high')) }
    Regla 'DR-03' 'model_change sin reasoningEffort conserva high' 'AVISO' { param($c) [void](Sesion $c -Esfuerzo 'high' -Extra @(Ev-Cambio '')) }
    Regla 'DR-03' 'model_change sin reasoningEffort conserva medium' 'BIEN' { param($c) [void](Sesion $c -Esfuerzo 'high' -Extra @((Ev-Cambio 'medium'), (Ev-Cambio ''))) }
    # DR-04: tokens de salida fuera de ModelosBaratos
    Regla 'DR-04' '50 de 100 fuera' 'BIEN' { param($c) [void](Sesion $c -Apagado (Ev-Apagado @{ 'modelo-prueba' = 50; 'modelo-fuerte-prueba' = 50 })) }
    Regla 'DR-04' '51 de 101 fuera' 'AVISO' { param($c) [void](Sesion $c -Apagado (Ev-Apagado @{ 'modelo-prueba' = 50; 'modelo-fuerte-prueba' = 51 })) }
    Regla 'DR-04' 'todo en el barato, con otras mayusculas' 'BIEN' { param($c) [void](Sesion $c -Apagado (Ev-Apagado @{ 'modelo-prueba' = 100 })) } -Baratos @('MODELO-Prueba')
    # DR-05: mediana del contexto
    Regla 'DR-05' 'una sesion con 20.000' 'BIEN' { param($c) [void](Sesion $c -Apagado (Ev-Apagado @{ 'modelo-prueba' = 1 } 12000 8000)) }
    Regla 'DR-05' 'una sesion con 20.001' 'AVISO' { param($c) [void](Sesion $c -Apagado (Ev-Apagado @{ 'modelo-prueba' = 1 } 12000 8001)) }
    Regla 'DR-05' 'dos sesiones, media de las centrales 20.000' 'BIEN' { param($c) [void](Sesion $c -Apagado (Ev-Apagado @{ 'modelo-prueba' = 1 } 6000 4000)); [void](Sesion $c -Apagado (Ev-Apagado @{ 'modelo-prueba' = 1 } 20000 10000)) }
    Regla 'DR-05' 'dos sesiones, media de las centrales 20.001' 'AVISO' { param($c) [void](Sesion $c -Apagado (Ev-Apagado @{ 'modelo-prueba' = 1 } 6000 4000)); [void](Sesion $c -Apagado (Ev-Apagado @{ 'modelo-prueba' = 1 } 20000 10002)) }
    Regla 'DR-05' 'tres sesiones: manda la mediana, no la media' 'BIEN' { param($c) foreach ($t in @(1000, 1000, 90000)) { [void](Sesion $c -Apagado (Ev-Apagado @{ 'modelo-prueba' = 1 } $t 0)) } }
    # DR-06: compactaciones
    Regla 'DR-06' '1 de 5 con compactacion (20 %)' 'BIEN' { param($c) [void](Sesion $c -Extra @(Ev-Compacta)); foreach ($i in 1..4) { [void](Sesion $c) } }
    Regla 'DR-06' '2 de 5 con compactacion' 'AVISO' { param($c) foreach ($i in 1..2) { [void](Sesion $c -Extra @(Ev-Compacta)) }; foreach ($i in 1..3) { [void](Sesion $c) } }
    Regla 'DR-06' 'una sesion con 3 compactaciones cuenta una vez' 'BIEN' { param($c) [void](Sesion $c -Extra @((Ev-Compacta), (Ev-Compacta), (Ev-Compacta))); foreach ($i in 1..4) { [void](Sesion $c) } }
    # DR-07: servidores MCP
    Regla 'DR-07' 'servidor usado' 'BIEN' { param($c) [void](Sesion $c -Extra @(Ev-Llamadas 'herramienta-mcp' 1 0 'failure' 'servidor-uno')) } -Mcp @('servidor-uno')
    Regla 'DR-07' 'servidor usado, con otras mayusculas' 'BIEN' { param($c) [void](Sesion $c -Extra @(Ev-Llamadas 'herramienta-mcp' 1 0 'failure' 'SERVIDOR-uno')) } -Mcp @('servidor-uno')
    Regla 'DR-07' 'servidor sin uso' 'AVISO' { param($c) [void](Sesion $c -Extra @(Ev-Llamadas 'herramienta-mcp' 1 0 'failure' 'servidor-uno')) } -Mcp @('servidor-uno', 'servidor-dos')
    Regla 'DR-07' 'servidor sin uso pero desactivado' 'BIEN' { param($c) [void](Sesion $c) } -Mcp @('servidor-dos') -Ajustes @{ effortLevel = 'medium'; model = 'modelo-prueba'; disabledMcpServers = @('servidor-dos') }
    Regla 'DR-07' 'sin mcp-config.json' 'BIEN' { param($c) [void](Sesion $c) }
    # DR-08: skills
    Regla 'DR-08' 'skill usada' 'BIEN' { param($c) [void](Sesion $c -Extra @(Ev-Skill (Join-Ruta (Join-Ruta $c 'skills') 'habilidad-uno/SKILL.md'))) } -Skills @('habilidad-uno')
    Regla 'DR-08' 'skill usada, con la ruta de Windows' 'BIEN' { param($c) [void](Sesion $c -Extra @(Ev-Skill ((Join-Ruta (Join-Ruta $c 'skills') 'habilidad-uno/SKILL.md').Replace('/', '\')))) } -Skills @('habilidad-uno')
    Regla 'DR-08' 'skill sin uso' 'AVISO' { param($c) [void](Sesion $c) } -Skills @('habilidad-uno')
    Regla 'DR-08' 'skill invocada desde fuera de skills/' 'AVISO' { param($c) [void](Sesion $c -Extra @(Ev-Skill (Join-Ruta (Join-Ruta $Dir 'otra-carpeta') 'habilidad-uno/SKILL.md'))) } -Skills @('habilidad-uno')
    Regla 'DR-08' 'skill sin uso pero desactivada' 'BIEN' { param($c) [void](Sesion $c) } -Skills @('habilidad-uno') -Ajustes @{ effortLevel = 'medium'; model = 'modelo-prueba'; disabledSkills = @('habilidad-uno') }
    Regla 'DR-08' 'sin carpeta skills' 'BIEN' { param($c) [void](Sesion $c) }
    # DR-09: fallos por herramienta
    Regla 'DR-09' '19 fallos de 38 (50 %)' 'BIEN' { param($c) [void](Sesion $c -Extra @(Ev-Llamadas 'view' 38 19)) }
    Regla 'DR-09' '20 fallos de 200 (10 % exacto)' 'BIEN' { param($c) [void](Sesion $c -Extra @(Ev-Llamadas 'view' 200 20)) }
    Regla 'DR-09' '20 fallos de 199 (por encima del 10 %)' 'AVISO' { param($c) [void](Sesion $c -Extra @(Ev-Llamadas 'view' 199 20)) }
    Regla 'DR-09' '30 negativas de permiso no son fallos' 'BIEN' { param($c) [void](Sesion $c -Extra (@(Ev-Llamadas 'view' 30 30 'denied') + @(Ev-Llamadas 'edit' 30 30 'rejected'))) }
    Regla 'DR-09' 'un complete sin start no cuenta' 'BIEN' {
      param($c)
      $sueltos = @(foreach ($i in 1..25) { Ev-HerrFin ('suelto' + $i) $false 'failure' })
      [void](Sesion $c -Extra (@(Ev-Llamadas 'view' 5 0) + $sueltos))
    }
    Regla 'DR-09' 'los fallos se cuentan por herramienta, no en total' 'BIEN' { param($c) [void](Sesion $c -Extra (@(Ev-Llamadas 'view' 100 12) + @(Ev-Llamadas 'edit' 100 12))) }
    Regla 'DR-09' 'los fallos de varias sesiones se suman' 'AVISO' { param($c) foreach ($i in 1..2) { [void](Sesion $c -Extra @(Ev-Llamadas 'view' 20 10)) } }
    # DR-10: la misma palabra aprobada
    Regla 'DR-10' '4 aprobaciones' 'BIEN' { param($c) [void](Sesion $c -Extra @(Ev-Permisos 'herramienta' 4)) }
    Regla 'DR-10' '5 aprobaciones' 'AVISO' { param($c) [void](Sesion $c -Extra @(Ev-Permisos 'herramienta' 5)) }
    Regla 'DR-10' '5 aprobaciones en varias sesiones' 'AVISO' { param($c) [void](Sesion $c -Extra @(Ev-Permisos 'herramienta' 3)); [void](Sesion $c -Extra @(Ev-Permisos 'herramienta' 2)) }
    Regla 'DR-10' '5 aprobaciones para siempre' 'AVISO' { param($c) [void](Sesion $c -Extra @(Ev-Permisos 'herramienta' 5 'approved-for-location')) }
    # DR-11: errores de sesion
    foreach ($tipo in @('quota', 'rate_limit', 'authorization', 'authentication')) {
      Regla 'DR-11' ('error ' + $tipo) 'AVISO' { param($c) [void](Sesion $c -Extra @(Ev-Error $tipo)) }
    }
    Regla 'DR-11' 'errores que no avisan' 'BIEN' { param($c) [void](Sesion $c -Extra @((Ev-Error 'query'), (Ev-Error 'compaction'), (Ev-Error 'internal'))) }
    # DR-12: hooks y agentes
    Regla 'DR-12' 'un hook que falla' 'AVISO' { param($c) [void](Sesion $c -Extra @(Ev-Hook $false)) }
    Regla 'DR-12' 'un agente que falla' 'AVISO' { param($c) [void](Sesion $c -Extra @(Ev-SubFalla)) }
    Regla 'DR-12' 'hooks que van bien' 'BIEN' { param($c) [void](Sesion $c -Extra @((Ev-Hook $true), (Ev-Hook $true))) }
    # DR-05 da el tamano de cada fichero de instrucciones, con su ruta relativa
    $casa = Nueva-Casa
    Escribe $casa 'copilot-instructions.md' ('c' * 50)
    Escribe $casa 'instructions/uno.instructions.md' ('i' * 70)
    Escribe $casa 'instructions/no-cuenta.md' ('n' * 999)
    $repo = Join-Ruta $Dir 'repo-instrucciones'
    Escribe $repo 'AGENTS.md' ('a' * 120)
    Escribe $repo '.github/copilot-instructions.md' ('g' * 130)
    Escribe $repo '.github/instructions/sub/dos.instructions.md' ('d' * 140)
    Escribe $repo '.claude/rules/sub/regla.md' ('r' * 150)
    Escribe $repo 'CLAUDE.md' ('l' * 160)
    Escribe $repo 'GEMINI.md' ('m' * 170)
    Escribe $repo 'README.md' ('z' * 999)
    [void](Sesion $casa -Apagado (Ev-Apagado @{ 'modelo-prueba' = 1 } 15000 9000))
    $d = Diagnostica $casa -Repo $repo
    Igual 'DR-05 con instrucciones' 'AVISO' (Est $d 'DR-05')
    $que = [string]$d.Filas['DR-05'].QueHacer
    foreach ($esperado in @('copilot:copilot-instructions.md 50 bytes', 'copilot:instructions/uno.instructions.md 70 bytes', 'repo:AGENTS.md 120 bytes', 'repo:.github/copilot-instructions.md 130 bytes', 'repo:.github/instructions/sub/dos.instructions.md 140 bytes', 'repo:.claude/rules/sub/regla.md 150 bytes', 'repo:CLAUDE.md 160 bytes', 'repo:GEMINI.md 170 bytes')) {
      Comprueba ('DR-05 da ' + $esperado) ($que.Contains($esperado)) $que
    }
    Comprueba 'DR-05 no cuenta lo que Copilot no carga siempre' (-not $que.Contains('no-cuenta') -and -not $que.Contains('README')) $que
  }

  'DOC-03 sin ModelosBaratos DR-02 y DR-04 son OMITIDA; model auto avisa; sin model, con un model que no se reconoce o con un fichero que no se lee, OMITIDA' = {
    $casa = Nueva-Casa
    [void](Sesion $casa -Apagado (Ev-Apagado @{ 'modelo-prueba' = 100 }))
    $d = Diagnostica $casa -Baratos @()
    Igual 'DR-02 sin ModelosBaratos' 'OMITIDA' (Est $d 'DR-02')
    Igual 'DR-04 sin ModelosBaratos' 'OMITIDA' (Est $d 'DR-04')
    Igual 'DR-01 sigue calculandose' 'BIEN' (Est $d 'DR-01')
    $d = Diagnostica $casa -Baratos @('modelo-prueba')
    Igual 'DR-02 con ModelosBaratos' 'BIEN' (Est $d 'DR-02')
    Igual 'DR-04 con ModelosBaratos' 'BIEN' (Est $d 'DR-04')

    foreach ($auto in @('auto', 'AUTO')) {
      $casa = Nueva-Casa -Ajustes @{ effortLevel = 'medium'; model = $auto }
      [void](Sesion $casa)
      Igual ('DR-02 con model ' + $auto) 'AVISO' (Est (Diagnostica $casa -Baratos @('modelo-prueba')) 'DR-02')
    }

    # model = auto sin ModelosBaratos: no hay con que comparar, OMITIDA
    $casa = Nueva-Casa -Ajustes @{ effortLevel = 'medium'; model = 'auto' }
    [void](Sesion $casa)
    Igual 'DR-02 con model auto y sin ModelosBaratos' 'OMITIDA' (Est (Diagnostica $casa -Baratos @()) 'DR-02')

    $casa = Nueva-Casa -Ajustes @{ effortLevel = 'medium' }
    [void](Sesion $casa)
    $d = Diagnostica $casa -Baratos @('modelo-prueba')
    Igual 'DR-02 sin model' 'OMITIDA' (Est $d 'DR-02')
    Comprueba 'DR-02 sin model dice sin model' (([string]$d.Filas['DR-02'].Dato).Contains('sin model') -and -not ([string]$d.Filas['DR-02'].Dato).Contains('no reconocible')) ([string]$d.Filas['DR-02'].Dato)

    # Un model que esta pero no tiene forma de id no es "sin model"
    foreach ($raro in @('con espacios', 5, '-barra/rara')) {
      $casa = Nueva-Casa -Ajustes @{ effortLevel = 'medium'; model = $raro }
      [void](Sesion $casa)
      $d = Diagnostica $casa -Baratos @('modelo-prueba')
      Igual ('DR-02 con model ' + $raro) 'OMITIDA' (Est $d 'DR-02')
      Comprueba ('DR-02 con model ' + $raro + ' dice no reconocible') (([string]$d.Filas['DR-02'].Dato).Contains('model no reconocible en settings.json')) ([string]$d.Filas['DR-02'].Dato)
    }

    $casa = Nueva-Casa
    Remove-Item -LiteralPath (Join-Ruta $casa 'settings.json')
    [void](Sesion $casa)
    $d = Diagnostica $casa
    Igual 'DR-01 sin settings.json' 'BIEN' (Est $d 'DR-01')
    Igual 'DR-02 sin settings.json' 'OMITIDA' (Est $d 'DR-02')

    $casa = Nueva-Casa
    [void](Sesion $casa)
    $d = Diagnostica $casa
    Igual 'DR-07 sin mcp-config.json' 'BIEN' (Est $d 'DR-07')

    # Un fichero que existe pero no se puede leer no es lo mismo que uno que falta: las reglas que lo usan son OMITIDA y lo dicen
    foreach ($roto in @('esto no es json {', '', '[1,2,3]', '"un texto"')) {
      $casa = Nueva-Casa -Mcp @('servidor-uno') -Skills @('habilidad-uno')
      Escribe $casa 'settings.json' $roto
      [void](Sesion $casa)
      $d = Diagnostica $casa
      foreach ($id in @('DR-01', 'DR-02', 'DR-07', 'DR-08')) {
        Igual ($id + ' con settings.json roto (' + $roto + ')') 'OMITIDA' (Est $d $id)
        Comprueba ($id + ' dice que no se puede leer') (([string]$d.Filas[$id].Dato).Contains('settings.json no se puede leer')) ([string]$d.Filas[$id].Dato)
      }
      Igual 'DR-03 no depende de settings.json' 'BIEN' (Est $d 'DR-03')
      Igual 'DR-06 no depende de settings.json' 'BIEN' (Est $d 'DR-06')
    }

    $casa = Nueva-Casa -Mcp @('servidor-uno')
    Escribe $casa 'mcp-config.json' '{ "mcpServers": '
    [void](Sesion $casa)
    $d = Diagnostica $casa
    Igual 'DR-07 con mcp-config.json roto' 'OMITIDA' (Est $d 'DR-07')
    Comprueba 'DR-07 dice que no se puede leer' (([string]$d.Filas['DR-07'].Dato).Contains('mcp-config.json no se puede leer')) ([string]$d.Filas['DR-07'].Dato)
    Igual 'DR-01 no depende de mcp-config.json' 'BIEN' (Est $d 'DR-01')
    Igual 'DR-02 no depende de mcp-config.json' 'BIEN' (Est $d 'DR-02')
    Igual 'DR-08 no depende de mcp-config.json' 'BIEN' (Est $d 'DR-08')

    # De punta a punta: la clave del fichero local llega al doctor
    $esc = Nuevo-Escenario
    $casa = Nueva-Casa
    [void](Sesion $casa)
    $r = Corre $esc $casa
    $filas = Get-Filas $r.Texto
    Igual 'por el script, sin ModelosBaratos: DR-02' 'OMITIDA' $filas['DR-02'].Estado
    Igual 'por el script, sin ModelosBaratos: DR-04' 'OMITIDA' $filas['DR-04'].Estado
    Actualiza-Config $esc @{ ModelosBaratos = @('modelo-fuerte-prueba') }
    $r = Corre $esc $casa
    $filas = Get-Filas $r.Texto
    Igual 'por el script, con otro ModelosBaratos: DR-02' 'AVISO' $filas['DR-02'].Estado
    Igual 'por el script, con otro ModelosBaratos: codigo' 1 $r.Codigo
  }

  'DOC-04 lineas malas, eventos sin campos y un fichero bloqueado no paran; una regla es OMITIDA solo si ninguna sesion tiene su campo' = {
    $casa = Nueva-Casa
    [void](Sesion $casa -Esfuerzo 'high' -Apagado (Ev-Apagado @{ 'modelo-prueba' = 100 } 12000 9000 1e9))
    $inicio = Fecha (Hace 1)
    $malas = @(
      'esto no es json',
      ('{"type":"session.start","data":{"startTime":"' + $inicio + '"}}'),
      '{"type":"tool.execution_start","data":{"toolCallId":"x"',
      '{"type":"tool.execution_start","data":{}}',
      '{"type":"tool.execution_complete"}',
      '{"type":"session.shutdown","data":{}}',
      '{"type":"session.error","data":{"errorType":null}}',
      '{"type":"permission.requested","data":{"permissionRequest":{"kind":"shell","commands":null}}}',
      '{"type":"permission.completed","data":{"requestId":"nada"}}',
      '{"type":"skill.invoked","data":{"path":null}}',
      '{"type":"tool.execution_start","data":{"toolCallId":"y","toolName":"view","mcpServerName":null}}',
      '',
      '[1,2,3]',
      '{"type":"session.compaction_start", esto tampoco es json}')
    Escribe $casa 'session-state/con-lineas-malas/events.jsonl' (([string]::Join("`n", $malas)) + "`n")
    # Una carpeta sin events.jsonl y un events.jsonl vacio no son sesiones.
    [void](New-Item -ItemType Directory -Path (Join-Ruta $casa 'session-state/vacia') -Force)
    Escribe $casa 'session-state/sin-nada/events.jsonl' ''
    # Lo que no depende de bloquear un fichero: las dos sesiones, las lineas malas y el "n de m"
    $d = Diagnostica $casa
    Igual 'sesiones leidas' 2 @($d.Resumen.Sesiones).Count
    Igual 'LineasMalas' 4 $d.Resumen.LineasMalas
    Igual 'SesionesSinLeer sin bloqueo' 0 $d.Resumen.SesionesSinLeer
    # DR-03, DR-04 y DR-05 solo tienen dato en una de las dos sesiones
    foreach ($id in @('DR-03', 'DR-04', 'DR-05')) {
      $dato = [string]$d.Filas[$id].Dato
      Comprueba ($id + ' dice n de m') ($dato -cmatch 'dato en 1 de 2 sesiones') $dato
      Comprueba ($id + ' se calcula con la que tiene el dato') (@('AVISO', 'BIEN') -contains (Est $d $id)) (Est $d $id)
    }
    Igual 'DR-03 con la sesion que tiene dato' 'AVISO' (Est $d 'DR-03')
    Igual 'DR-13 con una sola sesion con dato' 'BIEN' (Est $d 'DR-13')
    Comprueba 'DR-13 cuenta la que no tiene dato' ([string]$d.Filas['DR-13'].Dato -cmatch '1 sin dato') ([string]$d.Filas['DR-13'].Dato)
    $esc = Nuevo-Escenario -Config @{ ModelosBaratos = @('modelo-prueba') }
    $r = Corre $esc $casa
    Comprueba 'el script termina con 0 o 1' (@(0, 1) -contains $r.Codigo) ('codigo ' + $r.Codigo)
    Comprueba 'la linea final no dice sin leer' ($r.Texto -cmatch '(?m)^DOCTOR: \d+ avisos, \d+ bien, \d+ omitidas en 2 sesiones de 7 dias\s*$') $r.Texto

    # Un fichero que otro proceso tiene bloqueado (solo donde el sistema deja bloquear)
    $bloqueada = Sesion $casa -Carpeta 'bloqueada' -Esfuerzo 'low'
    $ficheroBloqueado = Join-Ruta $casa ('session-state/' + $bloqueada + '/events.jsonl')
    $bloqueo = New-Object System.IO.FileStream($ficheroBloqueado, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::None)
    try {
      $seAbre = $true
      try { $otro = New-Object System.IO.FileStream($ficheroBloqueado, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::ReadWrite); $otro.Dispose() }
      catch { $seAbre = $false }
      if ($seAbre) { throw 'OMITIR-CASO:este sistema no deja bloquear un fichero' }

      $d = Diagnostica $casa
      Igual 'sesiones leidas con un fichero bloqueado' 2 @($d.Resumen.Sesiones).Count
      Igual 'LineasMalas con un fichero bloqueado' 4 $d.Resumen.LineasMalas
      Igual 'SesionesSinLeer' 1 $d.Resumen.SesionesSinLeer
      # Por el script: no para y lo cuenta en la linea final
      $r = Corre $esc $casa
      Comprueba 'el script termina con 0 o 1 con un fichero bloqueado' (@(0, 1) -contains $r.Codigo) ('codigo ' + $r.Codigo)
      Comprueba 'la linea final cuenta lo que no pudo leer' ($r.Texto -cmatch '(?m)^DOCTOR: \d+ avisos, \d+ bien, \d+ omitidas en 2 sesiones de 7 dias \(1 sin leer\)\s*$') $r.Texto

      # Si no queda ninguna sesion y alguna no se pudo leer, no es "no hay sesiones" (5) sino un problema de entorno (3)
      $soloBloqueada = Nueva-Casa
      $carpetaSola = Sesion $soloBloqueada -Carpeta 'unica'
      $bloqueoSolo = New-Object System.IO.FileStream((Join-Ruta $soloBloqueada ('session-state/' + $carpetaSola + '/events.jsonl')), [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::None)
      try {
        $r = Corre $esc $soloBloqueada
        Igual 'sin sesiones leidas y una sin leer: codigo' 3 $r.Codigo
        Comprueba 'dice cuantos ficheros no se pudieron leer' ($r.Texto -cmatch 'No se pudieron leer 1 ficheros events\.jsonl') $r.Texto
      }
      finally { $bloqueoSolo.Dispose() }
    }
    finally { $bloqueo.Dispose() }

    # Sin ninguna sesion con esos campos: OMITIDA
    $casa = Nueva-Casa
    foreach ($i in 1..2) { [void](Sesion $casa -Esfuerzo '' -SinApagado) }
    $d = Diagnostica $casa
    foreach ($id in @('DR-03', 'DR-04', 'DR-05', 'DR-13')) { Igual ($id + ' sin ningun dato') 'OMITIDA' (Est $d $id) }
    foreach ($id in @('DR-01', 'DR-06', 'DR-07', 'DR-08', 'DR-09', 'DR-10', 'DR-11', 'DR-12')) { Igual ($id + ' no depende de un campo por sesion') 'BIEN' (Est $d $id) }
  }

  'DOC-05 el plazo es Dias por 24 h desde ahora en UTC, con startTime como cadena o como fecha' = {
    $casa = Nueva-Casa
    $dentro = Sesion $casa -Inicio ([DateTime]::UtcNow.AddHours(-7 * 24).AddMinutes(1)) -Carpeta 'dentro'
    $fuera = Sesion $casa -Inicio ([DateTime]::UtcNow.AddHours(-7 * 24).AddMinutes(-1)) -Carpeta 'fuera' -Extra @('esto despues del inicio no se mira')
    $d = Diagnostica $casa -Dias 7
    Igual 'sesiones con -Dias 7' 1 @($d.Resumen.Sesiones).Count
    Igual 'un fichero fuera de plazo no se sigue leyendo' 0 $d.Resumen.LineasMalas
    $d = Diagnostica $casa -Dias 8
    Igual 'sesiones con -Dias 8' 2 @($d.Resumen.Sesiones).Count
    $d = Diagnostica $casa -Dias 1
    Igual 'sesiones con -Dias 1' 0 @($d.Resumen.Sesiones).Count

    # El instante, venga como cadena (5.1) o como fecha (pwsh 7).
    $u = [DateTime]::new(2026, 12, 2, 18, 54, 57, [DateTimeKind]::Utc)
    $ticks = ([DateTimeOffset]$u).UtcTicks
    Igual 'cadena con Z' $ticks (ConvertTo-InstanteUtc '2026-12-02T18:54:57.000Z').UtcTicks
    Igual 'cadena con desfase' $ticks (ConvertTo-InstanteUtc '2026-12-02T20:54:57.000+02:00').UtcTicks
    Igual 'fecha UTC' $ticks (ConvertTo-InstanteUtc $u).UtcTicks
    Igual 'fecha local' $ticks (ConvertTo-InstanteUtc $u.ToLocalTime()).UtcTicks
    Igual 'fecha sin zona se toma por UTC' $ticks (ConvertTo-InstanteUtc ([DateTime]::SpecifyKind($u, [DateTimeKind]::Unspecified))).UtcTicks
    Comprueba 'un texto que no es fecha da nulo' ($null -eq (ConvertTo-InstanteUtc 'ayer por la tarde'))
    Comprueba 'un nulo da nulo' ($null -eq (ConvertTo-InstanteUtc $null))

    # De punta a punta, con cadena en el fichero
    $esc = Nuevo-Escenario -Config @{ ModelosBaratos = @('modelo-prueba') }
    $r = Corre $esc $casa @('-Dias', '7')
    Comprueba 'el script ve 1 sesion en 7 dias' ($r.Texto -cmatch 'en 1 sesiones de 7 dias') $r.Texto
    $r = Corre $esc $casa @('-Dias', '8')
    Comprueba 'el script ve 2 sesiones en 8 dias' ($r.Texto -cmatch 'en 2 sesiones de 8 dias') $r.Texto
  }

  'DOC-06 las marcas plantadas en prompts, respuestas, argumentos, resultados y rutas no salen' = {
    $marca = 'SECRETO' + '-PRUEBA'
    $rutaAbs = '/ho' + 'me/' + 'persona-prueba/' + $marca
    $correo = 'persona-prueba' + '@' + 'dominio-real.com'
    $rutaWin = 'C:\Us' + 'ers\' + 'persona-prueba\bin\programa-win.exe'
    $plantado = $marca + ' ' + $rutaAbs + ' ' + $correo
    $esc = Nuevo-Escenario -Config @{ ModelosBaratos = @('modelo-prueba') }
    $casa = Nueva-Casa -Skills @('habilidad-sin-uso', 'habilidad-usada') -Ajustes @{ effortLevel = 'medium'; model = 'modelo-prueba'; token = $marca }
    $servidor = @{ command = 'servidor-prueba'; args = @($marca, $rutaAbs); env = @{ TOKEN = $marca; CORREO = $correo }; headers = @{ Authorization = ('Bearer ' + $marca) }; url = ('https://host-prueba.example.invalid/' + $marca) }
    Escribe $casa 'mcp-config.json' (Json @{ mcpServers = [ordered]@{ 'servidor-usado' = $servidor; 'servidor-sin-uso' = $servidor } })
    $repo = Join-Ruta $Dir ($marca + '-repo')
    Escribe $repo 'AGENTS.md' ('a' * 300)
    $extra = @(
      (Ev 'user.message' ([ordered]@{ content = $plantado })),
      (Ev 'assistant.message' ([ordered]@{ content = $plantado })),
      (Ev 'tool.execution_start' ([ordered]@{ toolCallId = 'p1'; toolName = 'view'; mcpServerName = 'servidor-usado'; arguments = @{ comando = $plantado } })),
      (Ev 'tool.execution_complete' ([ordered]@{ toolCallId = 'p1'; success = $false; error = @{ code = 'failure'; message = $plantado }; result = @{ content = $plantado } })),
      (Ev-Skill (Join-Ruta (Join-Ruta $casa 'skills') 'habilidad-usada/SKILL.md')),
      (Ev-Skill ($rutaAbs + '/skills/otra/SKILL.md')))
    $extra += Ev-Permisos 'herramienta' 6 'approved' 'shell' ($plantado + ' ')
    $extra += Ev-Permisos $rutaWin 6 'approved' 'shell' ($plantado + ' ')
    $carpeta = $marca + '-sesion'
    [void](Sesion $casa -Carpeta $carpeta -Extra $extra -Apagado (Ev-Apagado @{ 'modelo-prueba' = 10 } 15000 9000) -MasInicio @{ context = @{ cwd = $rutaAbs; repository = $correo } })

    $salida = Join-Ruta $Dir 'doctor-marcas.txt'
    $r = Corre $esc $casa @('-Repo', $repo) $salida
    Comprueba 'el script termina con 0 o 1' (@(0, 1) -contains $r.Codigo) ('codigo ' + $r.Codigo)
    $informe = Lee $Dir 'doctor-marcas.txt'
    # La pantalla dice donde quedo el informe (esa linea lleva la ruta de la prueba, que en Windows pasa por Users); el resto no puede llevar nada
    Comprueba 'la pantalla dice donde esta el informe' ($r.Texto -cmatch '(?m)^Informe en ')
    $pantalla = [string]::Join("`n", @(@($r.Texto -split "`r?`n") | Where-Object { $_ -cnotmatch '^Informe en ' }))
    $prohibidas = @($marca, 'SECRETO', $correo, 'dominio-real', 'persona-prueba', 'programa-win', ('Us' + 'ers'), 'host-prueba', ($marca + '-repo'))
    foreach ($par in @(@('pantalla', $pantalla), @('informe', $informe))) {
      foreach ($p in $prohibidas) { Comprueba ('en la ' + $par[0] + ' sale ' + $p) (-not $par[1].Contains($p)) }
    }
    Comprueba 'el informe no lleva la ruta de la casa ni la del repo' (-not $informe.Contains($casa) -and -not $informe.Contains($repo))
    Comprueba 'el informe no lleva la linea Informe en' ($informe -cnotmatch '(?m)^Informe en ')
    # Lo que si necesita el usuario para actuar, para que la prueba no sea vacia
    $filas = Get-Filas $informe
    Comprueba 'nombra el servidor sin uso' ([string]$filas['DR-07'].Dato).Contains('servidor-sin-uso') ([string]$filas['DR-07'].Dato)
    Comprueba 'nombra la skill sin uso' ([string]$filas['DR-08'].Dato).Contains('habilidad-sin-uso') ([string]$filas['DR-08'].Dato)
    Comprueba 'propone la palabra segura' ([string]$filas['DR-10'].Que).Contains("--allow-tool='shell(herramienta:*)'") ([string]$filas['DR-10'].Que)
    Comprueba 'da el tamano de las instrucciones del repo' ([string]$filas['DR-05'].Que).Contains('repo:AGENTS.md 300 bytes') ([string]$filas['DR-05'].Que)

    # Lo que guarda el resumen: contadores, nunca texto de la sesion
    $d = Diagnostica $casa -Repo $repo
    foreach ($par in @(@('resumen', (ConvertTo-Json -InputObject $d.Resumen -Depth 10)), @('config', (ConvertTo-Json -InputObject $d.Config -Depth 10)), @('filas', (ConvertTo-Json -InputObject @($d.Filas.Values) -Depth 10)))) {
      foreach ($p in $prohibidas + @($carpeta, $casa)) { Comprueba ('en el ' + $par[0] + ' sale ' + $p) (-not $par[1].Contains($p)) }
    }
  }

  'DOC-07 DR-10 no propone palabras de la lista de nunca, las que no son seguras ni las de permisos denegados' = {
    $nunca = @('git', 'gh', 'bash', 'sh', 'zsh', 'pwsh', 'powershell', 'cmd', 'env', 'sudo', 'xargs', 'python', 'python3', 'node', 'npx', 'rm', 'del', 'curl', 'wget',
      'remove-item', 'rmdir', 'rd', 'ri', 'erase', 'invoke-webrequest', 'iwr', 'invoke-restmethod', 'irm', 'invoke-expression', 'iex', 'start-process', 'saps', 'start',
      'invoke-command', 'icm', 'set-executionpolicy', 'dash', 'ksh', 'fish', 'tcsh', 'csh', 'perl', 'ruby', 'npm', 'pnpm', 'yarn', 'java', 'mvn', 'mvnw', 'ssh', 'scp',
      'nc', 'ncat', 'dotnet', 'pip', 'pip3', 'uv', 'uvx', 'deno', 'bun', 'chmod', 'chown', 'dd', 'mv', 'move-item', 'cp', 'copy-item')
    $casa = Nueva-Casa
    $extra = @()
    foreach ($p in $nunca) { $extra += Ev-Permisos $p 6 }
    foreach ($p in @('GIT', 'Gh', 'NPX', 'Sudo', 'Remove-Item', 'IEX', 'Invoke-WebRequest', 'NPM')) { $extra += Ev-Permisos $p 6 }
    [void](Sesion $casa -Extra $extra)
    $d = Diagnostica $casa
    Igual 'la lista de nunca' 'BIEN' (Est $d 'DR-10')
    Igual 'la lista de nunca: no hay que hacer' '-' ([string]$d.Filas['DR-10'].QueHacer)

    $casa = Nueva-Casa
    $extra = @()
    foreach ($p in @('abc123x', 'a.b.c', '--flag', 'ruta/con/barras', '$(rm', 'x;y', 'C:\carpeta\programa', '"entre', '9cuatro', '..')) { $extra += Ev-Permisos $p 6 }
    [void](Sesion $casa -Extra $extra)
    $d = Diagnostica $casa
    Igual 'palabras que no pasan Test-PalabraSegura' 'BIEN' (Est $d 'DR-10')

    $casa = Nueva-Casa
    $extra = @(Ev-Permisos 'herramienta' 6 'denied-interactively-by-user') + @(Ev-Permisos 'otra' 6 'denied-no-approval-rule-and-could-not-request-from-user')
    $extra += Ev-Permisos 'mixta' 3 'approved'
    $extra += Ev-Permisos 'mixta' 3 'denied-interactively-by-user'
    $extra += Ev-Permisos 'escritura' 6 'approved' 'write'
    [void](Sesion $casa -Extra $extra)
    $d = Diagnostica $casa
    Igual 'permisos denegados, de otro tipo o a medias' 'BIEN' (Est $d 'DR-10')

    # Un permiso sin resolver no cuenta
    $casa = Nueva-Casa
    $pedidos = @(Ev-Permisos 'herramienta' 6 | Where-Object { $_ -like '*permission.requested*' })
    [void](Sesion $casa -Extra $pedidos)
    Igual 'permisos sin resolver' 'BIEN' (Est (Diagnostica $casa) 'DR-10')

    # Con todo mezclado, solo sale la palabra buena
    $casa = Nueva-Casa
    $extra = @(Ev-Permisos 'git' 9) + @(Ev-Permisos 'herramienta' 7) + @(Ev-Permisos 'abc123x' 9) + @(Ev-Permisos 'ls' 9 'denied-interactively-by-user')
    [void](Sesion $casa -Extra $extra)
    $d = Diagnostica $casa
    Igual 'mezcla' 'AVISO' (Est $d 'DR-10')
    $texto = [string]$d.Filas['DR-10'].Dato + ' ' + [string]$d.Filas['DR-10'].QueHacer
    Comprueba 'propone herramienta' ($texto.Contains("--allow-tool='shell(herramienta:*)'")) $texto
    foreach ($mala in @('\bgit\b', 'abc123x', 'shell\(ls:')) { Comprueba ('no nombra ' + $mala) ($texto -cnotmatch $mala) $texto }
  }

  'DOC-08 despues de correr, -CopilotHome y -Repo tienen los mismos ficheros con el mismo hash' = {
    $esc = Nuevo-Escenario -Config @{ ModelosBaratos = @('modelo-prueba') }
    $casa = Nueva-Casa -Mcp @('servidor-uno') -Skills @('habilidad-uno')
    Escribe $casa 'copilot-instructions.md' ('c' * 80)
    [void](Sesion $casa -Extra (@(Ev-Llamadas 'view' 3) + @(Ev-Permisos 'herramienta' 6)))
    [void](Sesion $casa -SinApagado -Esfuerzo 'high')
    $repo = Join-Ruta $Dir 'repo-hash'
    Escribe $repo 'AGENTS.md' ('a' * 90)
    Escribe $repo '.github/copilot-instructions.md' ('g' * 60)
    Escribe $repo 'src/Otro.java' 'class Otro {}'
    $antes = Get-Huellas @($casa, $repo)
    $r = Corre $esc $casa @('-Repo', $repo)
    Comprueba 'el script termina con 0 o 1' (@(0, 1) -contains $r.Codigo) ('codigo ' + $r.Codigo)
    $despues = Get-Huellas @($casa, $repo)
    Comprueba 'las huellas y los ficheros no cambian' ($antes -ceq $despues) 'cambio algo dentro de -CopilotHome o de -Repo'
    Comprueba 'habia ficheros que mirar' (@($antes -split "`n").Count -ge 8)
  }

  'DOC-09 codigos de salida: 3 sin carpeta o sin session-state, 5 sin sesiones, 2 por uso mal' = {
    $esc = Nuevo-Escenario -Config @{ ModelosBaratos = @('modelo-prueba') }
    $script = Join-Path $esc.Kit 'doctor.ps1'
    $casa = Nueva-Casa
    [void](Sesion $casa)
    $salida = Join-Ruta $Dir 'doctor-codigos.txt'

    # Sin -CopilotHome: manda COPILOT_HOME
    try {
      $env:COPILOT_HOME = Join-Ruta $Dir 'no-hay-casa'
      $r = Lanzar $script @('-Salida', $salida) 60
      Igual 'sin -CopilotHome y COPILOT_HOME hacia una carpeta que no existe' 3 $r.Codigo
      $env:COPILOT_HOME = $casa
      $r = Lanzar $script @('-Salida', $salida) 60
      Igual 'sin -CopilotHome y COPILOT_HOME hacia la casa' 0 $r.Codigo
    }
    finally { [Environment]::SetEnvironmentVariable('COPILOT_HOME', $null) }

    $r = Lanzar $script @('-CopilotHome', (Join-Ruta $Dir 'no-hay-casa'), '-Salida', $salida) 60
    Igual '-CopilotHome que no existe' 3 $r.Codigo
    $vacia = Join-Ruta $Dir 'casa-sin-sesiones'
    [void](New-Item -ItemType Directory -Path $vacia -Force)
    $r = Lanzar $script @('-CopilotHome', $vacia, '-Salida', $salida) 60
    Igual '-CopilotHome sin session-state' 3 $r.Codigo

    # Sin sesiones en el plazo
    $vieja = Nueva-Casa
    [void](Sesion $vieja -Inicio (Hace (8 * 24)))
    $r = Lanzar $script @('-CopilotHome', $vieja, '-Salida', $salida) 60
    Igual 'sin sesiones en el plazo' 5 $r.Codigo
    $r = Lanzar $script @('-CopilotHome', $vieja, '-Dias', '9', '-Salida', $salida) 60
    Comprueba 'con un plazo mayor si las ve' (@(0, 1) -contains $r.Codigo) ('codigo ' + $r.Codigo)
    $sinSesiones = Nueva-Casa
    $r = Lanzar $script @('-CopilotHome', $sinSesiones, '-Salida', $salida) 60
    Igual 'session-state sin ninguna carpeta' 5 $r.Codigo

    # Uso mal
    foreach ($dias in @('0', '91', 'abc', '1.5')) {
      $r = Lanzar $script @('-CopilotHome', $casa, '-Dias', $dias, '-Salida', $salida) 60
      Igual ('-Dias ' + $dias) 2 $r.Codigo
    }
    foreach ($dias in @('1', '90')) {
      $r = Lanzar $script @('-CopilotHome', $casa, '-Dias', $dias, '-Salida', $salida) 60
      Comprueba ('-Dias ' + $dias + ' vale') (@(0, 1) -contains $r.Codigo) ('codigo ' + $r.Codigo)
    }
    $r = Lanzar $script @('-CopilotHome', $casa, '-NoExiste', 'x', '-Salida', $salida) 60
    Igual 'un parametro que no existe' 2 $r.Codigo
    Comprueba 'el mensaje nombra lo que sobra' ($r.Texto.Contains('NoExiste')) $r.Texto
    $r = Lanzar $script @('-CopilotHome', $casa, 'suelto', '-Salida', $salida) 60
    Igual 'un argumento suelto' 2 $r.Codigo

    $repo = Join-Ruta $Dir 'repo-codigos'
    Escribe $repo 'AGENTS.md' 'x'
    $dentro = Join-Ruta $casa 'doctor.txt'
    $r = Lanzar $script @('-CopilotHome', $casa, '-Salida', $dentro) 60
    Igual '-Salida dentro de -CopilotHome' 2 $r.Codigo
    Comprueba 'y no escribe nada' (-not (Test-Path -LiteralPath $dentro))
    $r = Lanzar $script @('-CopilotHome', $casa, '-Salida', (Join-Ruta $casa 'sub/otro/doctor.txt')) 60
    Igual '-Salida en una subcarpeta de -CopilotHome' 2 $r.Codigo
    $dentroRepo = Join-Ruta $repo 'doctor.txt'
    $r = Lanzar $script @('-CopilotHome', $casa, '-Repo', $repo, '-Salida', $dentroRepo) 60
    Igual '-Salida dentro de -Repo' 2 $r.Codigo
    Comprueba 'ni en el repo' (-not (Test-Path -LiteralPath $dentroRepo))
    $r = Lanzar $script @('-CopilotHome', $casa, '-Salida', $Dir) 60
    Igual '-Salida que es una carpeta' 2 $r.Codigo

    # -Salida por un enlace: cuenta la ruta escrita y la real (donde se escribiria de verdad)
    $hayEnlaces = $true
    $enlaceCasa = Join-Ruta $Dir 'enlace-a-la-casa'
    $enlaceRepo = Join-Ruta $Dir 'enlace-al-repo'
    $enlaceFuera = Join-Ruta $casa 'enlace-a-fuera'
    $fuera = Join-Ruta $Dir 'carpeta-fuera'
    [void](New-Item -ItemType Directory -Path (Join-Ruta $casa 'dentro') -Force)
    [void](New-Item -ItemType Directory -Path (Join-Ruta $repo 'dentro') -Force)
    [void](New-Item -ItemType Directory -Path $fuera -Force)
    try {
      Nuevo-Enlace $enlaceCasa (Join-Ruta $casa 'dentro')
      Nuevo-Enlace $enlaceRepo (Join-Ruta $repo 'dentro')
      Nuevo-Enlace $enlaceFuera $fuera
    }
    catch { $hayEnlaces = $false }
    if ($hayEnlaces) {
      $r = Lanzar $script @('-CopilotHome', $casa, '-Salida', (Join-Ruta $enlaceCasa 'doctor.txt')) 60
      Igual '-Salida por un enlace que lleva a -CopilotHome' 2 $r.Codigo
      Comprueba 'y no escribe nada en -CopilotHome' (-not (Test-Path -LiteralPath (Join-Ruta $casa 'dentro/doctor.txt')))
      $r = Lanzar $script @('-CopilotHome', $casa, '-Repo', $repo, '-Salida', (Join-Ruta $enlaceRepo 'doctor.txt')) 60
      Igual '-Salida por un enlace que lleva a -Repo' 2 $r.Codigo
      Comprueba 'y no escribe nada en -Repo' (-not (Test-Path -LiteralPath (Join-Ruta $repo 'dentro/doctor.txt')))
      $r = Lanzar $script @('-CopilotHome', $casa, '-Salida', (Join-Ruta $enlaceFuera 'doctor.txt')) 60
      Igual '-Salida dentro de -CopilotHome por la ruta escrita, aunque la real sale' 2 $r.Codigo
      Comprueba 'y no escribe fuera' (-not (Test-Path -LiteralPath (Join-Ruta $fuera 'doctor.txt')))
    }
    else { Write-Host '        (sin enlaces simbolicos: se omiten los casos de -Salida por un enlace)' }

    $r = Lanzar $script @('-CopilotHome', $casa, '-Repo', (Join-Ruta $Dir 'repo-que-no-existe'), '-Salida', $salida) 60
    Igual '-Repo que no existe' 2 $r.Codigo

    # Los ajustes mal
    $mal = [ordered]@{}
    foreach ($k in $esc.Ajustes.Keys) { $mal[$k] = $esc.Ajustes[$k] }
    $mal['ModelosBaratos'] = @('con espacios')
    Write-Psd1 $esc.Config $mal
    $r = Lanzar $script @('-CopilotHome', $casa, '-Salida', $salida) 60
    Igual 'ModelosBaratos con un id que no tiene la forma' 2 $r.Codigo
    Comprueba 'el mensaje nombra el fichero' ($r.Texto.Contains('config.local.psd1')) $r.Texto
    $mal['ModelosBaratos'] = 'un texto'
    Write-Psd1 $esc.Config $mal
    $r = Lanzar $script @('-CopilotHome', $casa, '-Salida', $salida) 60
    Igual 'ModelosBaratos que no es una lista' 2 $r.Codigo
    $mal['ModelosBaratos'] = @('Modelo-Uno', 'modelo-dos')
    Write-Psd1 $esc.Config $mal
    $r = Lanzar $script @('-CopilotHome', $casa, '-Salida', $salida) 60
    Comprueba 'ModelosBaratos bien' (@(0, 1) -contains $r.Codigo) ('codigo ' + $r.Codigo)

    # El -Salida por defecto tambien (al final: cada Nuevo-Escenario cambia los ajustes activos del proceso): la carpeta de trabajo dentro de -Repo o de -CopilotHome es un 2 y no crea nada
    foreach ($donde in @(@('-Repo', $repo), @('-CopilotHome', $casa))) {
      $escDentro = Nuevo-Escenario -Config @{ ModelosBaratos = @('modelo-prueba'); DirTrabajo = (Join-Ruta $donde[1] 'trabajo-doctor') }
      $a = @('-CopilotHome', $casa)
      if ($donde[0] -eq '-Repo') { $a += @('-Repo', $repo) }
      $antes = Get-Huellas @($casa, $repo)
      $r = Lanzar (Join-Path $escDentro.Kit 'doctor.ps1') $a 60
      Igual ('la carpeta de trabajo dentro de ' + $donde[0]) 2 $r.Codigo
      Comprueba ('y no crea nada dentro de ' + $donde[0]) ($antes -ceq (Get-Huellas @($casa, $repo))) 'cambio algo'
    }
  }

  'DOC-10 200 sesiones de 2.000 eventos con la mitad de herramientas, algunas de 10 a 100 KB, en menos de 60 s' = {
    if ($PSVersionTable.PSVersion.Major -lt 7) { throw 'OMITIR-CASO:el plazo se mide en pwsh 7' }
    $esc = Nuevo-Escenario -Config @{ ModelosBaratos = @('modelo-prueba') }
    $casa = Nueva-Casa
    $texto = Nuevo-TextoGrande 2000
    $utf8 = New-Object System.Text.UTF8Encoding($false)
    foreach ($i in 1..200) {
      $carpeta = Join-Ruta $casa ('session-state/grande-' + $i)
      [void][System.IO.Directory]::CreateDirectory($carpeta)
      [System.IO.File]::WriteAllText((Join-Ruta $carpeta 'events.jsonl'), $texto, $utf8)
    }
    Comprueba 'las sesiones son grandes' ($texto.Length -gt 1000000) ('bytes por sesion: ' + $texto.Length)
    $r = Corre $esc $casa @() '' 300
    Comprueba 'no se agoto' (-not $r.Agotado)
    Comprueba 'termina con 0 o 1' (@(0, 1) -contains $r.Codigo) ('codigo ' + $r.Codigo)
    Comprueba 've las 200 sesiones' ($r.Texto -cmatch 'en 200 sesiones de 7 dias') $r.Texto
    Comprueba ('menos de 60 s (' + [math]::Round($r.Segundos, 1) + ' s)') ($r.Segundos -lt 60)
    Write-Host ('        200 sesiones de ' + [math]::Round($texto.Length / 1MB, 2) + ' MB cada una en ' + [math]::Round($r.Segundos, 1) + ' s')
  }

  'DOC-11 estatica: sin red y sin llamar a Copilot ni a gh; el registro de los falsos queda vacio' = {
    foreach ($rel in @('doctor.ps1', 'lib/sesiones.ps1')) {
      $texto = Lee $script:KitRaiz $rel
      foreach ($mala in @('Invoke-WebRequest', 'Invoke-RestMethod', 'WebClient', 'HttpClient', 'Sockets', 'Net\.Http', 'Invoke-Proceso', 'Invoke-Copilot', 'Start-Process', 'Invoke-Gh')) {
        Comprueba ($rel + ' no usa ' + $mala) ($texto -cnotmatch $mala)
      }
    }
    $esc = Nuevo-Escenario -Config @{ ModelosBaratos = @('modelo-prueba') }
    Comprueba 'el escenario tiene los falsos' (-not [string]::IsNullOrEmpty([string]$esc.Ajustes['CopilotExe']) -and -not [string]::IsNullOrEmpty([string]$esc.Ajustes['GhExe']))
    $casa = Nueva-Casa
    [void](Sesion $casa -Extra (@(Ev-Llamadas 'view' 3) + @(Ev-Permisos 'herramienta' 6)))
    $r = Corre $esc $casa
    Comprueba 'el script termina con 0 o 1' (@(0, 1) -contains $r.Codigo) ('codigo ' + $r.Codigo)
    Igual 'llamadas a los falsos' 0 @(Lee-Registro $esc).Count
  }

  'DOC-12 el codigo y las pruebas no llevan ids de modelo reales' = {
    $patron = '(?i)\b(?:gpt|claude|gemini|mai|grok|llama|o[1-9])-[a-z0-9.]+'
    foreach ($rel in @('doctor.ps1', 'lib/sesiones.ps1', 'tests/probar-doctor.ps1')) {
      $ruta = Join-Ruta $script:KitRaiz $rel
      Comprueba ($rel + ' existe') (Test-Path -LiteralPath $ruta -PathType Leaf)
      if (-not (Test-Path -LiteralPath $ruta -PathType Leaf)) { continue }
      $n = 0
      foreach ($linea in [System.IO.File]::ReadAllLines($ruta)) {
        $n++
        if ($linea -match $patron) { Comprueba ($rel + ':' + $n + ' lleva un id de modelo') $false $Matches[0] }
      }
    }
    Comprueba 'usa modelo-prueba' ((Lee $script:KitRaiz 'tests/probar-doctor.ps1').Contains('modelo-prueba'))
    Comprueba 'usa modelo-fuerte-prueba' ((Lee $script:KitRaiz 'tests/probar-doctor.ps1').Contains('modelo-fuerte-prueba'))
  }

  'DOC-13 DR-13: 1,5e9 nano son 1,5 creditos; un valor que no se puede creer es sin dato; nunca avisa; con dos shutdown cuenta el ultimo' = {
    $casa = Nueva-Casa
    [void](Sesion $casa -Apagado (Ev-Apagado @{ 'modelo-prueba' = 1 } 5000 3000 1.5e9))
    $d = Diagnostica $casa
    Igual 'estado con 1,5e9' 'BIEN' (Est $d 'DR-13')
    $dato = [string]$d.Filas['DR-13'].Dato
    Comprueba 'son 1.5 creditos' ($dato -cmatch '^1\.5 creditos') $dato
    Comprueba 'media de 1.5' ($dato -cmatch 'media 1\.5 por sesion') $dato
    Comprueba 'ninguna sin dato' ($dato -cmatch '0 sin dato') $dato

    $casa = Nueva-Casa
    [void](Sesion $casa -Apagado (Ev-Apagado @{ 'modelo-prueba' = 1 } 5000 3000 1.5e9))
    [void](Sesion $casa -Apagado (Ev-Apagado @{ 'modelo-prueba' = 1 } 5000 3000 -5))
    [void](Sesion $casa -Apagado (Ev-Apagado @{ 'modelo-prueba' = 1 } 5000 3000 'abc'))
    [void](Sesion $casa -Apagado (Ev-Apagado @{ 'modelo-prueba' = 1 } 5000 3000 1e16))
    [void](Sesion $casa -Apagado (Ev-Apagado @{ 'modelo-prueba' = 1 } 5000 3000 $null))
    [void](Sesion $casa -SinApagado)
    $d = Diagnostica $casa
    Igual 'estado con valores que no se pueden creer' 'BIEN' (Est $d 'DR-13')
    $dato = [string]$d.Filas['DR-13'].Dato
    Comprueba 'solo cuenta el bueno' ($dato -cmatch '^1\.5 creditos') $dato
    Comprueba 'los otros cinco son sin dato' ($dato -cmatch '5 sin dato') $dato

    $casa = Nueva-Casa
    [void](Sesion $casa -Apagado (Ev-Apagado @{ 'modelo-prueba' = 1 } 5000 3000 1e9))
    [void](Sesion $casa -Apagado (Ev-Apagado @{ 'modelo-prueba' = 1 } 5000 3000 1e15))
    $d = Diagnostica $casa
    $dato = [string]$d.Filas['DR-13'].Dato
    Comprueba '1e15 se puede creer: 1 + 1.000.000 creditos' ($dato -cmatch '^1000001 creditos') $dato
    Comprueba 'media por sesion' ($dato -cmatch 'media 500000\.5 por sesion') $dato

    # Dos shutdown en un fichero (sesion reanudada): vale el ultimo
    $casa = Nueva-Casa
    $dos = @((Ev-Apagado @{ 'modelo-prueba' = 40; 'modelo-fuerte-prueba' = 60 } 5000 3000 1e9), (Ev-Apagado @{ 'modelo-prueba' = 100 } 7000 2000 3e9))
    [void](Sesion $casa -Extra $dos -SinApagado)
    $d = Diagnostica $casa
    $dato = [string]$d.Filas['DR-13'].Dato
    Comprueba 'cuenta 3 y no 4' ($dato -cmatch '^3 creditos') $dato
    Comprueba 'media de 3' ($dato -cmatch 'media 3 por sesion') $dato
    Igual 'DR-04 con el ultimo shutdown' 'BIEN' (Est $d 'DR-04')
    Comprueba 'DR-04 con el ultimo shutdown: 0 % fuera' ([string]$d.Filas['DR-04'].Dato -cmatch '\b0 %') ([string]$d.Filas['DR-04'].Dato)
    Comprueba 'DR-05 con el ultimo shutdown: 9000' ([string]$d.Filas['DR-05'].Dato -cmatch '\b9000\b') ([string]$d.Filas['DR-05'].Dato)

    # Sin dato en ninguna sesion: OMITIDA
    $casa = Nueva-Casa
    [void](Sesion $casa -Apagado (Ev-Apagado @{ 'modelo-prueba' = 1 } 5000 3000 $null))
    Igual 'sin ningun dato de nano' 'OMITIDA' (Est (Diagnostica $casa) 'DR-13')

    # Nunca avisa, ni con un gasto enorme
    $casa = Nueva-Casa
    foreach ($i in 1..3) { [void](Sesion $casa -Apagado (Ev-Apagado @{ 'modelo-prueba' = 1 } 5000 3000 9e14)) }
    $d = Diagnostica $casa
    Comprueba 'con un gasto enorme no avisa' ((Est $d 'DR-13') -cne 'AVISO') (Est $d 'DR-13')
    Igual 'DR-13 sin que hacer' '-' ([string]$d.Filas['DR-13'].QueHacer)
  }

  'DOC-14 un events.jsonl abierto para escribir por otro proceso se lee' = {
    $casa = Nueva-Casa
    $carpeta = Sesion $casa -SinApagado -Extra @(Ev-Llamadas 'view' 2)
    $fichero = Join-Ruta $casa ('session-state/' + $carpeta + '/events.jsonl')
    $abierto = New-Object System.IO.FileStream($fichero, [System.IO.FileMode]::Append, [System.IO.FileAccess]::Write, [System.IO.FileShare]::ReadWrite)
    try {
      $bytes = (New-Object System.Text.UTF8Encoding($false)).GetBytes((Ev-Error 'quota') + "`n")
      $abierto.Write($bytes, 0, $bytes.Length)
      $abierto.Flush()
      $d = Diagnostica $casa
      Igual 'sesiones leidas' 1 @($d.Resumen.Sesiones).Count
      Igual 'SesionesSinLeer' 0 $d.Resumen.SesionesSinLeer
      Igual 'DR-11 ve lo que otro acaba de escribir' 'AVISO' (Est $d 'DR-11')

      $esc = Nuevo-Escenario -Config @{ ModelosBaratos = @('modelo-prueba') }
      $r = Corre $esc $casa
      Igual 'por el script, con el fichero abierto' 1 $r.Codigo
      Comprueba 'por el script no hay nada sin leer' ($r.Texto -cmatch '(?m)^DOCTOR: .* en 1 sesiones de 7 dias\s*$') $r.Texto
    }
    finally { $abierto.Dispose() }
  }
}

Invoke-Banco $casos 'probar-doctor.ps1'
