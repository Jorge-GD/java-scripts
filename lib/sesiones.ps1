# sesiones.ps1 - Lee la configuracion de Copilot y sus registros de sesion y los compara con umbrales fijos (contrato, 8.6). Solo ASCII.
# Solo lectura: no escribe en -CopilotHome ni en el repo, no llama a Copilot y no usa la red.
# Nunca guarda ni escribe prompts, respuestas, argumentos, resultados, rutas absolutas, ids de sesion ni la orden completa de un permiso.

# Los umbrales iniciales. Salen de las 171 sesiones de aqui y se recalibran con las de la VDI.
# Los porcentajes se comparan sin dividir (n * 100 > total * umbral) y "mas de" es estricto: en el umbral exacto no avisa.
$script:UmbralesDoctor = @{
  PorcentajeEsfuerzoAlto = 50
  PorcentajeSalidaCara = 50
  ContextoMediano = 20000
  PorcentajeCompactadas = 20
  FallosMinimos = 20
  PorcentajeFallos = 10
  AprobacionesRepetidas = 5
  MaxEnLista = 10
}
$script:EsfuerzosAltos = @('high', 'xhigh', 'max')
$script:ErroresGraves = @('quota', 'rate_limit', 'authorization', 'authentication')
# Permitirlas saltaria la negacion de git y gh del kit, daria una shell o un interprete entero, borraria, bajaria de la red o instalaria.
# Las palabras ya llegan en minusculas (Get-PalabraDeOrden), asi que se comparan sin distinguir mayusculas.
$script:NuncaPermitir = @(
  'git', 'gh',
  'bash', 'sh', 'zsh', 'dash', 'ksh', 'fish', 'tcsh', 'csh', 'pwsh', 'powershell', 'cmd',
  'env', 'sudo', 'xargs', 'invoke-command', 'icm', 'start', 'start-process', 'saps', 'invoke-expression', 'iex', 'set-executionpolicy',
  'python', 'python3', 'node', 'npx', 'perl', 'ruby', 'deno', 'bun', 'dotnet', 'java',
  'npm', 'pnpm', 'yarn', 'pip', 'pip3', 'uv', 'uvx', 'mvn', 'mvnw',
  'rm', 'del', 'erase', 'rmdir', 'rd', 'ri', 'remove-item', 'mv', 'move-item', 'cp', 'copy-item', 'dd', 'chmod', 'chown',
  'curl', 'wget', 'invoke-webrequest', 'iwr', 'invoke-restmethod', 'irm', 'ssh', 'scp', 'nc', 'ncat')
# Los unicos tipos de evento que se leen de un events.jsonl.
$script:TiposDeEvento = @{
  'session.start' = $true; 'session.model_change' = $true; 'session.shutdown' = $true; 'session.compaction_start' = $true
  'session.error' = $true; 'tool.execution_start' = $true; 'tool.execution_complete' = $true; 'permission.requested' = $true
  'permission.completed' = $true; 'skill.invoked' = $true; 'hook.end' = $true; 'subagent.failed' = $true
}
# Que hacer con cada aviso (texto fijo). DR-03 usa el de DR-01; DR-05 y DR-10 anaden lo que da el dato.
$script:QueHacerDoctor = @{
  'DR-01' = 'Bajarlo a medium con /config; subirlo solo para una tarea que falla dos veces'
  'DR-02' = 'Poner uno barato con /config model; el caro, solo para planificar (/model plan)'
  'DR-04' = 'Empezar barato; el caro para planificar (guia, seccion elegir)'
  'DR-05' = 'Quitar servidores MCP y skills que no se usan (DR-07, DR-08) y recortar instrucciones'
  'DR-06' = 'Una sesion por tarea; /clear al cambiar de tarea'
  'DR-07' = 'Anadirlo a disabledMcpServers o quitarlo con /mcp'
  'DR-08' = 'copilot skill disable <nombre>'
  'DR-09' = 'Mirar la sesion con /diagnose; si es view, son rutas que no existen'
  'DR-10' = 'Aprobarla para siempre cuando Copilot pregunte, o arrancar con'
  'DR-11' = 'Mirar /usage; si es cuota, bajar de modelo o de esfuerzo'
  'DR-12' = 'Revisar los hooks y agentes con /env'
}

# El texto de la lista de eventos como una regex sin anclar: "type":"<tipo>". Se compila la primera vez que se lee un fichero.
function Get-PatronEventos {
  if ($null -eq $script:PatronEventos) {
    $tipos = @($script:TiposDeEvento.Keys | ForEach-Object { [regex]::Escape($_) })
    $opciones = [System.Text.RegularExpressions.RegexOptions]::Compiled -bor [System.Text.RegularExpressions.RegexOptions]::CultureInvariant
    $script:PatronEventos = New-Object System.Text.RegularExpressions.Regex(('"type"\s*:\s*"(?:' + ($tipos -join '|') + ')"'), $opciones)
  }
  return $script:PatronEventos
}

