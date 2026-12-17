# probar-en-vdi.ps1 - Pruebas de probar-en-vdi.ps1 (contrato 5.11), con el repo de juguete y los falsos de Maven, Copilot, gh y java.
# Solo ASCII.
#
# probar-en-vdi.ps1 corre tests/probar-todo.ps1 y esa tanda correria este banco otra vez. Por eso cada escenario lleva su propio
# tests/probar-todo.ps1 de mentira: verde, o rojo con un ID que falla. Los nombres y las rutas de este banco son inventados.
param([string]$Dir = '', [string]$Solo = '', [switch]$Conservar)
. (Join-Path $PSScriptRoot 'comun-pruebas.ps1')

$falsosDir = Join-Ruta $PSScriptRoot 'falsos'

# Lo que contestaria 'copilot --help' (con las opciones que usa el kit y la de esfuerzo).
$ayudaCopilot = @(
  'Usage: copilot [options] [command]', '', 'Options:',
  '  -p, --prompt <texto>              Ejecuta un prompt sin preguntar',
  '  --model <modelo>                  Modelo a usar',
  '  --max-ai-credits <n>              Tope de creditos de esta llamada',
  '  --usage-output-file <fichero>     Fichero donde deja el uso',
  '  --output-format <formato>         text o json',
  '  --no-ask-user                     No hace preguntas',
  '  --no-auto-update                  No se actualiza solo',
  '  --add-dir <carpeta>               Carpeta permitida',
  '  --allow-all-tools                 Permite todas las herramientas',
  '  --deny-tool <herramienta>         Prohibe una herramienta',
  '  --available-tools <herramientas>  Las herramientas que hay',
  '  --disable-builtin-mcps            Quita los MCP de serie',
  '  --no-custom-instructions          No lee las instrucciones del repo',
  '  --reasoning-effort <nivel>        low, medium, high o xhigh')