# Un instante como DateTimeOffset en UTC, venga como cadena (5.1) o como fecha (pwsh 7). Una fecha sin zona se toma por UTC. Sin sentido, $null.
function ConvertTo-InstanteUtc($Valor) {
  if ($Valor -is [DateTime]) {
    $fecha = $Valor
    if ($fecha.Kind -eq [DateTimeKind]::Unspecified) { $fecha = [DateTime]::SpecifyKind($fecha, [DateTimeKind]::Utc) }
    return (New-Object System.DateTimeOffset($fecha)).ToUniversalTime()
  }
  if ($Valor -is [string]) {
    $instante = [DateTimeOffset]::MinValue
    $estilo = [System.Globalization.DateTimeStyles]::AssumeUniversal -bor [System.Globalization.DateTimeStyles]::AdjustToUniversal
    if ([DateTimeOffset]::TryParse($Valor, [System.Globalization.CultureInfo]::InvariantCulture, $estilo, [ref]$instante)) { return $instante }
  }
  return $null
}

# Los eventos de un events.jsonl cuyo tipo esta en la lista, en orden. Lo abre para leer y deja leer, escribir y borrar a los demas,
# porque Copilot puede tenerlo abierto. Lo lee linea a linea. Una linea que no es JSON se cuenta en $Estado.LineasMalas y no para.
# Si el primer evento es un session.start anterior a $Desde, no sigue. Un fichero que no se puede abrir lanza el error.
function Read-EventosSesion([string]$Fichero, $Desde, $Estado) {
  $patron = Get-PatronEventos
  $eventos = New-Object System.Collections.ArrayList
  $compartir = [System.IO.FileShare]::ReadWrite -bor [System.IO.FileShare]::Delete
  $flujo = New-Object System.IO.FileStream($Fichero, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, $compartir)
  try {
    $lector = New-Object System.IO.StreamReader($flujo, (New-Object System.Text.UTF8Encoding($false)))
    while ($null -ne ($linea = $lector.ReadLine())) {
      $linea = $linea.Trim()
      if ($linea.Length -eq 0) { continue }
      if (-not $linea.StartsWith('{', [System.StringComparison]::Ordinal) -or -not $linea.EndsWith('}', [System.StringComparison]::Ordinal)) {
        $Estado.LineasMalas++
        continue
      }
      if (-not $patron.IsMatch($linea)) { continue }
      $evento = $null
      try { $evento = ConvertFrom-Json -InputObject $linea }
      catch {
        $Estado.LineasMalas++
        continue
      }
      $tipo = Get-PropiedadJson $evento 'type'
      if ($tipo -isnot [string] -or -not $script:TiposDeEvento.ContainsKey($tipo)) { continue }
      [void]$eventos.Add($evento)
      if ($eventos.Count -eq 1 -and $tipo -ceq 'session.start') {
        $inicio = ConvertTo-InstanteUtc (Get-PropiedadJson (Get-PropiedadJson $evento 'data') 'startTime')
        if ($null -eq $inicio -or $inicio -lt $Desde) { break }
      }
    }
  }
  finally { $flujo.Dispose() }
  return $eventos
}

# Una palabra de una orden de shell que se puede nombrar: letras y guiones, y que pasa Test-PalabraSegura. Si no, vacio.
function Get-PalabraDeOrden($Identificador) {
  if ($Identificador -isnot [string]) { return '' }
  $palabra = ([string]@($Identificador.Trim() -split '\s+')[0]).ToLowerInvariant()
  if ($palabra -cmatch '^[a-z][a-z_-]*$' -and (Test-PalabraSegura $palabra)) { return $palabra }
  return ''
}

# Los contadores de una sesion, o $null si no tiene un session.start dentro del plazo. Se queda con el ultimo session.shutdown.
# $PrefijoSkills es la ruta de <CopilotHome>/skills/ en minusculas y con /.
function Get-ResumenSesion($Eventos, $Desde, [string]$PrefijoSkills) {
  $inicio = $null
  foreach ($e in $Eventos) {
    if ($e.type -ceq 'session.start') {
      $inicio = ConvertTo-InstanteUtc (Get-PropiedadJson (Get-PropiedadJson $e 'data') 'startTime')
      break
    }
  }
  if ($null -eq $inicio -or $inicio -lt $Desde) { return $null }

  $s = [pscustomobject]@{
    Esfuerzo = ''
    Salida = $null
    Contexto = $null
    Nano = $null
    Compactaciones = 0
    Llamadas = @{}
    Fallos = @{}
    Mcp = @{}
    Skills = @{}
    Palabras = @{}
    Errores = @{}
    HooksFallidos = 0
    AgentesFallidos = 0
  }
  $herramientas = @{}
  $permisos = @{}
  foreach ($e in $Eventos) {
    $tipo = [string]$e.type
    $d = $e.data
    if ($tipo -ceq 'tool.execution_start') {
      $id = Get-PropiedadJson $d 'toolCallId'
      $nombre = Get-PropiedadJson $d 'toolName'
      if ($nombre -is [string] -and $nombre -cmatch '^[A-Za-z0-9_.:-]{1,80}$') {
        $s.Llamadas[$nombre]++
        if ($id -is [string]) { $herramientas[$id] = $nombre }
      }
      $servidor = Get-PropiedadJson $d 'mcpServerName'
      if ($servidor -is [string] -and $servidor -ne '') { $s.Mcp[$servidor.ToLowerInvariant()] = $true }
    }
    elseif ($tipo -ceq 'tool.execution_complete') {
      $id = Get-PropiedadJson $d 'toolCallId'
      if ($id -is [string] -and $herramientas.ContainsKey($id)) {
        $exito = Get-PropiedadJson $d 'success'
        if ($exito -is [bool] -and -not $exito -and (Get-PropiedadJson (Get-PropiedadJson $d 'error') 'code') -ceq 'failure') { $s.Fallos[$herramientas[$id]]++ }
        $herramientas.Remove($id)
      }
    }
    elseif ($tipo -ceq 'permission.requested') {
      $id = Get-PropiedadJson $d 'requestId'
      $pedido = Get-PropiedadJson $d 'permissionRequest'
      if ($id -is [string] -and (Get-PropiedadJson $pedido 'kind') -ceq 'shell') {
        $palabras = New-Object System.Collections.ArrayList
        foreach ($orden in @(Get-PropiedadJson $pedido 'commands')) {
          $palabra = Get-PalabraDeOrden (Get-PropiedadJson $orden 'identifier')
          if ($palabra -ne '') { [void]$palabras.Add($palabra) }
        }
        if ($palabras.Count -gt 0) { $permisos[$id] = @($palabras) }
      }
    }
    elseif ($tipo -ceq 'permission.completed') {
      $id = Get-PropiedadJson $d 'requestId'
      if ($id -is [string] -and $permisos.ContainsKey($id)) {
        $resultado = Get-PropiedadJson (Get-PropiedadJson $d 'result') 'kind'
        if ($resultado -is [string] -and $resultado.StartsWith('approved', [System.StringComparison]::OrdinalIgnoreCase)) {
          foreach ($palabra in $permisos[$id]) { $s.Palabras[$palabra]++ }
        }
        $permisos.Remove($id)
      }
    }
    elseif ($tipo -ceq 'session.start' -or $tipo -ceq 'session.model_change') {
      $esfuerzo = Get-PropiedadJson $d 'reasoningEffort'
      if ($esfuerzo -is [string] -and $esfuerzo -cmatch '^[A-Za-z]{1,16}$') { $s.Esfuerzo = $esfuerzo.ToLowerInvariant() }
    }
    elseif ($tipo -ceq 'session.shutdown') {
      $s.Salida = $null
      $s.Contexto = $null
      $s.Nano = $null
      $metricas = Get-PropiedadJson $d 'modelMetrics'
      if (Test-ObjetoJson $metricas) {
        $salida = @{}
        foreach ($modelo in $metricas.PSObject.Properties) {
          $tokens = Get-PropiedadJson (Get-PropiedadJson $modelo.Value 'usage') 'outputTokens'
          if ((Test-Numero $tokens) -and [double]$tokens -ge 0) { $salida[$modelo.Name.ToLowerInvariant()] += [double]$tokens }
        }
        if ($salida.Count -gt 0) { $s.Salida = $salida }
      }
      $sistema = Get-PropiedadJson $d 'systemTokens'
      $definiciones = Get-PropiedadJson $d 'toolDefinitionsTokens'
      if ((Test-Numero $sistema) -and (Test-Numero $definiciones) -and [double]$sistema -ge 0 -and [double]$definiciones -ge 0) {
        $s.Contexto = [double]$sistema + [double]$definiciones
      }
      $nano = Get-PropiedadJson $d 'totalNanoAiu'
      if (Test-NanoCreible $nano) { $s.Nano = [double]$nano }
    }
    elseif ($tipo -ceq 'session.compaction_start') { $s.Compactaciones++ }
    elseif ($tipo -ceq 'session.error') {
      $tipoError = Get-PropiedadJson $d 'errorType'
      if ($tipoError -is [string] -and $tipoError -cmatch '^[A-Za-z0-9_.-]{1,40}$') { $s.Errores[$tipoError.ToLowerInvariant()]++ }
    }
    elseif ($tipo -ceq 'skill.invoked') {
      $ruta = Get-PropiedadJson $d 'path'
      if ($ruta -is [string]) {
        $normal = $ruta.Replace('\', '/').ToLowerInvariant()
        if ($normal.StartsWith($PrefijoSkills, [System.StringComparison]::Ordinal)) {
          $carpeta = [string]@($normal.Substring($PrefijoSkills.Length) -split '/')[0]
          if ($carpeta -ne '') { $s.Skills[$carpeta] = $true }
        }
      }
    }
    elseif ($tipo -ceq 'hook.end') {
      $exito = Get-PropiedadJson $d 'success'
      if ($exito -is [bool] -and -not $exito) { $s.HooksFallidos++ }
    }
    elseif ($tipo -ceq 'subagent.failed') { $s.AgentesFallidos++ }
  }
  return $s
}

# Los contadores de las sesiones de <CopilotHome>/session-state de los ultimos -Dias dias (desde ahora menos Dias x 24 h, en UTC).
# Una sesion es una carpeta con events.jsonl y un session.start dentro del plazo. Devuelve Dias, Sesiones, SesionesSinLeer y LineasMalas.
function Get-ResumenSesiones([string]$Dir, [int]$Dias) {
  $desde = [DateTimeOffset]::UtcNow.AddHours(-24 * $Dias)
  $casa = (Get-RutaAbsoluta (Split-Path -Parent (Get-RutaAbsoluta $Dir))).Replace('\', '/').TrimEnd('/')
  $prefijoSkills = $casa.ToLowerInvariant() + '/skills/'
  $estado = [pscustomobject]@{ LineasMalas = 0; SesionesSinLeer = 0 }
  $sesiones = New-Object System.Collections.ArrayList
  foreach ($carpeta in @(Get-ChildItem -LiteralPath $Dir -Directory)) {
    $fichero = Join-Ruta $carpeta.FullName 'events.jsonl'
    if (-not (Test-Path -LiteralPath $fichero -PathType Leaf)) { continue }
    $eventos = $null
    try { $eventos = @(Read-EventosSesion -Fichero $fichero -Desde $desde -Estado $estado) }
    catch {
      $estado.SesionesSinLeer++
      continue
    }
    $sesion = Get-ResumenSesion -Eventos $eventos -Desde $desde -PrefijoSkills $prefijoSkills
    if ($null -ne $sesion) { [void]$sesiones.Add($sesion) }
  }
  return [pscustomobject]@{ Dias = $Dias; Sesiones = @($sesiones); SesionesSinLeer = $estado.SesionesSinLeer; LineasMalas = $estado.LineasMalas }
}

# Un fichero de instrucciones, con su tamano y su ruta relativa a la base (nunca la absoluta).
function Add-Instruccion($Lista, [string]$Prefijo, [string]$Base, [string]$Ruta) {
  if (-not (Test-Path -LiteralPath $Ruta -PathType Leaf)) { return }
  $relativa = $Ruta.Substring($Base.Length).TrimStart('\', '/').Replace('\', '/')
  [void]$Lista.Add([pscustomobject]@{ Etiqueta = ($Prefijo + ':' + $relativa); Bytes = (New-Object System.IO.FileInfo($Ruta)).Length })
}

# Los ficheros de una carpeta cuyo nombre acaba en $Sufijo, con -Recursivo tambien los de sus subcarpetas.
function Add-InstruccionesCarpeta($Lista, [string]$Prefijo, [string]$Base, [string]$Carpeta, [string]$Sufijo, [bool]$Recursivo) {
  if (-not (Test-Path -LiteralPath $Carpeta -PathType Container)) { return }
  foreach ($f in @(Get-ChildItem -LiteralPath $Carpeta -File -Recurse:$Recursivo)) {
    if ($f.Name.EndsWith($Sufijo, [System.StringComparison]::OrdinalIgnoreCase)) { Add-Instruccion $Lista $Prefijo $Base $f.FullName }
  }
}

# Un objeto JSON ({...}). No vale -is [pscustomobject]: da verdadero hasta con un texto (es un alias de PSObject).
function Test-ObjetoJson($Valor) {
  return ($Valor -is [System.Management.Automation.PSCustomObject])
}

# Un fichero JSON de objeto: { Valor; Ilegible }. Que falte no es ilegible; que exista y no sea un objeto JSON, si.
function Read-ObjetoJson([string]$Fichero) {
  $lectura = Read-JsonFicheroConEstado $Fichero
  $ilegible = ($lectura.Estado -eq 'ilegible') -or ($lectura.Estado -eq 'bien' -and -not (Test-ObjetoJson $lectura.Valor))
  return [pscustomobject]@{ Valor = $lectura.Valor; Ilegible = $ilegible }
}

# La parte de -CopilotHome y de -Repo que lee el doctor: settings.json, los nombres de mcp-config.json y de skills/, y el tamano
# de las instrucciones que la CLI carga siempre (1.0.112). Nunca guarda env, args, headers ni url de los servidores, ni rutas absolutas.
function Get-ConfigCopilot([string]$CopilotHome, [string]$Repo = '', [string[]]$ModelosBaratos = @()) {
  $lecturaAjustes = Read-ObjetoJson (Join-Ruta $CopilotHome 'settings.json')
  $lecturaMcp = Read-ObjetoJson (Join-Ruta $CopilotHome 'mcp-config.json')
  $ilegibles = @()
  if ($lecturaAjustes.Ilegible) { $ilegibles += 'settings.json' }
  if ($lecturaMcp.Ilegible) { $ilegibles += 'mcp-config.json' }
  $ajustes = $lecturaAjustes.Valor
  $modelo = Get-PropiedadJson $ajustes 'model'
  $esfuerzo = Get-PropiedadJson $ajustes 'effortLevel'
  $servidores = Get-PropiedadJson $lecturaMcp.Valor 'mcpServers'
  $nombresMcp = @()
  if (Test-ObjetoJson $servidores) { $nombresMcp = @($servidores.PSObject.Properties | ForEach-Object { $_.Name }) }
  $dirSkills = Join-Ruta $CopilotHome 'skills'
  $nombresSkills = @()
  if (Test-Path -LiteralPath $dirSkills -PathType Container) { $nombresSkills = @(Get-ChildItem -LiteralPath $dirSkills -Directory | ForEach-Object { $_.Name }) }

  $instrucciones = New-Object System.Collections.ArrayList
  $baseCasa = (Get-RutaAbsoluta $CopilotHome).TrimEnd('\', '/')
  Add-Instruccion $instrucciones 'copilot' $baseCasa (Join-Ruta $baseCasa 'copilot-instructions.md')
  Add-InstruccionesCarpeta $instrucciones 'copilot' $baseCasa (Join-Ruta $baseCasa 'instructions') '.instructions.md' $false
  if ($Repo -ne '') {
    $baseRepo = (Get-RutaAbsoluta $Repo).TrimEnd('\', '/')
    foreach ($fichero in @('.github/copilot-instructions.md', 'AGENTS.md', 'CLAUDE.md', 'GEMINI.md')) { Add-Instruccion $instrucciones 'repo' $baseRepo (Join-Ruta $baseRepo $fichero) }
    Add-InstruccionesCarpeta $instrucciones 'repo' $baseRepo (Join-Ruta $baseRepo '.github/instructions') '.instructions.md' $true
    Add-InstruccionesCarpeta $instrucciones 'repo' $baseRepo (Join-Ruta $baseRepo '.claude/rules') '.md' $true
  }

  $modeloLeido = ''
  $modeloIlegible = $false
  if ($modelo -is [string] -and (Test-FormaIdModelo $modelo)) { $modeloLeido = $modelo }
  elseif ($null -ne $modelo -and -not ($modelo -is [string] -and $modelo.Trim() -eq '')) { $modeloIlegible = $true }
  $esfuerzoLeido = ''
  if ($esfuerzo -is [string] -and $esfuerzo -cmatch '^[A-Za-z]{1,16}$') { $esfuerzoLeido = $esfuerzo.ToLowerInvariant() }
  return [pscustomobject]@{
    Ilegibles = $ilegibles
    Modelo = $modeloLeido
    ModeloIlegible = $modeloIlegible
    Esfuerzo = $esfuerzoLeido
    SkillsDesactivadas = @(@(Get-PropiedadJson $ajustes 'disabledSkills') | Where-Object { $_ -is [string] } | ForEach-Object { $_.ToLowerInvariant() })
    ServidoresDesactivados = @(@(Get-PropiedadJson $ajustes 'disabledMcpServers') | Where-Object { $_ -is [string] } | ForEach-Object { $_.ToLowerInvariant() })
    Servidores = $nombresMcp
    Skills = $nombresSkills
    Instrucciones = @($instrucciones)
    ModelosBaratos = @(@($ModelosBaratos) | ForEach-Object { ([string]$_).ToLowerInvariant() })
  }
}

# ============================== LAS REGLAS ==============================
function New-FilaDiagnostico([string]$Id, [string]$Estado, [string]$Dato, [string]$QueHacer = '-') {
  if ($Estado -ne 'AVISO') { $QueHacer = '-' }
  return [pscustomobject]@{ Id = $Id; Estado = $Estado; Dato = $Dato; QueHacer = $QueHacer }
}

function Format-Porcentaje([double]$Parte, [double]$Total) {
  return ((Format-Num ([math]::Round($Parte * 100 / $Total, 1))) + ' %')
}

# Para las reglas con un campo por sesion: avisa de cuantas sesiones tenian el dato.
function Format-ConDato([int]$Con, [int]$Total) {
  if ($Con -lt $Total) { return (' (dato en ' + $Con + ' de ' + $Total + ' sesiones)') }
  return ''
}

# Una lista de textos en una linea, recortada a MaxEnLista.
function Join-Recortado([string[]]$Textos, [string]$Separador = ', ') {
  $lista = @($Textos)
  $max = $script:UmbralesDoctor.MaxEnLista
  if ($lista.Count -le $max) { return ($lista -join $Separador) }
  return ((@($lista | Select-Object -First $max) -join $Separador) + ' y ' + ($lista.Count - $max) + ' mas')
}

# La mediana: con n par, la media de las dos centrales.
function Get-Mediana([double[]]$Valores) {
  $orden = @($Valores | Sort-Object)
  $medio = [int][math]::Floor($orden.Count / 2)
  if ($orden.Count % 2 -eq 1) { return [double]$orden[$medio] }
  return (([double]$orden[$medio - 1] + [double]$orden[$medio]) / 2)
}

# La suma, por clave, de un campo de tablas (una por sesion).
function Get-SumaPorClave($Sesiones, [string]$Campo) {
  $suma = @{}
  foreach ($s in $Sesiones) {
    $tabla = $s.$Campo
    foreach ($k in $tabla.Keys) { $suma[$k] += $tabla[$k] }
  }
  return $suma
}

# Si alguno de los ficheros dados existe y no se puede leer, la fila OMITIDA que lo dice; si no, $null.
function Get-FilaIlegible([string]$Id, $Config, [string[]]$Ficheros) {
  $mal = @($Ficheros | Where-Object { $Config.Ilegibles -contains $_ } | ForEach-Object { $_ + ' no se puede leer' })
  if ($mal.Count -eq 0) { return $null }
  return (New-FilaDiagnostico $Id 'OMITIDA' ($mal -join '; '))
}

function Get-FilaDR01($Sesiones, $Config) {
  $ilegible = Get-FilaIlegible 'DR-01' $Config @('settings.json')
  if ($null -ne $ilegible) { return $ilegible }
  if ($Config.Esfuerzo -eq '') { return (New-FilaDiagnostico 'DR-01' 'BIEN' 'sin effortLevel en settings.json') }
  $estado = 'BIEN'
  if ($script:EsfuerzosAltos -contains $Config.Esfuerzo) { $estado = 'AVISO' }
  return (New-FilaDiagnostico 'DR-01' $estado ('effortLevel = ' + $Config.Esfuerzo) $script:QueHacerDoctor['DR-01'])
}

function Get-FilaDR02($Sesiones, $Config) {
  $ilegible = Get-FilaIlegible 'DR-02' $Config @('settings.json')
  if ($null -ne $ilegible) { return $ilegible }
  if ($Config.ModeloIlegible) { return (New-FilaDiagnostico 'DR-02' 'OMITIDA' 'model no reconocible en settings.json') }
  if ($Config.Modelo -eq '') { return (New-FilaDiagnostico 'DR-02' 'OMITIDA' 'sin model en settings.json') }
  if (@($Config.ModelosBaratos).Count -eq 0) { return (New-FilaDiagnostico 'DR-02' 'OMITIDA' 'sin ModelosBaratos en config.local.psd1') }
  $modelo = $Config.Modelo.ToLowerInvariant()
  if ($modelo -eq 'auto') { return (New-FilaDiagnostico 'DR-02' 'AVISO' 'model = auto: Copilot elige el modelo' $script:QueHacerDoctor['DR-02']) }
  if ($Config.ModelosBaratos -notcontains $modelo) { return (New-FilaDiagnostico 'DR-02' 'AVISO' ('model = ' + $Config.Modelo + ', que no esta en ModelosBaratos') $script:QueHacerDoctor['DR-02']) }
  return (New-FilaDiagnostico 'DR-02' 'BIEN' ('model = ' + $Config.Modelo))
}

function Get-FilaDR03($Sesiones, $Config) {
  $con = @($Sesiones | Where-Object { $_.Esfuerzo -ne '' })
  if ($con.Count -eq 0) { return (New-FilaDiagnostico 'DR-03' 'OMITIDA' 'ninguna sesion tiene esfuerzo') }
  $altas = @($con | Where-Object { $script:EsfuerzosAltos -contains $_.Esfuerzo }).Count
  $estado = 'BIEN'
  if ($altas * 100 -gt $con.Count * $script:UmbralesDoctor.PorcentajeEsfuerzoAlto) { $estado = 'AVISO' }
  $dato = $altas.ToString() + ' de ' + $con.Count + ' sesiones con esfuerzo alto (' + (Format-Porcentaje $altas $con.Count) + ')' + (Format-ConDato $con.Count @($Sesiones).Count)
  return (New-FilaDiagnostico 'DR-03' $estado $dato $script:QueHacerDoctor['DR-01'])
}

function Get-FilaDR04($Sesiones, $Config) {
  if (@($Config.ModelosBaratos).Count -eq 0) { return (New-FilaDiagnostico 'DR-04' 'OMITIDA' 'sin ModelosBaratos en config.local.psd1') }
  $con = @($Sesiones | Where-Object { $null -ne $_.Salida })
  $total = 0.0
  $fuera = 0.0
  foreach ($s in $con) {
    foreach ($modelo in $s.Salida.Keys) {
      $total += $s.Salida[$modelo]
      if ($Config.ModelosBaratos -notcontains $modelo) { $fuera += $s.Salida[$modelo] }
    }
  }
  if ($total -le 0) { return (New-FilaDiagnostico 'DR-04' 'OMITIDA' 'ninguna sesion tiene tokens de salida') }
  $estado = 'BIEN'
  if ($fuera * 100 -gt $total * $script:UmbralesDoctor.PorcentajeSalidaCara) { $estado = 'AVISO' }
  $dato = (Format-Porcentaje $fuera $total) + ' de los tokens de salida, en modelos fuera de ModelosBaratos' + (Format-ConDato $con.Count @($Sesiones).Count)
  return (New-FilaDiagnostico 'DR-04' $estado $dato $script:QueHacerDoctor['DR-04'])
}

function Get-FilaDR05($Sesiones, $Config) {
  $con = @($Sesiones | Where-Object { $null -ne $_.Contexto })
  if ($con.Count -eq 0) { return (New-FilaDiagnostico 'DR-05' 'OMITIDA' 'ninguna sesion tiene tokens de sistema y herramientas') }
  $mediana = Get-Mediana ([double[]]@($con | ForEach-Object { $_.Contexto }))
  $estado = 'BIEN'
  if ($mediana -gt $script:UmbralesDoctor.ContextoMediano) { $estado = 'AVISO' }
  $dato = 'mediana de ' + (Format-Num $mediana) + ' tokens de sistema y herramientas' + (Format-ConDato $con.Count @($Sesiones).Count)
  $ficheros = @($Config.Instrucciones | Sort-Object -Property @{ Expression = 'Bytes'; Descending = $true }, 'Etiqueta' | ForEach-Object { $_.Etiqueta + ' ' + $_.Bytes + ' bytes' })
  $lista = 'no hay ficheros de instrucciones'
  if ($ficheros.Count -gt 0) { $lista = Join-Recortado $ficheros '; ' }
  return (New-FilaDiagnostico 'DR-05' $estado $dato ($script:QueHacerDoctor['DR-05'] + '. Instrucciones que carga siempre: ' + $lista))
}

function Get-FilaDR06($Sesiones, $Config) {
  $total = @($Sesiones).Count
  if ($total -eq 0) { return (New-FilaDiagnostico 'DR-06' 'OMITIDA' 'no hay sesiones') }
  $con = @($Sesiones | Where-Object { $_.Compactaciones -gt 0 }).Count
  $estado = 'BIEN'
  if ($con * 100 -gt $total * $script:UmbralesDoctor.PorcentajeCompactadas) { $estado = 'AVISO' }
  return (New-FilaDiagnostico 'DR-06' $estado ($con.ToString() + ' de ' + $total + ' sesiones con compactacion (' + (Format-Porcentaje $con $total) + ')') $script:QueHacerDoctor['DR-06'])
}

# DR-07 y DR-08: lo que esta configurado, no esta desactivado y no se uso en ninguna sesion del plazo.
function Get-FilaSinUso([string]$Id, [string]$Cosa, [string[]]$Nombres, [string[]]$Desactivados, $Usados) {
  $sinUso = @($Nombres | Where-Object { $Desactivados -notcontains $_.ToLowerInvariant() -and -not $Usados.ContainsKey($_.ToLowerInvariant()) })
  if (@($Nombres).Count -eq 0) { return (New-FilaDiagnostico $Id 'BIEN' ('sin ' + $Cosa)) }
  if ($sinUso.Count -eq 0) { return (New-FilaDiagnostico $Id 'BIEN' (@($Nombres).Count.ToString() + ' ' + $Cosa + ', todos con uso o desactivados')) }
  return (New-FilaDiagnostico $Id 'AVISO' ($sinUso.Count.ToString() + ' ' + $Cosa + ' sin uso en el plazo: ' + (Join-Recortado $sinUso)) $script:QueHacerDoctor[$Id])
}

function Get-FilaDR07($Sesiones, $Config) {
  $ilegible = Get-FilaIlegible 'DR-07' $Config @('settings.json', 'mcp-config.json')
  if ($null -ne $ilegible) { return $ilegible }
  return (Get-FilaSinUso 'DR-07' 'servidores MCP' $Config.Servidores $Config.ServidoresDesactivados (Get-SumaPorClave $Sesiones 'Mcp'))
}

function Get-FilaDR08($Sesiones, $Config) {
  $ilegible = Get-FilaIlegible 'DR-08' $Config @('settings.json')
  if ($null -ne $ilegible) { return $ilegible }
  return (Get-FilaSinUso 'DR-08' 'skills' $Config.Skills $Config.SkillsDesactivadas (Get-SumaPorClave $Sesiones 'Skills'))
}

function Get-FilaDR09($Sesiones, $Config) {
  $llamadas = Get-SumaPorClave $Sesiones 'Llamadas'
  $fallos = Get-SumaPorClave $Sesiones 'Fallos'
  $malas = @(foreach ($herramienta in @($fallos.Keys | Sort-Object)) {
      if ($fallos[$herramienta] -ge $script:UmbralesDoctor.FallosMinimos -and $fallos[$herramienta] * 100 -gt $llamadas[$herramienta] * $script:UmbralesDoctor.PorcentajeFallos) {
        $herramienta + ' ' + $fallos[$herramienta] + ' fallos de ' + $llamadas[$herramienta] + ' llamadas'
      }
    })
  if ($malas.Count -eq 0) { return (New-FilaDiagnostico 'DR-09' 'BIEN' 'ninguna herramienta con muchos fallos') }
  return (New-FilaDiagnostico 'DR-09' 'AVISO' (Join-Recortado $malas) $script:QueHacerDoctor['DR-09'])
}

# DR-10: palabras de shell aprobadas muchas veces que se pueden proponer (ni en la lista de nunca, ni mal formadas, ni denegadas).
function Get-FilaDR10($Sesiones, $Config) {
  $cuentas = Get-SumaPorClave $Sesiones 'Palabras'
  $candidatas = @(foreach ($palabra in $cuentas.Keys) {
      if ($cuentas[$palabra] -ge $script:UmbralesDoctor.AprobacionesRepetidas -and $script:NuncaPermitir -notcontains $palabra) {
        [pscustomobject]@{ Palabra = $palabra; Veces = $cuentas[$palabra] }
      }
    })
  if ($candidatas.Count -eq 0) { return (New-FilaDiagnostico 'DR-10' 'BIEN' 'ninguna orden de shell aprobada muchas veces que se pueda proponer') }
  $orden = @($candidatas | Sort-Object -Property @{ Expression = 'Veces'; Descending = $true }, 'Palabra' | Select-Object -First 5)
  $dato = Join-Recortado @($orden | ForEach-Object { $_.Palabra + ' aprobada ' + $_.Veces + ' veces' })
  $flags = @($orden | ForEach-Object { "--allow-tool='shell(" + $_.Palabra + ":*)'" })
  return (New-FilaDiagnostico 'DR-10' 'AVISO' $dato ($script:QueHacerDoctor['DR-10'] + ' ' + ($flags -join ' ')))
}

function Get-FilaDR11($Sesiones, $Config) {
  $errores = Get-SumaPorClave $Sesiones 'Errores'
  $graves = @(foreach ($tipo in $script:ErroresGraves) { if ($errores[$tipo] -gt 0) { $tipo + ' ' + $errores[$tipo] } })
  if ($graves.Count -eq 0) { return (New-FilaDiagnostico 'DR-11' 'BIEN' 'sin errores de cuota, limite ni autenticacion') }
  return (New-FilaDiagnostico 'DR-11' 'AVISO' ($graves -join ', ') $script:QueHacerDoctor['DR-11'])
}

function Get-FilaDR12($Sesiones, $Config) {
  $hooks = 0
  $agentes = 0
  foreach ($s in $Sesiones) {
    $hooks += $s.HooksFallidos
    $agentes += $s.AgentesFallidos
  }
  $estado = 'BIEN'
  if ($hooks + $agentes -gt 0) { $estado = 'AVISO' }
  return (New-FilaDiagnostico 'DR-12' $estado ($hooks.ToString() + ' hooks y ' + $agentes + ' agentes fallidos') $script:QueHacerDoctor['DR-12'])
}

# DR-13: informativa, nunca avisa.
function Get-FilaDR13($Sesiones, $Config) {
  $con = @($Sesiones | Where-Object { $null -ne $_.Nano })
  $sinDato = @($Sesiones).Count - $con.Count
  if ($con.Count -eq 0) { return (New-FilaDiagnostico 'DR-13' 'OMITIDA' ('ninguna sesion tiene creditos, ' + $sinDato + ' sin dato')) }
  $nano = 0.0
  foreach ($s in $con) { $nano += $s.Nano }
  $creditos = $nano / 1e9
  return (New-FilaDiagnostico 'DR-13' 'BIEN' ((Format-Num $creditos) + ' creditos, media ' + (Format-Num ($creditos / $con.Count)) + ' por sesion, ' + $sinDato + ' sin dato'))
}

# Las 13 filas { Id; Estado (AVISO|BIEN|OMITIDA); Dato; QueHacer } de aplicar las reglas a un resumen y a una configuracion.
function Get-Diagnostico($Resumen, $Config) {
  $sesiones = @($Resumen.Sesiones)
  return @(
    (Get-FilaDR01 $sesiones $Config), (Get-FilaDR02 $sesiones $Config), (Get-FilaDR03 $sesiones $Config), (Get-FilaDR04 $sesiones $Config)
    (Get-FilaDR05 $sesiones $Config), (Get-FilaDR06 $sesiones $Config), (Get-FilaDR07 $sesiones $Config), (Get-FilaDR08 $sesiones $Config)
    (Get-FilaDR09 $sesiones $Config), (Get-FilaDR10 $sesiones $Config), (Get-FilaDR11 $sesiones $Config), (Get-FilaDR12 $sesiones $Config)
    (Get-FilaDR13 $sesiones $Config))
}

# El informe: la tabla Id | Estado | Dato | Que hacer, la linea DOCTOR y el siguiente paso, como lineas de texto.
function Format-InformeDoctor($Filas, $Resumen) {
  $lineas = New-Object System.Collections.ArrayList
  [void]$lineas.Add('Id    | Estado  | Dato | Que hacer')
  foreach ($f in @($Filas)) { [void]$lineas.Add($f.Id.PadRight(5) + ' | ' + $f.Estado.PadRight(7) + ' | ' + $f.Dato + ' | ' + $f.QueHacer) }
  $avisos = @($Filas | Where-Object { $_.Estado -eq 'AVISO' }).Count
  $bien = @($Filas | Where-Object { $_.Estado -eq 'BIEN' }).Count
  $omitidas = @($Filas | Where-Object { $_.Estado -eq 'OMITIDA' }).Count
  $final = 'DOCTOR: ' + $avisos + ' avisos, ' + $bien + ' bien, ' + $omitidas + ' omitidas en ' + @($Resumen.Sesiones).Count + ' sesiones de ' + $Resumen.Dias + ' dias'
  if ($Resumen.SesionesSinLeer -gt 0) { $final += ' (' + $Resumen.SesionesSinLeer + ' sin leer)' }
  [void]$lineas.Add('')
  [void]$lineas.Add($final)
  [void]$lineas.Add('Para recomendaciones con modelo (gastan creditos): /chronicle cost-tips y /chronicle improve')
  return @($lineas)
}