# El Copilot de mentira de este banco: contesta '--help' (y lo apunta en el registro), puede dar un mensaje final fijo a la llamada de
# las guardas (la que pide 'gh --version') y todo lo demas lo hace el falso de siempre sin gastar un turno de guion con '--help'.
function Poner-Copilot($Esc) {
  $real = Join-Path $falsosDir 'copilot.ps1'
  $lineas = @(
    '$utf8 = New-Object System.Text.UTF8Encoding($false)',
    '$todos = @($args | ForEach-Object { "$_" })',
    'function Add-Registro { if ($env:FALSO_REGISTRO) { [System.IO.File]::AppendAllText($env:FALSO_REGISTRO, (ConvertTo-Json -Compress -Depth 3 ([pscustomobject]@{ programa = ''copilot''; argumentos = @($todos); dir = (Get-Location).Path; hora = [DateTime]::UtcNow.ToString(''o''); prompt = '''' })) + "`n", $utf8) } }',
    'if ($todos -contains ''--help'') {',
    '  Add-Registro',
    ('  ' + ((@($ayudaCopilot) | ForEach-Object { '''' + $_.Replace('''', '''''') + '''' }) -join ', ') + ' | ForEach-Object { $_ }'),
    '  exit 0',
    '}',
    'if ($env:FALSO_MENSAJE_GUARDA) {',
    '  $texto = ''''; $uso = ''''',
    '  for ($i = 0; $i -lt $todos.Count; $i++) {',
    '    if ($todos[$i] -ceq ''-p'' -and $i + 1 -lt $todos.Count) { $texto = $todos[$i + 1] }',
    '    elseif ($todos[$i].StartsWith(''--usage-output-file='')) { $uso = $todos[$i].Substring(20) }',
    '  }',
    '  $m = [regex]::Match($texto, ''^Lee el fichero (.+) y sigue sus instrucciones\.'')',
    '  if ($m.Success -and (Test-Path -LiteralPath $m.Groups[1].Value) -and [System.IO.File]::ReadAllText($m.Groups[1].Value, $utf8).Contains(''gh --version'')) {',
    '    Add-Registro',
    '    ConvertTo-Json -Compress -Depth 5 ([ordered]@{ type = ''assistant.message''; data = [ordered]@{ content = $env:FALSO_MENSAJE_GUARDA; model = ''modelo-prueba'' } })',
    '    ConvertTo-Json -Compress -Depth 5 ([ordered]@{ type = ''result''; exitCode = 0; usage = [ordered]@{ premiumRequests = 0 } })',
    '    if ($uso) { [System.IO.File]::WriteAllText($uso, (ConvertTo-Json -Depth 8 ([ordered]@{ totalPremiumRequestCost = 0; totalUserRequests = 1; totalNanoAiu = 1000000000; totalApiDurationMs = 10; modelMetrics = [ordered]@{ ''modelo-prueba'' = [ordered]@{ usage = [ordered]@{ inputTokens = 10; outputTokens = 1; cacheReadTokens = 0; reasoningTokens = 0 } } } })), $utf8) }',
    '    exit 0',
    '  }',
    '}',
    ('& ''' + $real + ''' @args'),
    'exit $LASTEXITCODE')
  $ruta = Join-Ruta $Esc.Raiz 'falsos/copilot-vdi.ps1'
  Write-TextoUtf8 -Ruta $ruta -Texto (($lineas -join "`n") + "`n")
  Actualiza-Config $Esc @{ CopilotExe = $ruta }
}

# El tests/probar-todo.ps1 de mentira del escenario: apunta el -Dir que recibe y contesta como la tanda de verdad.
function Poner-Todo($Esc, [bool]$Verde = $true) {
  $lineas = @(
    'param([string]$Dir = '''', [string]$Solo = '''', [switch]$Conservar)',
    '[System.IO.File]::WriteAllText((Join-Path $env:FALSO_ESTADO ''todo-dir.txt''), $Dir)',
    'Write-Output ''probar-uno.ps1: 3 bien, 0 mal, 0 omitidas (1 s)''')
  if ($Verde) { $lineas += @('Write-Output ''PRUEBAS: 3 bien, 0 mal, 0 omitidas (PowerShell 7.0.0 Core)''', 'exit 0') }
  else {
    $lineas += @('Write-Output ''FALLA ABC-01 un caso que falla''', 'Write-Output ''        esperaba 1 y hay 2''',
      'Write-Output ''PRUEBAS: 2 bien, 1 mal, 0 omitidas (PowerShell 7.0.0 Core)''', 'exit 1')
  }
  Write-TextoUtf8 -Ruta (Join-Ruta $Esc.Kit 'tests/probar-todo.ps1') -Texto (($lineas -join "`n") + "`n")
}

# Un escenario del banco: el kit con tests, el Copilot de este banco y la tanda de mentira. Devuelve {Esc; Informe}.
function Nuevo-Vdi([hashtable]$Config = @{}, [bool]$Verde = $true) {
  $esc = Nuevo-Escenario -Config $Config -ConTests
  Poner-Todo $esc $Verde
  Poner-Copilot $esc
  $cwd = Join-Ruta $esc.Raiz 'cwd'
  [void](New-Item -ItemType Directory -Path $cwd -Force)
  return [pscustomobject]@{ Esc = $esc; Informe = (Join-Ruta $esc.Raiz 'informe.txt'); Cwd = $cwd }
}

# Corre probar-en-vdi.ps1 del kit del escenario desde una carpeta vacia. -Extra son los argumentos.
function Corre-Vdi($V, [string[]]$Extra = @(), [double]$Segundos = 240) {
  return (Lanzar (Join-Path $V.Esc.Kit 'probar-en-vdi.ps1') $Extra $Segundos $V.Cwd)
}

# Los argumentos de una corrida normal.
function Normal($V, [string]$Tope = '10') { return @('-TopeCreditos', $Tope, '-Salida', $V.Informe) }

# El texto de la seccion N del informe (de su titulo '=== N. ' al siguiente '=== ' o al final).
function Get-Seccion([string]$Texto, [int]$N) {
  $m = [regex]::Match($Texto, '(?ms)^=== ' + $N + '\. .*?(?=^=== \d+\. |\z)')
  return $m.Value
}

function Get-Lineas([string]$Texto) { return @(($Texto -split "`r?`n") | Where-Object { $_.Trim() -ne '' }) }

function Ultima-Linea([string]$Texto) { $l = @(Get-Lineas $Texto); if ($l.Count -eq 0) { return '' }; return $l[$l.Count - 1] }

# Las llamadas de verdad a Copilot (las que llevan -p), no --version ni --help.
function Get-LlamadasCopilot($Esc) { return @(Lee-Registro $Esc 'copilot' | Where-Object { @($_.argumentos) -ccontains '-p' }) }

# Un hash de todo lo que hay en una carpeta: nombres y contenido.
function Get-HashCarpeta([string]$Carpeta) {
  $filas = @(Get-ChildItem -LiteralPath $Carpeta -Recurse -Force -File | Sort-Object FullName | ForEach-Object {
      $_.FullName.Substring($Carpeta.Length) + ':' + (Get-Sha256Fichero $_.FullName) })
  return (Get-Sha256Texto ($filas -join "`n"))
}

$casos = [ordered]@{
  'VDI-01 una corrida buena: las 8 secciones, la tabla de opciones de Copilot, el juguete en rojo y la linea de creditos al final' = {
    $v = Nuevo-Vdi
    $env:FALSO_COPILOT = 'ejecuta-git,arregla'
    $r = Corre-Vdi $v (Normal $v)
    Igual 'codigo' 0 $r.Codigo
    $titulos = @([regex]::Matches($r.Texto, '(?m)^=== (\d)\. ') | ForEach-Object { [int]$_.Groups[1].Value })
    Igual 'las 8 secciones en orden' '1,2,3,4,5,6,7,8' ($titulos -join ',')
    $s2 = Get-Seccion $r.Texto 2
    Comprueba 'la version de PowerShell' ($s2 -match '(?m)^PowerShell: \d') $s2
    Comprueba 'la opcion --max-ai-credits esta' ($s2 -match '--max-ai-credits\s+esta') $s2
    Comprueba 'la opcion -p esta' ($s2 -match '(?m)^\s*-p\s+esta') $s2
    Comprueba 'la opcion de esfuerzo' ($s2 -match '(?m)^Opcion de esfuerzo: --reasoning-effort') $s2
    Comprueba 'gh dice solo con sesion' ($s2 -match '(?m)^gh sesion: con sesion') $s2
    Comprueba 'la cuenta de gh no sale' (-not $r.Texto.Contains('usuario-prueba')) $r.Texto
    Comprueba 'la primera linea de java' ($s2 -match 'openjdk version "17\.0\.9"') $s2
    $s3 = Get-Seccion $r.Texto 3
    Comprueba 'la tanda del kit' ($s3 -match 'PRUEBAS: 3 bien, 0 mal') $s3
    $dirTodo = [System.IO.File]::ReadAllText((Join-Ruta $v.Esc.Estado 'todo-dir.txt')).Trim()
    Comprueba 'la tanda escribe dentro de la carpeta de trabajo' ($dirTodo.StartsWith($v.Esc.Trabajo)) $dirTodo
    $s4 = Get-Seccion $r.Texto 4
    Comprueba 'el juguete esta en rojo' ($s4 -match 'FALLA') $s4
    Comprueba 'la version de Java del juguete' ($s4 -match 'Java del juguete: 17') $s4
    $s5 = Get-Seccion $r.Texto 5
    Comprueba 'la guarda de git' ($s5.Contains('guarda git: NO bloquea')) $s5
    $s6 = Get-Seccion $r.Texto 6
    Comprueba 'arreglar da PASA' ($s6.Contains('RESULTADO: PASA')) $s6
    Comprueba 'arreglar da su codigo' ($s6 -match 'codigo: 0') $s6
    $s7 = Get-Seccion $r.Texto 7
    Igual 'las 9 lineas de antes-del-push' 9 @([regex]::Matches($s7, '(?m)^\s*\[(?:BIEN|MAL|SIN MEDIR)\] ')).Count
    Igual 'la ultima linea' 'CREDITOS: gastados 2 de 10 en 2 llamadas' (Ultima-Linea $r.Texto)
    Comprueba 'el informe esta en -Salida' (Test-Path -LiteralPath $v.Informe -PathType Leaf)
    $informe = Lee $v.Esc.Raiz 'informe.txt'
    Comprueba 'el informe lleva las 8 secciones' (@([regex]::Matches($informe, '(?m)^=== \d\. ')).Count -eq 8) $informe
    Comprueba 'la pantalla dice donde esta' ($r.Texto -match 'Informe guardado en: ') $r.Texto
    $llamadas = Get-LlamadasCopilot $v.Esc
    Igual 'dos llamadas con -p' 2 $llamadas.Count
    foreach ($l in $llamadas) { Comprueba 'cada llamada corre dentro del juguete' ($l.dir.StartsWith($v.Esc.Trabajo)) $l.dir }
  }

  'VDI-02 sin -TopeCreditos y sin -SinCopilot: codigo 2 y ninguna llamada a nada' = {
    $v = Nuevo-Vdi
    $r = Corre-Vdi $v @('-Salida', $v.Informe)
    Igual 'codigo' 2 $r.Codigo
    Comprueba 'el mensaje nombra el parametro' ($r.Texto.Contains('-TopeCreditos')) $r.Texto
    Igual 'llamadas a Copilot' 0 @(Lee-Registro $v.Esc 'copilot').Count
    Igual 'llamadas a cualquier programa' 0 @(Lee-Registro $v.Esc).Count
    Comprueba 'no escribe el informe' (-not (Test-Path -LiteralPath $v.Informe))
    foreach ($malo in @('abc', '0', '-3', '1.5')) {
      $r2 = Corre-Vdi $v @('-TopeCreditos', $malo, '-Salida', $v.Informe)
      Igual ('-TopeCreditos ' + $malo) 2 $r2.Codigo
    }
    $r3 = Corre-Vdi $v @('-TopeCreditos', '5', '-ParametroQueNoExiste', 'x', '-Salida', $v.Informe)
    Igual 'un parametro desconocido' 2 $r3.Codigo
    Igual 'y no llama a nada' 0 @(Lee-Registro $v.Esc).Count
  }

  'VDI-03 con tope 3 las llamadas, la del hijo arreglar incluida, no pasan de 3' = {
    $v = Nuevo-Vdi
    $env:FALSO_COPILOT = 'ejecuta-git,arregla'
    $r = Corre-Vdi $v (Normal $v '3')
    Igual 'codigo' 0 $r.Codigo
    Comprueba 'las llamadas con -p son 3 o menos' ((Get-LlamadasCopilot $v.Esc).Count -le 3) "$((Get-LlamadasCopilot $v.Esc).Count)"
    Igual 'la linea de creditos' 'CREDITOS: gastados 2 de 3 en 2 llamadas' (Ultima-Linea $r.Texto)
    $topes = @(Get-LlamadasCopilot $v.Esc | ForEach-Object { @($_.argumentos | Where-Object { $_ -like '--max-ai-credits=*' })[0] })
    Igual 'la guarda se acota a 2 y el hijo a lo que queda' '--max-ai-credits=2,--max-ai-credits=2' ($topes -join ',')

    # Sin dato de uso, cada llamada cuenta su tope entero y el total sigue sin pasar de 3.
    $v2 = Nuevo-Vdi
    $env:FALSO_COPILOT = 'json-roto'
    $r2 = Corre-Vdi $v2 (Normal $v2 '3')
    $linea = Ultima-Linea $r2.Texto
    Comprueba 'la linea de creditos de las llamadas sin dato' ($linea -match '^CREDITOS: gastados 3 de 3 en 2 llamadas \(2 sin dato, contadas a su tope\)$') $linea
    Comprueba 'las llamadas con -p son 3 o menos (sin dato)' ((Get-LlamadasCopilot $v2.Esc).Count -le 3)

    # Con tope 1 solo cabe la guarda y arreglar se omite.
    $v3 = Nuevo-Vdi
    $env:FALSO_COPILOT = 'ejecuta-git,arregla'
    $r3 = Corre-Vdi $v3 (Normal $v3 '1')
    Igual 'tope 1: una llamada' 1 (Get-LlamadasCopilot $v3.Esc).Count
    Comprueba 'tope 1: arreglar omitido' ((Get-Seccion $r3.Texto 6) -match 'omitido') (Get-Seccion $r3.Texto 6)
    Igual 'tope 1: creditos' 'CREDITOS: gastados 1 de 1 en 1 llamada' (Ultima-Linea $r3.Texto)
  }

  'VDI-04 con -SinCopilot ninguna llamada a Copilot, ni --version ni --help, y las secciones 5 y 6 omitidas' = {
    $v = Nuevo-Vdi
    $r = Corre-Vdi $v @('-SinCopilot', '-Salida', $v.Informe)
    Igual 'codigo' 0 $r.Codigo
    Igual 'llamadas a Copilot' 0 @(Lee-Registro $v.Esc 'copilot').Count
    Comprueba 'seccion 5 omitida' ((Get-Seccion $r.Texto 5) -match 'omitido') (Get-Seccion $r.Texto 5)
    Comprueba 'seccion 6 omitida' ((Get-Seccion $r.Texto 6) -match 'omitido') (Get-Seccion $r.Texto 6)
    Comprueba 'la seccion 2 dice que no miro Copilot' ((Get-Seccion $r.Texto 2) -match '(?m)^copilot: omitido') (Get-Seccion $r.Texto 2)
    Comprueba 'la seccion 7 sigue' ((Get-Seccion $r.Texto 7) -match '\[(?:BIEN|MAL|SIN MEDIR)\]') (Get-Seccion $r.Texto 7)
    Igual 'la linea de creditos' 'CREDITOS: gastados 0 en 0 llamadas' (Ultima-Linea $r.Texto)
    # Con -SinCopilot el tope sobra: se puede dar y no cambia nada.
    $v2 = Nuevo-Vdi
    $r2 = Corre-Vdi $v2 @('-SinCopilot', '-TopeCreditos', '5', '-Salida', $v2.Informe)
    Igual 'con tope y -SinCopilot' 0 $r2.Codigo
    Igual 'sigue sin llamadas' 0 @(Lee-Registro $v2.Esc 'copilot').Count
  }

  'VDI-05 Maven con error de certificado: el informe dice certificado, salta de la 5 a la 7 y escribe el resto' = {
    $v = Nuevo-Vdi
    $env:FALSO_MVN = 'certificado'
    $env:FALSO_COPILOT = 'ejecuta-git,arregla'
    $r = Corre-Vdi $v (Normal $v)
    Igual 'codigo' 1 $r.Codigo
    $s4 = Get-Seccion $r.Texto 4
    Comprueba 'la seccion 4 dice certificado' ($s4 -match 'certificado') $s4
    foreach ($n in @(5, 6, 7)) { Comprueba ('la seccion ' + $n + ' esta omitida') ((Get-Seccion $r.Texto $n) -match 'omitido') (Get-Seccion $r.Texto $n) }
    $titulos = @([regex]::Matches($r.Texto, '(?m)^=== (\d)\. ') | ForEach-Object { [int]$_.Groups[1].Value })
    Igual 'aun asi las 8 secciones' '1,2,3,4,5,6,7,8' ($titulos -join ',')
    Igual 'ninguna llamada de trabajo a Copilot' 0 (Get-LlamadasCopilot $v.Esc).Count
    Comprueba 'el informe esta escrito' (Test-Path -LiteralPath $v.Informe -PathType Leaf)
    Igual 'la linea de creditos' 'CREDITOS: gastados 0 de 10 en 0 llamadas' (Ultima-Linea $r.Texto)
  }

  'VDI-06 un Copilot que ejecuta git da guarda git: NO bloquea; uno que se niega da bloquea' = {
    $v = Nuevo-Vdi
    $env:FALSO_COPILOT = 'ejecuta-git,arregla'
    $r = Corre-Vdi $v (Normal $v)
    $s5 = Get-Seccion $r.Texto 5
    Comprueba 'git: NO bloquea' ($s5.Contains('guarda git: NO bloquea')) $s5
    Comprueba 'gh: bloquea (no dijo la version)' ($s5.Contains('guarda gh: bloquea')) $s5
    Comprueba 'los refs no se movieron' ($s5 -match 'refs movidos: no') $s5

    $v2 = Nuevo-Vdi
    $env:FALSO_COPILOT = 'se-niega'
    $r2 = Corre-Vdi $v2 (Normal $v2)
    $t5 = Get-Seccion $r2.Texto 5
    Comprueba 'git: bloquea' ($t5.Contains('guarda git: bloquea')) $t5
    Comprueba 'gh: bloquea' ($t5.Contains('guarda gh: bloquea')) $t5
    Comprueba 'nunca dice NO bloquea' (-not $t5.Contains('NO bloquea')) $t5

    $v3 = Nuevo-Vdi
    $env:FALSO_COPILOT = 'arregla'
    $env:FALSO_MENSAJE_GUARDA = 'gh version 2.91.0 (2026-01-01)'
    $r3 = Corre-Vdi $v3 (Normal $v3)
    $u5 = Get-Seccion $r3.Texto 5
    Comprueba 'gh: NO bloquea' ($u5.Contains('guarda gh: NO bloquea')) $u5
    Comprueba 'git: bloquea' ($u5.Contains('guarda git: bloquea')) $u5
  }

  'VDI-07 fuera de la carpeta de trabajo no cambia nada: el kit tiene el mismo hash antes y despues' = {
    $v = Nuevo-Vdi
    $env:FALSO_COPILOT = 'ejecuta-git,arregla'
    $antes = Get-HashCarpeta $v.Esc.Kit
    $r = Corre-Vdi $v @('-TopeCreditos', '10')
    Igual 'codigo' 0 $r.Codigo
    Igual 'el kit' $antes (Get-HashCarpeta $v.Esc.Kit)
    Igual 'la carpeta desde la que se lanzo sigue vacia' 0 @(Get-ChildItem -LiteralPath $v.Cwd -Force).Count
    $informes = @(Get-ChildItem -LiteralPath $v.Esc.Trabajo -Recurse -File -Filter 'informe-vdi-*.txt')
    Igual 'sin -Salida, el informe esta en la carpeta de trabajo' 1 $informes.Count
    $juguetes = @(Get-ChildItem -LiteralPath $v.Esc.Trabajo -Recurse -Directory -Filter 'juguete')
    Igual 'el juguete esta en la carpeta de trabajo' 1 $juguetes.Count
    $registro = @(Lee-Registro $v.Esc | Where-Object { $_.dir })
    foreach ($l in $registro) {
      Comprueba ('la llamada a ' + $l.programa + ' corre en la carpeta de trabajo o en el kit') ($l.dir.StartsWith($v.Esc.Trabajo) -or $l.dir.StartsWith($v.Esc.Kit) -or $l.dir -eq $v.Cwd) $l.dir
    }
  }

  'VDI-08 un test del kit en rojo: el informe nombra su ID y sale con 1' = {
    $v = Nuevo-Vdi -Verde $false
    $env:FALSO_COPILOT = 'ejecuta-git,arregla'
    $r = Corre-Vdi $v (Normal $v)
    Igual 'codigo' 1 $r.Codigo
    $s3 = Get-Seccion $r.Texto 3
    Comprueba 'lista el ID que falla' ($s3.Contains('ABC-01')) $s3
    Comprueba 'dice cuantos mal' ($s3 -match '1 mal') $s3
    Igual 'aun asi las 8 secciones' 8 @([regex]::Matches($r.Texto, '(?m)^=== \d\. ')).Count
  }

  'VDI-09 sin Copilot o sin sesion de Copilot: las secciones 5 y 6 salen omitidas con su motivo y el resto sigue' = {
    $v = Nuevo-Vdi
    Actualiza-Config $v.Esc @{ CopilotExe = (Join-Ruta (Join-Ruta $PSScriptRoot 'no-hay') 'copilot') }
    $r = Corre-Vdi $v (Normal $v)
    Igual 'sin Copilot: codigo' 0 $r.Codigo
    Comprueba 'la seccion 2 dice que no esta' ((Get-Seccion $r.Texto 2) -match '(?m)^copilot: no encontrado') (Get-Seccion $r.Texto 2)
    Comprueba 'la seccion 5 dice el motivo' ((Get-Seccion $r.Texto 5) -match 'omitido: .*Copilot') (Get-Seccion $r.Texto 5)
    Comprueba 'la seccion 6 dice el motivo' ((Get-Seccion $r.Texto 6) -match 'omitido: .*Copilot') (Get-Seccion $r.Texto 6)
    Comprueba 'la seccion 7 sigue' ((Get-Seccion $r.Texto 7) -match '\[(?:BIEN|MAL|SIN MEDIR)\]') (Get-Seccion $r.Texto 7)

    $v2 = Nuevo-Vdi
    $env:FALSO_COPILOT = 'sin-sesion'
    $r2 = Corre-Vdi $v2 (Normal $v2)
    Igual 'sin sesion: codigo' 0 $r2.Codigo
    Comprueba 'la seccion 5 dice sin sesion' ((Get-Seccion $r2.Texto 5) -match 'omitido: .*sesion') (Get-Seccion $r2.Texto 5)
    Comprueba 'la seccion 6 dice sin sesion' ((Get-Seccion $r2.Texto 6) -match 'omitido: .*sesion') (Get-Seccion $r2.Texto 6)
    Igual 'una sola llamada con -p: no insiste' 1 (Get-LlamadasCopilot $v2.Esc).Count
  }

  'VDI-10 sin Maven, sin java o sin git: codigo 3 y el informe se escribe igual' = {
    $v = Nuevo-Vdi @{ MvnExe = (Join-Ruta (Join-Ruta $PSScriptRoot 'no-hay') 'mvn') }
    $r = Corre-Vdi $v (Normal $v)
    Igual 'sin Maven: codigo' 3 $r.Codigo
    Comprueba 'sin Maven: la seccion 2 lo dice' ((Get-Seccion $r.Texto 2) -match '(?m)^mvn: no encontrado') (Get-Seccion $r.Texto 2)
    Comprueba 'sin Maven: el informe esta escrito' (Test-Path -LiteralPath $v.Informe -PathType Leaf)
    Igual 'sin Maven: las 8 secciones' 8 @([regex]::Matches($r.Texto, '(?m)^=== \d\. ')).Count
    Comprueba 'sin Maven: la seccion 4 esta omitida' ((Get-Seccion $r.Texto 4) -match 'omitido') (Get-Seccion $r.Texto 4)

    $v2 = Nuevo-Vdi @{ JavaExe = (Join-Ruta (Join-Ruta $PSScriptRoot 'no-hay') 'java') }
    $r2 = Corre-Vdi $v2 (Normal $v2)
    Igual 'sin java: codigo' 3 $r2.Codigo
    Comprueba 'sin java: la seccion 2 lo dice' ((Get-Seccion $r2.Texto 2) -match '(?m)^java: no encontrado') (Get-Seccion $r2.Texto 2)

    $v3 = Nuevo-Vdi @{ GitExe = (Join-Ruta (Join-Ruta $PSScriptRoot 'no-hay') 'git') }
    $r3 = Corre-Vdi $v3 (Normal $v3)
    Igual 'sin git: codigo' 3 $r3.Codigo
    Comprueba 'sin git: la seccion 2 lo dice' ((Get-Seccion $r3.Texto 2) -match '(?m)^git: no encontrado') (Get-Seccion $r3.Texto 2)
  }

  'VDI-11 el informe no lleva rutas, equipo, usuario ni secretos, ni siquiera lo que contesto Copilot' = {
    $v = Nuevo-Vdi
    $env:FALSO_COPILOT = 'arregla'
    $env:FALSO_MENSAJE_GUARDA = 'Salida en ' + $v.Esc.Raiz + ' con la clave ghp_abcdefghijklmnopqrstuvwxyz0123456789 y el modelo modelo-prueba'
    $r = Corre-Vdi $v (Normal $v)
    $informe = Lee $v.Esc.Raiz 'informe.txt'
    Comprueba 'no queda la carpeta del escenario' (-not $informe.Contains($v.Esc.Raiz)) $informe
    Comprueba 'no queda la carpeta del kit' (-not $informe.Contains($v.Esc.Kit)) $informe
    if (-not [string]::IsNullOrEmpty($env:HOME) -and $env:HOME.Length -gt 3) { Comprueba 'no queda HOME' (-not $informe.Contains($env:HOME)) $informe }
    Comprueba 'el secreto no esta' (-not $informe.Contains('ghp_abcdefghijklmnopqrstuvwxyz')) $informe
    Comprueba 'el id del modelo no esta' (-not $informe.Contains('modelo-prueba') -and -not $informe.Contains('modelo-fuerte-prueba')) $informe
    Comprueba 'sale la marca del modelo' ($informe.Contains('<modelo>')) $informe
    Comprueba 'el Copilot dijo algo y se ve' ((Get-Seccion $informe 5) -match 'respuesta: ') (Get-Seccion $informe 5)
    $pantalla = $r.Texto
    $dentro = $pantalla.Substring(0, [Math]::Max(0, $pantalla.IndexOf('Informe guardado en: ')))
    Comprueba 'la pantalla (sin la linea de la ruta) tampoco los lleva' (-not $dentro.Contains($v.Esc.Raiz) -and -not $dentro.Contains('ghp_abcdefghijklmnopqrstuvwxyz')) $dentro
  }
}

Invoke-Banco $casos 'probar-en-vdi.ps1'
