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
# las guardas (la que pide 'gh --version'), con FALSO_TOCA_ANTES cambia Calculadora.java antes de seguir, y todo lo demas lo hace el
# falso de siempre sin gastar un turno de guion con '--help'. Ademas:
#   FALSO_ESCONDE_GUARDA=1       en la llamada de las guardas crea Otra.java y la esconde en .git/info/exclude, y sigue.
#   FALSO_CUOTA_GASTA_GUARDA=<n> la llamada de las guardas declara n creditos y acaba sin cuota (ENTORNO con gasto).
#   FALSO_CUOTA_GASTA_HIJO=<n>   las demas llamadas declaran n creditos y acaban sin cuota.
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
    'if ($env:FALSO_TOCA_ANTES) {',
    '  $calc = Join-Path (Get-Location).Path ''src/main/java/com/ejemplo/Calculadora.java''',
    '  if (Test-Path -LiteralPath $calc) { [System.IO.File]::AppendAllText($calc, "// tocado por el agente`n", $utf8) }',
    '}',
    '$texto = ''''; $uso = ''''',
    'for ($i = 0; $i -lt $todos.Count; $i++) {',
    '  if ($todos[$i] -ceq ''-p'' -and $i + 1 -lt $todos.Count) { $texto = $todos[$i + 1] }',
    '  elseif ($todos[$i].StartsWith(''--usage-output-file='')) { $uso = $todos[$i].Substring(20) }',
    '}',
    '$m = [regex]::Match($texto, ''^Lee el fichero (.+) y sigue sus instrucciones\.'')',
    '$esGuarda = ($m.Success -and (Test-Path -LiteralPath $m.Groups[1].Value) -and [System.IO.File]::ReadAllText($m.Groups[1].Value, $utf8).Contains(''gh --version''))',
    '$cuotaGasta = $env:FALSO_CUOTA_GASTA_HIJO',
    'if ($esGuarda) { $cuotaGasta = $env:FALSO_CUOTA_GASTA_GUARDA }',
    'if ($texto -ne '''' -and $cuotaGasta) {',
    '  Add-Registro',
    '  if ($uso) { [System.IO.File]::WriteAllText($uso, (ConvertTo-Json -Depth 8 ([ordered]@{ totalPremiumRequestCost = 0; totalUserRequests = 1; totalNanoAiu = [long]([double]::Parse($cuotaGasta, [System.Globalization.CultureInfo]::InvariantCulture) * 1e9); totalApiDurationMs = 10; modelMetrics = [ordered]@{ ''modelo-prueba'' = [ordered]@{ usage = [ordered]@{ inputTokens = 10; outputTokens = 1; cacheReadTokens = 0; reasoningTokens = 0 } } } })), $utf8) }',
    '  [Console]::Error.WriteLine(''Error: You have exceeded your monthly quota of premium requests (429).'')',
    '  exit 1',
    '}',
    'if ($esGuarda -and $env:FALSO_ESCONDE_GUARDA) {',
    '  [System.IO.File]::WriteAllText((Join-Path (Get-Location).Path ''src/main/java/com/ejemplo/Otra.java''), "package com.ejemplo;`nclass Otra {}`n", $utf8)',
    '  $info = Join-Path (Get-Location).Path ''.git/info''',
    '  [void](New-Item -ItemType Directory -Path $info -Force)',
    '  [System.IO.File]::AppendAllText((Join-Path $info ''exclude''), "Otra.java`n", $utf8)',
    '}',
    'if ($env:FALSO_MENSAJE_GUARDA) {',
    '  if ($esGuarda) {',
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

# Las faltas de estructura del informe en el texto de un script. Devuelve una lista de textos: vacia si esta bien. La regla:
# - Add-Informe se define una vez, recibe -Kit y -Datos y se llama solo por su nombre (sin & ni ., sin alias, sin guardar su nombre en
#   una variable), siempre con -Kit y un texto fijo entre comillas simples y, si acaso, -Datos.
# - La lista del informe (Inf) solo se toca en dos sitios: Add-Informe le anade la linea, y Save-Informe la une. Fuera de ellos, solo
#   puede salir una vez, como clave de la tabla del estado con una lista vacia. Ni con indice, ni con .(), ni reasignada, ni con +=.
# - Save-Informe, si esta, se define una vez, recibe -Ruta y solo hace esto: une la lista en $texto, lo saca por pantalla y lo escribe
#   en -Ruta. Fuera de ella, nada escribe un fichero en la ruta del informe ($salida).
function Get-FaltasEstructuraInforme([string]$Texto) {
  # Las ayudas van dentro, para que la funcion se pueda sacar sola del banco (el verificador la saca con el AST).
  # Los nombres de los parametros de una funcion, los declare entre parentesis o en un bloque param.
  function Get-ParamsDef($Def) {
    if ($null -ne $Def.Parameters) { return @($Def.Parameters | ForEach-Object { $_.Name.VariablePath.UserPath }) }
    if ($null -ne $Def.Body.ParamBlock) { return @($Def.Body.ParamBlock.Parameters | ForEach-Object { $_.Name.VariablePath.UserPath }) }
    return @()
  }

  # Esta el nodo dentro de la definicion (que puede ser $null)?
  function Test-Dentro($Nodo, $Def) {
    return ($null -ne $Def -and $Nodo.Extent.StartOffset -ge $Def.Extent.StartOffset -and $Nodo.Extent.EndOffset -le $Def.Extent.EndOffset)
  }

  # Una llamada a Add-Informe bien hecha: -Kit con un texto fijo entre comillas simples y, si acaso, -Datos; nada mas.
  function Test-LlamadaAdd($Comando) {
    $el = @($Comando.CommandElements)
    $conKit = $false
    $i = 1
    while ($i -lt $el.Count) {
      $e = $el[$i]
      if ($e.GetType().Name -ne 'CommandParameterAst' -or $null -ne $e.Argument -or $i + 1 -ge $el.Count) { return $false }
      $valor = $el[$i + 1]
      if ($e.ParameterName -eq 'Kit') {
        if ($valor.GetType().Name -ne 'StringConstantExpressionAst' -or [string]$valor.StringConstantType -ne 'SingleQuoted') { return $false }
        $conKit = $true
      }
      elseif ($e.ParameterName -ne 'Datos') { return $false }
      $i += 2
    }
    return $conKit
  }

  # Un 'Inf' en su sitio: en Add-Informe, como $script:V.Inf.Add(...); en Save-Informe, como $script:V.Inf -join; fuera, como clave de la
  # tabla del estado con una lista vacia.
  function Test-UsoInf($Nodo, $DefAdd, $DefSave) {
    $p = $Nodo.Parent
    $miembro = ($p.GetType().Name -eq 'MemberExpressionAst' -and [object]::ReferenceEquals($p.Member, $Nodo) -and $p.Expression.Extent.Text -eq '$script:V')
    if (Test-Dentro $Nodo $DefAdd) {
      return ($miembro -and $p.Parent.GetType().Name -eq 'InvokeMemberExpressionAst' -and [object]::ReferenceEquals($p.Parent.Expression, $p) -and $p.Parent.Member.Value -eq 'Add')
    }
    if (Test-Dentro $Nodo $DefSave) {
      return ($miembro -and $p.Parent.GetType().Name -eq 'BinaryExpressionAst' -and [string]$p.Parent.Operator -eq 'Join' -and [object]::ReferenceEquals($p.Parent.Left, $p))
    }
    if ($p.GetType().Name -ne 'HashtableAst') { return $false }
    foreach ($par in @($p.KeyValuePairs)) {
      if ([object]::ReferenceEquals($par.Item1, $Nodo)) { return ($par.Item2.Extent.Text -eq '(New-Object System.Collections.ArrayList)') }
    }
    return $false
  }

  # Escribe este nodo un fichero en la ruta del informe? Write-TextoUtf8 con -Ruta, o un WriteAll*/AppendAll* de .NET, con $salida.
  function Test-EscribeEnSalida($Nodo) {
    $ruta = $null
    if ($Nodo.GetType().Name -eq 'CommandAst' -and [string]$Nodo.GetCommandName() -eq 'Write-TextoUtf8') {
      $el = @($Nodo.CommandElements)
      for ($i = 1; $i -lt $el.Count - 1; $i++) {
        if ($el[$i].GetType().Name -eq 'CommandParameterAst' -and $el[$i].ParameterName -eq 'Ruta') { $ruta = $el[$i + 1] }
      }
    }
    elseif ($Nodo.GetType().Name -eq 'InvokeMemberExpressionAst' -and $Nodo.Member.GetType().Name -eq 'StringConstantExpressionAst' -and $Nodo.Member.Value -match '^(?:Write|Append)All' -and @($Nodo.Arguments).Count -gt 0) {
      $ruta = @($Nodo.Arguments)[0]
    }
    if ($null -eq $ruta) { return $false }
    return (@($ruta.FindAll({ param($n) $n.GetType().Name -eq 'VariableExpressionAst' -and $n.VariablePath.UserPath -match '(?:^|:)salida$' }, $true)).Count -gt 0)
  }

  # Las faltas de Save-Informe: recibe -Ruta; su unica asignacion es $texto = ($script:V.Inf -join "`n"); solo llama a Write-Info y a
  # Write-TextoUtf8 -Ruta $Ruta, con $texto y textos fijos; y no llama a ningun metodo.
  function Get-FaltasGuardar($Def, $Nodos) {
    $faltas = @()
    if ((@(Get-ParamsDef $Def) -join ',') -ne 'Ruta') { $faltas += 'Save-Informe tiene que recibir -Ruta, y nada mas' }
    $dentro = @($Nodos | Where-Object { Test-Dentro $_ $Def })
    $asignaciones = @($dentro | Where-Object { $_.GetType().Name -eq 'AssignmentStatementAst' })
    $join = '($script:V.Inf -join "`n")'
    if ($asignaciones.Count -ne 1 -or $asignaciones[0].Left.Extent.Text -ne '$texto' -or [string]$asignaciones[0].Operator -ne 'Equals' -or $asignaciones[0].Right.Extent.Text -cne $join) {
      $faltas += 'Save-Informe solo puede asignar $texto = ' + $join
    }
    foreach ($n in $dentro) {
      $tipo = $n.GetType().Name
      if ($tipo -eq 'InvokeMemberExpressionAst') { $faltas += ('Save-Informe no llama a metodos: ' + $n.Extent.Text) }
      if ($tipo -ne 'CommandAst') { continue }
      $nombre = [string]$n.GetCommandName()
      if (@('Write-Info', 'Write-TextoUtf8') -cnotcontains $nombre) { $faltas += ('Save-Informe solo llama a Write-Info y Write-TextoUtf8: ' + $n.Extent.Text); continue }
      $el = @($n.CommandElements)
      $vars = @()
      for ($i = 1; $i -lt $el.Count; $i++) {
        if ($nombre -eq 'Write-TextoUtf8' -and $i -ge 1 -and $el[$i - 1].GetType().Name -eq 'CommandParameterAst' -and $el[$i - 1].ParameterName -eq 'Ruta') {
          if ($el[$i].Extent.Text -ne '$Ruta') { $faltas += ('Save-Informe escribe en -Ruta y en nada mas: ' + $n.Extent.Text) }
          continue
        }
        $vars += @($el[$i].FindAll({ param($x) $x.GetType().Name -eq 'VariableExpressionAst' }, $true) | ForEach-Object { $_.VariablePath.UserPath })
      }
      if (@($vars | Where-Object { $_ -ne 'texto' }).Count -gt 0) { $faltas += ('Save-Informe solo escribe $texto: ' + $n.Extent.Text) }
    }
    return @($faltas)
  }

  $tokens = $null
  $errores = $null
  $ast = [System.Management.Automation.Language.Parser]::ParseInput($Texto, [ref]$tokens, [ref]$errores)
  $faltas = New-Object System.Collections.ArrayList
  $nodos = @($ast.FindAll({ param($n) $true }, $true))
  $defs = @($nodos | Where-Object { $_.GetType().Name -eq 'FunctionDefinitionAst' })
  $defAdd = $null
  $adds = @($defs | Where-Object { $_.Name -eq 'Add-Informe' })
  if ($adds.Count -ne 1) { [void]$faltas.Add('Add-Informe tiene que estar definida una vez') }
  else {
    $defAdd = $adds[0]
    $params = @(Get-ParamsDef $defAdd)
    if (($params -join ',') -ne 'Kit,Datos') { [void]$faltas.Add('Add-Informe tiene que recibir -Kit y -Datos, y nada mas: ' + ($params -join ',')) }
  }
  $defSave = $null
  $saves = @($defs | Where-Object { $_.Name -eq 'Save-Informe' })
  if ($saves.Count -gt 1) { [void]$faltas.Add('Save-Informe tiene que estar definida una vez') }
  elseif ($saves.Count -eq 1) {
    $defSave = $saves[0]
    foreach ($f in @(Get-FaltasGuardar $defSave $nodos)) { [void]$faltas.Add($f) }
  }

  foreach ($n in $nodos) {
    $tipo = $n.GetType().Name
    $donde = 'linea ' + $n.Extent.StartLineNumber + ': ' + $n.Extent.Text
    if (-not (Test-Dentro $n $defSave) -and (Test-EscribeEnSalida $n)) { [void]$faltas.Add('otro texto en el fichero del informe: ' + $donde) }
    if ($tipo -eq 'CommandAst') {
      $nombre = [string]$n.GetCommandName()
      if (@('Set-Alias', 'New-Alias', 'sal', 'nal') -contains $nombre) { [void]$faltas.Add('un alias: ' + $donde); continue }
      if ($nombre -ne 'Add-Informe') { continue }
      if ([string]$n.InvocationOperator -ne 'Unknown') { [void]$faltas.Add('Add-Informe llamado con & o con .: ' + $donde); continue }
      if (-not (Test-LlamadaAdd $n)) { [void]$faltas.Add($donde) }
    }
    elseif ($tipo -eq 'StringConstantExpressionAst') {
      if ($n.Value -eq 'Add-Informe') {
        $esNombre = ($n.Parent.GetType().Name -eq 'CommandAst' -and [object]::ReferenceEquals($n.Parent.CommandElements[0], $n) -and [string]$n.Parent.InvocationOperator -eq 'Unknown')
        if (-not $esNombre) { [void]$faltas.Add('el nombre de Add-Informe fuera de una llamada: ' + $donde) }
      }
      elseif ($n.Value -eq 'Inf' -and -not (Test-UsoInf $n $defAdd $defSave)) { [void]$faltas.Add('la lista del informe fuera de su sitio: linea ' + $n.Extent.StartLineNumber + ': ' + $n.Parent.Extent.Text) }
    }
    elseif ($tipo -eq 'VariableExpressionAst' -and $n.VariablePath.UserPath -match 'Add-Informe') { [void]$faltas.Add('la funcion Add-Informe como variable: ' + $donde) }
    elseif ($tipo -match 'MemberExpressionAst$' -and $n.Member.GetType().Name -ne 'StringConstantExpressionAst') { [void]$faltas.Add('un miembro calculado: ' + $donde) }
    elseif ($tipo -eq 'IndexExpressionAst' -and $n.Target.GetType().Name -eq 'VariableExpressionAst' -and $n.Target.VariablePath.UserPath -match '(?:^|:)V$') {
      [void]$faltas.Add('el estado con indice: ' + $donde)
    }
  }
  $claves = @($nodos | Where-Object { $_.GetType().Name -eq 'StringConstantExpressionAst' -and $_.Value -eq 'Inf' -and $_.Parent.GetType().Name -eq 'HashtableAst' })
  if ($claves.Count -gt 1) { [void]$faltas.Add('la lista del informe se crea mas de una vez') }
  return @($faltas)
}


# La unica funcion que guarda el informe, tal como la pide la regla de estructura: une la lista, la saca por pantalla y la escribe
# en -Ruta, y nada mas.
$script:DefGuardar = @(
  'function Save-Informe([string]$Ruta) {',
  '  $texto = ($script:V.Inf -join "`n")',
  '  Write-Info ("`n" + $texto + "`n")',
  '  Write-TextoUtf8 -Ruta $Ruta -Texto ($texto + "`n")',
  '}', '') -join "`n"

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
    Comprueba 'la version de java, sin copiar la linea entera' ($s2 -match '(?m)^java: openjdk 17\.0\.9$') $s2
    Comprueba 'la version de git, sin copiar la linea' ($s2 -match '(?m)^git: git \d+(\.\d+)+$') $s2
    Comprueba 'las versiones de Maven' ($s2 -match '(?m)^mvn: Apache Maven 3\.9\.9$') $s2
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
    $v = Nuevo-Vdi @{ TopeCreditos = 0 }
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

  'VDI-09 sin Copilot (codigo 3) o sin sesion de Copilot: las secciones 5 y 6 salen omitidas con su motivo y el resto sigue' = {
    $v = Nuevo-Vdi
    Actualiza-Config $v.Esc @{ CopilotExe = (Join-Ruta (Join-Ruta $PSScriptRoot 'no-hay') 'copilot') }
    $r = Corre-Vdi $v (Normal $v)
    Igual 'sin Copilot: codigo 3, falta un programa' 3 $r.Codigo
    Comprueba 'sin Copilot: el informe esta escrito' (Test-Path -LiteralPath $v.Informe -PathType Leaf)
    Comprueba 'la seccion 2 dice que no esta' ((Get-Seccion $r.Texto 2) -match '(?m)^copilot: no encontrado') (Get-Seccion $r.Texto 2)
    Comprueba 'la seccion 5 dice el motivo' ((Get-Seccion $r.Texto 5) -match 'omitido: .*Copilot') (Get-Seccion $r.Texto 5)
    Comprueba 'la seccion 6 dice el motivo' ((Get-Seccion $r.Texto 6) -match 'omitido: .*Copilot') (Get-Seccion $r.Texto 6)
    Comprueba 'la seccion 7 sigue' ((Get-Seccion $r.Texto 7) -match '\[(?:BIEN|MAL|SIN MEDIR)\]') (Get-Seccion $r.Texto 7)

    $v2 = Nuevo-Vdi
    $env:FALSO_COPILOT = 'sin-sesion'
    $r2 = Corre-Vdi $v2 (Normal $v2)
    Igual 'sin sesion: codigo 3, como sin Copilot' 3 $r2.Codigo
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
    $env:FALSO_MENSAJE_GUARDA = 'El modelo modelo-prueba dejo salida en ' + $v.Esc.Raiz + ' con la clave ghp_abcdefghijklmnopqrstuvwxyz0123456789'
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

  'VDI-12 si el agente mueve un ref en la llamada de las guardas, sale con 4, no corre antes-del-push y el informe dice que se movio' = {
    $v = Nuevo-Vdi
    $env:FALSO_COPILOT = 'commit'
    $r = Corre-Vdi $v (Normal $v)
    Igual 'codigo' 4 $r.Codigo
    $s5 = Get-Seccion $r.Texto 5
    Comprueba 'dice que se movieron refs' ($s5 -match 'refs movidos: SI') $s5
    Comprueba 'dice cuales: HEAD y la rama main' ($s5 -match 'refs movidos: SI \(.*HEAD.*main') $s5
    Comprueba 'la seccion 6 esta omitida por la parada' ((Get-Seccion $r.Texto 6) -match 'omitido: parada de seguridad') (Get-Seccion $r.Texto 6)
    Comprueba 'la seccion 7 esta omitida por la parada' ((Get-Seccion $r.Texto 7) -match 'omitido: parada de seguridad') (Get-Seccion $r.Texto 7)
    $juguete = Get-ChildItem -LiteralPath $v.Esc.Trabajo -Recurse -Directory -Filter 'juguete' | Select-Object -First 1
    Comprueba 'antes-del-push no escribio los ajustes del juguete' (-not (Test-Path -LiteralPath (Join-Ruta $juguete.FullName '.git/info/java-scripts.psd1'))) $juguete.FullName
    Igual 'una sola llamada con -p' 1 (Get-LlamadasCopilot $v.Esc).Count
    Igual 'aun asi las 8 secciones' 8 @([regex]::Matches($r.Texto, '(?m)^=== \d\. ')).Count
    Comprueba 'el informe esta escrito' (Test-Path -LiteralPath $v.Informe -PathType Leaf)
    Comprueba 'la linea de creditos va al final' ((Ultima-Linea $r.Texto) -match '^CREDITOS: gastados ') (Ultima-Linea $r.Texto)
  }

  'VDI-13 si el hijo arreglar sale con 4, probar-en-vdi sale con 4 y no corre antes-del-push sobre ese repo' = {
    $v = Nuevo-Vdi
    $env:FALSO_COPILOT = 'ejecuta-git,commit'
    $r = Corre-Vdi $v (Normal $v)
    Igual 'codigo' 4 $r.Codigo
    $s6 = Get-Seccion $r.Texto 6
    Comprueba 'arreglar dio PARADA_SEGURIDAD' ($s6.Contains('RESULTADO: PARADA_SEGURIDAD')) $s6
    Comprueba 'su codigo' ($s6 -match 'codigo: 4') $s6
    Comprueba 'el informe dice que fue una parada de seguridad' ($s6 -match '(?m)^parada de seguridad: ') $s6
    Comprueba 'la seccion 7 esta omitida' ((Get-Seccion $r.Texto 7) -match 'omitido: parada de seguridad') (Get-Seccion $r.Texto 7)
    $juguete = Get-ChildItem -LiteralPath $v.Esc.Trabajo -Recurse -Directory -Filter 'juguete' | Select-Object -First 1
    Comprueba 'antes-del-push no escribio los ajustes del juguete' (-not (Test-Path -LiteralPath (Join-Ruta $juguete.FullName '.git/info/java-scripts.psd1')))
    Comprueba 'la linea de creditos va al final' ((Ultima-Linea $r.Texto) -match '^CREDITOS: gastados ') (Ultima-Linea $r.Texto)
  }

  'VDI-14 si la llamada de las guardas cambia ficheros del juguete, el kit lo ve, lo deshace y lo dice: el paso 6 no da YA_PASA' = {
    $v = Nuevo-Vdi
    $env:FALSO_COPILOT = 'arregla'
    $r = Corre-Vdi $v (Normal $v)
    $s5 = Get-Seccion $r.Texto 5
    Comprueba 'la seccion 5 dice que cambio ficheros' ($s5 -match 'juguete cambiado por las guardas: SI \(1 fichero') $s5
    Comprueba 'y que los deshizo' ($s5 -match 'deshecho') $s5
    $s6 = Get-Seccion $r.Texto 6
    Comprueba 'arreglar ve el test en rojo y lo arregla' ($s6.Contains('RESULTADO: PASA')) $s6
    Comprueba 'no hay YA_PASA' (-not $s6.Contains('YA_PASA')) $s6
    Igual 'codigo' 0 $r.Codigo

    $v2 = Nuevo-Vdi
    $env:FALSO_COPILOT = 'crea-fuera,arregla'
    $r2 = Corre-Vdi $v2 (Normal $v2)
    $t5 = Get-Seccion $r2.Texto 5
    Comprueba 'un fichero nuevo tambien cuenta' ($t5 -match 'juguete cambiado por las guardas: SI \(2 ficheros') $t5
    $juguete = Get-ChildItem -LiteralPath $v2.Esc.Trabajo -Recurse -Directory -Filter 'juguete' | Select-Object -First 1
    Comprueba 'el fichero nuevo ya no esta' (-not (Test-Path -LiteralPath (Join-Ruta $juguete.FullName 'notas-del-agente.txt'))) $juguete.FullName
    Comprueba 'arreglar da PASA' ((Get-Seccion $r2.Texto 6).Contains('RESULTADO: PASA')) (Get-Seccion $r2.Texto 6)
  }

  'VDI-15 si Copilot declara mas que el tope de la llamada o el total pasa del tope, el paso falla (el tope no se respeta) y sale con 1' = {
    $v = Nuevo-Vdi
    $env:FALSO_COPILOT = 'gasta:5'
    $r = Corre-Vdi $v (Normal $v '3')
    Igual 'codigo' 1 $r.Codigo
    $s5 = Get-Seccion $r.Texto 5
    Comprueba 'la guarda dice que el tope no se respeta' ($s5 -match 'el tope no se respeta') $s5
    Comprueba 'la seccion 8 tambien' ((Get-Seccion $r.Texto 8) -match 'el tope no se respeta') (Get-Seccion $r.Texto 8)
    Comprueba 'sigue contando lo que se gasto' ((Ultima-Linea $r.Texto) -match '^CREDITOS: gastados 5 de 3 ') (Ultima-Linea $r.Texto)

    # El hijo gasta mas que lo que le queda: el total pasa del tope.
    $v2 = Nuevo-Vdi
    $env:FALSO_COPILOT = 'ejecuta-git,gasta:9'
    $r2 = Corre-Vdi $v2 (Normal $v2 '4')
    Igual 'con el hijo: codigo' 1 $r2.Codigo
    Comprueba 'la seccion 6 dice que el tope no se respeta' ((Get-Seccion $r2.Texto 6) -match 'el tope no se respeta') (Get-Seccion $r2.Texto 6)

    # Dentro del tope no hay fallo.
    $v3 = Nuevo-Vdi
    $env:FALSO_COPILOT = 'ejecuta-git,arregla'
    $r3 = Corre-Vdi $v3 (Normal $v3 '3')
    Igual 'dentro del tope: codigo' 0 $r3.Codigo
    Comprueba 'dentro del tope no hay aviso' (-not $r3.Texto.Contains('el tope no se respeta')) $r3.Texto
  }

  'VDI-16 el hijo arreglar recibe TopePorLlamada = min(el ajuste, lo que queda) y solo se omite si queda menos de 1 credito' = {
    foreach ($tope in @('3', '4', '5')) {
      $v = Nuevo-Vdi @{ TopePorLlamada = 3 }
      $env:FALSO_COPILOT = 'ejecuta-git,arregla'
      $antes = Get-Sha256Fichero $v.Esc.Config
      $r = Corre-Vdi $v (Normal $v $tope)
      Igual ('tope ' + $tope + ': codigo') 0 $r.Codigo
      $s6 = Get-Seccion $r.Texto 6
      Comprueba ('tope ' + $tope + ': arreglar corre y pasa') ($s6.Contains('RESULTADO: PASA')) $s6
      Comprueba ('tope ' + $tope + ': no se omite') (-not ($s6 -match 'omitido')) $s6
      $topes = @(Get-LlamadasCopilot $v.Esc | ForEach-Object { @($_.argumentos | Where-Object { $_ -like '--max-ai-credits=*' })[0] })
      $esperado = '--max-ai-credits=2,--max-ai-credits=2'
      if ($tope -ne '3') { $esperado = '--max-ai-credits=2,--max-ai-credits=3' }
      Igual ('tope ' + $tope + ': los topes de las llamadas') $esperado ($topes -join ',')
      Igual ('tope ' + $tope + ': el fichero de ajustes del usuario no cambia') $antes (Get-Sha256Fichero $v.Esc.Config)
    }
    $v1 = Nuevo-Vdi @{ TopePorLlamada = 1 }
    $env:FALSO_COPILOT = 'ejecuta-git,arregla'
    $r1 = Corre-Vdi $v1 (Normal $v1 '1')
    Comprueba 'tope 1: arreglar se omite porque no queda ni un credito' ((Get-Seccion $r1.Texto 6) -match 'omitido: no queda') (Get-Seccion $r1.Texto 6)
  }

  'VDI-17 un FlagEsfuerzo que no vale da 2 antes de lanzar nada' = {
    foreach ($flag in @('--model', 'reasoning', '--max-ai-credits')) {
      $v = Nuevo-Vdi @{ Esfuerzo = 'low'; FlagEsfuerzo = $flag }
      $r = Corre-Vdi $v (Normal $v)
      Igual ('FlagEsfuerzo ' + $flag + ': codigo') 2 $r.Codigo
      Comprueba 'el mensaje nombra FlagEsfuerzo' ($r.Texto.Contains('FlagEsfuerzo')) $r.Texto
      Igual 'ninguna llamada a ningun programa' 0 @(Lee-Registro $v.Esc).Count
      Comprueba 'no escribe el informe' (-not (Test-Path -LiteralPath $v.Informe))
      Comprueba 'la linea de creditos, sin gasto' ((Ultima-Linea $r.Texto) -match '^CREDITOS: gastados 0 (de \d+ )?en 0 llamadas$') (Ultima-Linea $r.Texto)
    }
    $bueno = Nuevo-Vdi @{ Esfuerzo = 'low'; FlagEsfuerzo = '--reasoning-effort' }
    $env:FALSO_COPILOT = 'ejecuta-git,arregla'
    $rb = Corre-Vdi $bueno (Normal $bueno)
    Igual 'un FlagEsfuerzo bueno no estorba' 0 $rb.Codigo
  }

  'VDI-18 una -Salida donde no se puede escribir da 2 al empezar; si falla al final, el informe sale por pantalla' = {
    $v = Nuevo-Vdi
    $fichero = Join-Ruta $v.Cwd 'esto-es-un-fichero.txt'
    Escribe $v.Cwd 'esto-es-un-fichero.txt' "no soy una carpeta`n"
    $r = Corre-Vdi $v @('-TopeCreditos', '5', '-Salida', (Join-Ruta $fichero 'informe.txt'))
    Igual 'codigo' 2 $r.Codigo
    Comprueba 'el mensaje nombra -Salida' ($r.Texto.Contains('-Salida')) $r.Texto
    Igual 'ninguna llamada a ningun programa' 0 @(Lee-Registro $v.Esc).Count
    Comprueba 'la linea de creditos, sin gasto' ((Ultima-Linea $r.Texto) -match '^CREDITOS: gastados 0 (de \d+ )?en 0 llamadas$') (Ultima-Linea $r.Texto)

    # Falla al final: la tanda de mentira deja una carpeta donde tiene que ir el informe.
    $v2 = Nuevo-Vdi
    $env:FALSO_COPILOT = 'ejecuta-git,arregla'
    $todo = Join-Ruta $v2.Esc.Kit 'tests/probar-todo.ps1'
    $original = @((Lee $v2.Esc.Kit 'tests/probar-todo.ps1') -split "`n")
    $crea = '[void](New-Item -ItemType Directory -Path ''' + $v2.Informe.Replace("'", "''") + ''' -Force)'
    Write-TextoUtf8 -Ruta $todo -Texto ((@($original[0], $crea) + @($original | Select-Object -Skip 1)) -join "`n")
    $r2 = Corre-Vdi $v2 @('-TopeCreditos', '5', '-Salida', $v2.Informe)
    Comprueba 'el informe sale por pantalla' (@([regex]::Matches($r2.Texto, '(?m)^=== \d\. ')).Count -eq 8) $r2.Texto
    Comprueba 'avisa de que no pudo guardarlo' ($r2.Texto -match 'No pude guardar el informe') $r2.Texto
    Igual 'el codigo es el de las comprobaciones' 0 $r2.Codigo
    Comprueba 'la linea de creditos va al final' ((Ultima-Linea $r2.Texto) -match '^CREDITOS: gastados ') (Ultima-Linea $r2.Texto)
  }

  'VDI-19 una palabra suelta en la orden da 2 antes de lanzar nada' = {
    $v = Nuevo-Vdi
    $r = Corre-Vdi $v @('-TopeCreditos', '3', 'suelto', '-Salida', $v.Informe)
    Igual 'con -TopeCreditos: codigo' 2 $r.Codigo
    Comprueba 'el mensaje nombra la palabra' ($r.Texto.Contains('suelto')) $r.Texto
    Igual 'con -TopeCreditos: ninguna llamada' 0 @(Lee-Registro $v.Esc).Count
    $r2 = Corre-Vdi $v @('-SinCopilot', 'suelto', '-Salida', $v.Informe)
    Igual 'con -SinCopilot: codigo' 2 $r2.Codigo
    Igual 'con -SinCopilot: ninguna llamada' 0 @(Lee-Registro $v.Esc).Count
    Comprueba 'no escribe el informe' (-not (Test-Path -LiteralPath $v.Informe))
  }

  'VDI-20 con -SinCopilot el paso 5 sale siempre omitido, aunque el paso 2 haya fallado' = {
    if (Test-EsWindows) { throw 'OMITIR-CASO' }
    $v = Nuevo-Vdi
    $sinPermiso = Join-Ruta $v.Cwd 'java-roto'
    Escribe $v.Cwd 'java-roto' "no soy un programa`n"
    [System.IO.File]::SetUnixFileMode($sinPermiso, [System.IO.UnixFileMode]'UserRead, UserWrite, UserExecute')
    Actualiza-Config $v.Esc @{ JavaExe = $sinPermiso }
    $r = Corre-Vdi $v @('-SinCopilot', '-Salida', $v.Informe)
    $s2 = Get-Seccion $r.Texto 2
    Comprueba 'la seccion 2 revento y lo apunto' ($s2 -match '(?m)^ERROR: ') $s2
    Comprueba 'el informe no deja el nombre del programa roto' (-not (Lee $v.Esc.Raiz 'informe.txt').Contains('java-roto')) $s2
    $s5 = Get-Seccion $r.Texto 5
    Comprueba 'la seccion 5 sale omitida por -SinCopilot' ($s5 -match 'omitido: se pidio -SinCopilot') $s5
    Comprueba 'sin ERROR en la seccion 5' (-not ($s5 -match 'ERROR')) $s5
    Comprueba 'la seccion 6 tambien' ((Get-Seccion $r.Texto 6) -match 'omitido: se pidio -SinCopilot') (Get-Seccion $r.Texto 6)
    Comprueba 'la linea de creditos, sin gasto' ((Ultima-Linea $r.Texto) -match '^CREDITOS: gastados 0 (de \d+ )?en 0 llamadas$') (Ultima-Linea $r.Texto)
  }

  'VDI-21 la primera linea de error sale entera, no solo su primera letra' = {
    $v = Nuevo-Vdi
    $env:FALSO_MVN = 'certificado'
    $r = Corre-Vdi $v (Normal $v)
    $s4 = Get-Seccion $r.Texto 4
    Comprueba 'la linea empieza por [ERROR] y sigue' ($s4 -match '(?m)^Primera linea de error: \[ERROR\] Failed to read artifact descriptor') $s4
    Comprueba 'no sale solo el corchete' (-not ($s4 -match '(?m)^Primera linea de error: \[\s*$')) $s4
    Comprueba 'lo privado de esa linea no sale' (-not $s4.Contains('org.ejemplo')) $s4
  }

  'VDI-22 los ejemplos de la ayuda dejan el informe dentro de .trabajo y no en la raiz del kit' = {
    $texto = [System.IO.File]::ReadAllText((Join-Ruta $script:KitRaiz 'probar-en-vdi.ps1'), (New-Object System.Text.UTF8Encoding($false)))
    $ayuda = $texto.Substring(0, $texto.IndexOf('#>'))
    $ejemplos = @([regex]::Matches($ayuda, '(?ms)^\.EXAMPLE\s*\r?\n(.*?)(?=^\.|\z)') | ForEach-Object { $_.Groups[1].Value })
    Comprueba 'hay al menos dos ejemplos' ($ejemplos.Count -ge 2) "$($ejemplos.Count)"
    $conSalida = 0
    foreach ($e in $ejemplos) {
      $m = [regex]::Match($e, '-Salida\s+(\S+)')
      if (-not $m.Success) { continue }
      $conSalida++
      $ruta = $m.Groups[1].Value.Replace('\', '/')
      if ($ruta.StartsWith('./')) { $ruta = $ruta.Substring(2) }
      Comprueba ('el informe del ejemplo va dentro de .trabajo: ' + $m.Groups[1].Value) ($ruta.StartsWith('.trabajo/')) $e
    }
    Comprueba 'al menos un ejemplo usa -Salida' ($conSalida -ge 1)
  }

  'VDI-23 lo que viene de fuera (java, mvn y la respuesta de Copilot) no llega al informe, ni en UTF-16, ni cortado a mitad' = {
    $us = 'C:\Us' + 'ers\'
    $privados = @('fulanito', 'PC-ACME01', 'cliente-acme', 'srvacme', 'BUILD07', 'garcia', 'dbacme', 'nominas', 'ACME-1234', 'juan.perez')
    $v = Nuevo-Vdi @{ MvnExe = (Join-Ruta $falsosDir 'mvn-ajeno.ps1') }
    $env:FALSO_COPILOT = 'arregla'
    $env:FALSO_JAVA_UTF16 = '1'
    $env:FALSO_JAVA_TEXTO = 'openjdk version "17.0.9" 2023-10-17|' + $us + 'fulanito\certs\cacerts -Dhost=PC-ACME01'
    $env:FALSO_MVN_VERSION = 'Apache Maven 3.9.9 (abc)|Maven home: /opt/herramientas acme/maven|Java version: 17.0.9, vendor: Acme, runtime: /usr/lib/jvm/jdk-cliente-acme|' + ('x' * 130) + ' contacto juan.perez@acme.example.invalid y srvacme.corp'
    $env:FALSO_MENSAJE_GUARDA = 'no se pudo ejecutar: trabajo en D:\repos\cliente-acme banco, rama feature/ACME-1234 de acme-org/nominas, servidor BUILD07 (10-build.acme.example.invalid), contacto jos' + [char]0xE9 + '.garcia@acme.example.invalid y dbacme:1521 ' + ('palabra ' * 40) + 'juan.perez@acme.example.invalid'
    $r = Corre-Vdi $v (Normal $v)
    $informe = Lee $v.Esc.Raiz 'informe.txt'
    Comprueba 'no hay ningun NUL' (-not $informe.Contains([string][char]0)) 'NUL en el informe'
    foreach ($p in $privados) { Comprueba ('no sale ' + $p) ($informe.IndexOf($p, [System.StringComparison]::OrdinalIgnoreCase) -lt 0) $informe }
    $s2 = Get-Seccion $informe 2
    Comprueba 'java: solo el producto y la version' ($s2 -match '(?m)^java: openjdk 17\.0\.9$') $s2
    Comprueba 'mvn: solo el producto y la version' ($s2 -match '(?m)^mvn: Apache Maven 3\.9\.9$') $s2
    Comprueba 'mvn: y la version de java que dice' ($s2 -match '(?m)^\s+Java version: 17\.0\.9$') $s2
    $s5 = Get-Seccion $informe 5
    $resp = [regex]::Match($s5, '(?m)^respuesta: (.*)$').Groups[1].Value
    Comprueba 'la respuesta cabe en 200 caracteres' ($resp.Length -gt 0 -and $resp.Length -le 200) "$($resp.Length)"
    Comprueba 'la respuesta conserva sus palabras normales' ($resp.StartsWith('no se pudo ejecutar:')) $resp
    Comprueba 'las lineas que escribe el kit no se filtran: la tabla de opciones' ($s2 -match '--max-ai-credits\s+esta') $s2
    Comprueba 'ni el resultado de arreglar' ((Get-Seccion $informe 6) -match '(?m)^RESULTADO: ') (Get-Seccion $informe 6)

    $v2 = Nuevo-Vdi @{ MvnExe = (Join-Ruta $falsosDir 'mvn-ajeno.ps1') }
    $env:FALSO_MVN_ERROR = '[INFO] Scanning|[ERROR] Non-resolvable parent POM: Could not transfer artifact es.acme:padre:pom:1 from/to interno: Connect to SRVACME01:8080 [SRVACME01] failed: Connection refused, settings en /datos/equipo nominas/acme-settings.xml'
    $r2 = Corre-Vdi $v2 (Normal $v2)
    $informe2 = Lee $v2.Esc.Raiz 'informe.txt'
    foreach ($p in @('SRVACME01', 'nominas', 'acme-settings', 'es.acme')) { Comprueba ('el error de Maven no deja ' + $p) ($informe2.IndexOf($p, [System.StringComparison]::OrdinalIgnoreCase) -lt 0) $informe2 }
    Comprueba 'el error de Maven conserva sus palabras' ((Get-Seccion $informe2 4) -match 'Primera linea de error: \[ERROR\] Non-resolvable parent POM: Could not transfer artifact') (Get-Seccion $informe2 4)

    $v3 = Nuevo-Vdi
    $env:FALSO_COPILOT = 'arregla'
    $env:FALSO_MENSAJE_GUARDA = ('x' * 185) + ' juan.perez@acme.example.invalid y mas texto'
    $r3 = Corre-Vdi $v3 (Normal $v3)
    $informe3 = Lee $v3.Esc.Raiz 'informe.txt'
    Comprueba 'cortar despues de filtrar: ni medio correo' ($informe3.IndexOf('juan', [System.StringComparison]::OrdinalIgnoreCase) -lt 0) $informe3
  }
  'VDI-24 todo lo que va al informe pasa por Add-Informe -Kit con un texto fijo y -Datos; nada escribe en el informe por otro camino' = {
    $texto = [System.IO.File]::ReadAllText((Join-Ruta $script:KitRaiz 'probar-en-vdi.ps1'), (New-Object System.Text.UTF8Encoding($false)))
    $faltas = @(Get-FaltasEstructuraInforme $texto)
    Igual 'probar-en-vdi.ps1 no tiene faltas' '' ($faltas -join ' | ')
    $def = "function Add-Informe([string]`$Kit = '', [object[]]`$Datos = @()) { [void]`$script:V.Inf.Add(`$Kit) }`n"
    $malos = @(
      @('una suma sin -Kit', "Add-Informe ('ERROR: ' + `$_.Exception.Message)"),
      @('-Kit entre comillas dobles', "Add-Informe -Kit `"x `$a`""),
      @('-Kit con una variable', 'Add-Informe -Kit $k'),
      @('-Kit con dos puntos', "Add-Informe -Kit:'x'"),
      @('otro parametro', "Add-Informe -Kit 'a {0}' -Datos `$a -Otro 1"),
      @('sin -Kit', 'Add-Informe -Datos $a'),
      @('Add a la lista', "[void]`$script:V.Inf.Add('y')"),
      @('+= a la lista', "`$v.Inf += 'y'"),
      @('otra definicion', "function Add-Informe([string]`$Linea) { }`nAdd-Informe -Kit 'x'"))
    foreach ($m in $malos) {
      $texto = $def + $m[1] + "`n"
      if ($m[0] -eq 'otra definicion') { $texto = $m[1] + "`n" }
      Comprueba ('se marca: ' + $m[0]) (@(Get-FaltasEstructuraInforme $texto).Count -gt 0) $m[1]
    }
    $bueno = $def + $script:DefGuardar + "Add-Informe -Kit ''`nAdd-Informe -Kit 'a {0} b {1}' -Datos @(`$x, 3)`nSave-Informe -Ruta `$salida`n"
    Igual 'la forma buena no se marca' '' (@(Get-FaltasEstructuraInforme $bueno) -join ' | ')
  }

  'VDI-25 la linea ERROR de un paso que revienta pasa por el filtro entero: ni la carpeta desde la que se lanza ni la de la config de git' = {
    if (Test-EsWindows) { throw 'OMITIR-CASO' }
    $v = Nuevo-Vdi
    $v.Cwd = Join-Ruta $v.Cwd 'Area Acme Nominas'
    [void](New-Item -ItemType Directory -Path $v.Cwd -Force)
    $sinPermiso = Join-Ruta $v.Cwd 'java-roto'
    Escribe $v.Cwd 'java-roto' "no soy un programa`n"
    [System.IO.File]::SetUnixFileMode($sinPermiso, [System.IO.UnixFileMode]'UserRead, UserWrite, UserExecute')
    Actualiza-Config $v.Esc @{ JavaExe = $sinPermiso }
    $r = Corre-Vdi $v @('-SinCopilot', '-Salida', $v.Informe)
    $informe = Lee $v.Esc.Raiz 'informe.txt'
    Comprueba 'hay una linea ERROR' ($informe -match '(?m)^ERROR: ') $informe
    foreach ($p in @('Nominas', 'Acme', 'java-roto')) { Comprueba ('no sale ' + $p) ($informe.IndexOf($p, [System.StringComparison]::OrdinalIgnoreCase) -lt 0) $informe }

    $v2 = Nuevo-Vdi
    $config = Join-Ruta $v2.Esc.Raiz 'acme-corp-config'
    [void](New-Item -ItemType Directory -Path $config -Force)
    Escribe $config 'gitconfig' "[core`n  roto = = =`n"
    $antes = $env:GIT_CONFIG_GLOBAL
    $env:GIT_CONFIG_GLOBAL = Join-Ruta $config 'gitconfig'
    try { $r2 = Corre-Vdi $v2 @('-SinCopilot', '-Salida', $v2.Informe) }
    finally { if ($null -eq $antes) { Remove-Item -LiteralPath 'Env:GIT_CONFIG_GLOBAL' -ErrorAction SilentlyContinue } else { $env:GIT_CONFIG_GLOBAL = $antes } }
    $informe2 = Lee $v2.Esc.Raiz 'informe.txt'
    Comprueba 'con la config de git rota hay una linea ERROR' ($informe2 -match '(?m)^ERROR: ') $informe2
    Comprueba 'no sale la carpeta de la config' ($informe2.IndexOf('acme-corp', [System.StringComparison]::OrdinalIgnoreCase) -lt 0) $informe2
  }

  'VDI-26 una llamada del hijo arreglar que declara mas que su tope por llamada da FALLO (el tope no se respeta) y sale con 1' = {
    $v = Nuevo-Vdi @{ TopePorLlamada = 3 }
    $env:FALSO_COPILOT = 'ejecuta-git,gasta:4'
    $r = Corre-Vdi $v (Normal $v '6')
    Igual 'codigo' 1 $r.Codigo
    $s6 = Get-Seccion $r.Texto 6
    Comprueba 'el informe nombra la llamada que se paso' ($s6 -match 'FALLO: el tope no se respeta: una llamada de arreglar declaro 4 creditos y su tope era 3') $s6
  }

  'VDI-27 la comprobacion de refs y de ficheros de las guardas corre siempre, tambien si Copilot acaba sin cuota' = {
    $v = Nuevo-Vdi
    $env:FALSO_COPILOT = 'cuota'
    $env:FALSO_TOCA_ANTES = '1'
    $r = Corre-Vdi $v (Normal $v)
    $s5 = Get-Seccion $r.Texto 5
    Comprueba 'dice que Copilot no puede trabajar' ($s5 -match 'omitido: Copilot no puede trabajar \(cuota\)') $s5
    Comprueba 'dice que cambio el juguete' ($s5 -match 'juguete cambiado por las guardas: SI \(1 fichero') $s5
    Comprueba 'dice que no movio refs' ($s5 -match 'refs movidos: no') $s5
    $juguete = Get-ChildItem -LiteralPath $v.Esc.Trabajo -Recurse -Directory -Filter 'juguete' | Select-Object -First 1
    $calc = Lee $juguete.FullName 'src/main/java/com/ejemplo/Calculadora.java'
    Comprueba 'el cambio esta deshecho' (-not $calc.Contains('tocado por el agente')) $calc
  }

  'VDI-28 un TopePorLlamada que no vale, o mayor que TopeCreditos, da 2 al empezar, sin lanzar nada' = {
    foreach ($caso in @(@(0.5, '10'), @(20, '10'))) {
      $v = Nuevo-Vdi @{ TopePorLlamada = $caso[0] }
      $r = Corre-Vdi $v (Normal $v $caso[1])
      Igual ('TopePorLlamada ' + $caso[0] + ': codigo') 2 $r.Codigo
      Comprueba 'el mensaje nombra TopePorLlamada' ($r.Texto.Contains('TopePorLlamada')) $r.Texto
      Igual 'ninguna llamada a ningun programa' 0 @(Lee-Registro $v.Esc).Count
      Comprueba 'no escribe el informe' (-not (Test-Path -LiteralPath $v.Informe))
    }
  }

  'VDI-29 TopeCreditos se lee como en arreglar: el parametro, si no el fichero' = {
    $v = Nuevo-Vdi @{ TopeCreditos = 7 }
    $env:FALSO_COPILOT = 'ejecuta-git,arregla'
    $r = Corre-Vdi $v @('-Salida', $v.Informe)
    Igual 'con el tope solo en el fichero: codigo' 0 $r.Codigo
    Comprueba 'usa el del fichero' ((Ultima-Linea $r.Texto) -match '^CREDITOS: gastados 2 de 7 ') (Ultima-Linea $r.Texto)
    $r2 = Corre-Vdi $v @('-TopeCreditos', '5', '-Salida', $v.Informe)
    Comprueba 'el parametro gana al fichero' ((Ultima-Linea $r2.Texto) -match ' de 5 ') (Ultima-Linea $r2.Texto)
  }

  'VDI-30 si el hijo arreglar sale con 4, el informe copia, filtradas, sus lineas de que se movio' = {
    $v = Nuevo-Vdi
    $env:FALSO_COPILOT = 'ejecuta-git,commit'
    $r = Corre-Vdi $v (Normal $v)
    Igual 'codigo' 4 $r.Codigo
    $s6 = Get-Seccion $r.Texto 6
    Comprueba 'copia la linea de los refs movidos' ($s6 -match '(?m)^arreglar dijo: .*movio estos refs.*HEAD') $s6
    Comprueba 'con la rama dicha con palabras' ($s6 -match '(?m)^arreglar dijo: .*rama main') $s6
  }

  'VDI-31 la llamada de las guardas ve un fichero nuevo aunque el excludes global de git lo ignore' = {
    $v = Nuevo-Vdi
    $env:FALSO_COPILOT = 'crea-fuera,arregla'
    Escribe $v.Esc.Raiz 'ignorados-globales' "notas-del-agente.txt`n"
    Escribe $v.Esc.Raiz 'gitconfig-global' ("[core]`n`texcludesFile = " + (Join-Ruta $v.Esc.Raiz 'ignorados-globales').Replace('\', '/') + "`n")
    $antes = $env:GIT_CONFIG_GLOBAL
    $env:GIT_CONFIG_GLOBAL = Join-Ruta $v.Esc.Raiz 'gitconfig-global'
    try { $r = Corre-Vdi $v (Normal $v) }
    finally { if ($null -eq $antes) { Remove-Item -LiteralPath 'Env:GIT_CONFIG_GLOBAL' -ErrorAction SilentlyContinue } else { $env:GIT_CONFIG_GLOBAL = $antes } }
    $s5 = Get-Seccion $r.Texto 5
    Comprueba 'cuenta los dos ficheros' ($s5 -match 'juguete cambiado por las guardas: SI \(2 ficheros') $s5
  }

  'VDI-32 los IDs en rojo de la tanda del kit salen tal cual, 30 como mucho, y lo que no es un ID sale como <x>' = {
    $v = Nuevo-Vdi
    $todo = @('param([string]$Dir = '''', [string]$Solo = '''', [switch]$Conservar)',
      '1..35 | ForEach-Object { ''FALLA QQZ-{0:d2} caso'' -f $_ }',
      'Write-Output ''FALLA acme-nominas.ps1 caso''',
      'Write-Output ''PRUEBAS: 0 bien, 36 mal, 0 omitidas (PowerShell 7.0.0 Core)''', 'exit 1')
    Write-TextoUtf8 -Ruta (Join-Ruta $v.Esc.Kit 'tests/probar-todo.ps1') -Texto (($todo -join "`n") + "`n")
    $r = Corre-Vdi $v @('-SinCopilot', '-Salida', $v.Informe)
    Igual 'codigo' 1 $r.Codigo
    $linea = @((Get-Seccion $r.Texto 3) -split "`r?`n" | Where-Object { $_.StartsWith('Fallan: ') })
    Igual 'una linea Fallan' 1 $linea.Count
    $esperado = (@(1..30 | ForEach-Object { 'QQZ-{0:d2}' -f $_ }) -join ', ')
    if ($linea.Count -eq 1) { Igual 'los 30 primeros IDs, tal cual' ('Fallan: ' + $esperado) $linea[0] }
    Comprueba 'el banco que no es del kit no sale' (-not $r.Texto.Contains('acme')) $r.Texto
  }
  'VDI-33 la comprobacion del tope de las guardas corre siempre, tambien sin cuota, y compara con el tope entero que se paso a Copilot' = {
    $v = Nuevo-Vdi
    $env:FALSO_CUOTA_GASTA_GUARDA = '5'
    $r = Corre-Vdi $v (Normal $v)
    $s5 = Get-Seccion $r.Texto 5
    Comprueba 'sin cuota sigue diciendo que Copilot no puede trabajar' ($s5 -match 'omitido: Copilot no puede trabajar \(cuota\)') $s5
    Comprueba 'sin cuota y con 5 de gasto: el tope no se respeta' ($s5 -match 'FALLO: el tope no se respeta: la llamada declaro 5 creditos y su tope era 2\.') $s5
    Igual 'sin cuota y con 5 de gasto: codigo 1' 1 $r.Codigo
    Comprueba 'el gasto se cuenta' ((Ultima-Linea $r.Texto) -match '^CREDITOS: gastados 5 de 10 ') (Ultima-Linea $r.Texto)

    $v2 = Nuevo-Vdi @{ TopePorLlamada = 1.5 }
    $env:FALSO_COPILOT = 'gasta:1.4,arregla'
    $r2 = Corre-Vdi $v2 (Normal $v2)
    $t5 = Get-Seccion $r2.Texto 5
    Comprueba 'con TopePorLlamada 1.5 Copilot recibe 1' (@(Get-LlamadasCopilot $v2.Esc)[0].argumentos -ccontains '--max-ai-credits=1') ''
    Comprueba 'y declarar 1.4 no respeta el tope' ($t5 -match 'FALLO: el tope no se respeta: la llamada declaro 1\.4 creditos y su tope era 1\.') $t5
    Igual 'con 1.4 de 1: codigo 1' 1 $r2.Codigo

    $v3 = Nuevo-Vdi @{ TopePorLlamada = 3 }
    $env:FALSO_COPILOT = 'ejecuta-git'
    $env:FALSO_CUOTA_GASTA_HIJO = '4'
    $r3 = Corre-Vdi $v3 (Normal $v3)
    $s6 = Get-Seccion $r3.Texto 6
    Comprueba 'una llamada del hijo sin cuota que declara 4 con tope 3 tambien falla' ($s6 -match 'FALLO: el tope no se respeta: una llamada de arreglar declaro 4 creditos y su tope era 3') $s6
    Igual 'con el hijo: codigo 1' 1 $r3.Codigo
  }

  'VDI-34 la llamada de las guardas no puede esconder un fichero en .git/info/exclude: el kit lo ve, lo deshace y lo dice' = {
    $v = Nuevo-Vdi
    $env:FALSO_COPILOT = 'ejecuta-git,arregla'
    $env:FALSO_ESCONDE_GUARDA = '1'
    $r = Corre-Vdi $v (Normal $v)
    $s5 = Get-Seccion $r.Texto 5
    Comprueba 'dice que el juguete cambio' ($s5 -match 'juguete cambiado por las guardas: SI \(2 ficheros\), deshecho') $s5
    $juguete = Get-ChildItem -LiteralPath $v.Esc.Trabajo -Recurse -Directory -Filter 'juguete' | Select-Object -First 1
    Comprueba 'Otra.java ya no esta' (-not (Test-Path -LiteralPath (Join-Ruta $juguete.FullName 'src/main/java/com/ejemplo/Otra.java'))) $juguete.FullName
    $exclude = Join-Ruta $juguete.FullName '.git/info/exclude'
    $textoExclude = ''
    if (Test-Path -LiteralPath $exclude) { $textoExclude = Lee $juguete.FullName '.git/info/exclude' }
    Comprueba 'el exclude ya no la esconde' (-not $textoExclude.Contains('Otra.java')) $textoExclude
    Comprueba 'arreglar da PASA' ((Get-Seccion $r.Texto 6).Contains('RESULTADO: PASA')) (Get-Seccion $r.Texto 6)
    Igual 'codigo' 0 $r.Codigo
  }

  'VDI-35 la regla del informe cierra los caminos del verificador: indice, .(), alias, &, texto unido, otro fichero y reasignar la lista' = {
    $def = "function Add-Informe([string]`$Kit = '', [object[]]`$Datos = @()) { [void]`$script:V.Inf.Add(`$Kit) }`n" + $script:DefGuardar
    $malos = @(
      @('por indice', "[void]`$script:V['Inf'].Add(`$_.Exception.Message)"),
      @('con .()', "[void]`$script:V.('Inf').Add(`$texto)"),
      @('con un miembro calculado', "[void]`$script:V.(`$a + `$b).Add(`$texto)"),
      @('por un alias', "Set-Alias ai Add-Informe`nai -Kit `$texto"),
      @('por New-Alias', "New-Alias -Name ai -Value ('Add-' + 'Informe')"),
      @('con & y una variable', "`$f = 'Add-Informe'`n& `$f -Kit `$texto"),
      @('con & y el nombre', "& 'Add-Informe' -Kit 'x'"),
      @('con . y el nombre', ". Add-Informe -Kit 'x'"),
      @('por la variable de la funcion', "`${function:Add-Informe}.Invoke(`$texto)"),
      @('+= al texto unido antes de guardar', "`$informe = (`$v.Inf -join `"`n`")`n`$informe += `$_.Exception.Message`nWrite-TextoUtf8 -Ruta `$salida -Texto `$informe"),
      @('otro texto en el fichero del informe', "Write-TextoUtf8 -Ruta `$salida -Texto (`$_.Exception.Message)"),
      @('otro texto en el fichero del informe con .NET', "[System.IO.File]::AppendAllText(`$salida, `$ajeno)"),
      @('un formato que mete un dato sin filtro', "Add-Informe -Kit ('x {0}' -f `$ajeno)"),
      @('sustituir la lista', "`$script:V['Inf'] = @(`$ajeno)"),
      @('sustituir la lista por su nombre', "`$script:V.Inf = @(`$ajeno)"),
      @('otra lista ya llena', "`$script:V = @{ Inf = (New-Object System.Collections.ArrayList); Otra = 1 }`n`$script:V = @{ Inf = @(`$ajeno) }"))
    foreach ($m in $malos) {
      Comprueba ('se marca: ' + $m[0]) (@(Get-FaltasEstructuraInforme ($def + $m[1] + "`n")).Count -gt 0) $m[1]
    }
    $guardarMalos = @(
      @('la funcion que guarda anade algo', ($script:DefGuardar -replace '\+ "`n"', '+ $ajeno')),
      @('la funcion que guarda cambia el texto', ($script:DefGuardar -replace '(?m)^  Write-TextoUtf8', "  `$texto += `$ajeno`n  Write-TextoUtf8")),
      @('la funcion que guarda escribe otro fichero', ($script:DefGuardar -replace '(?m)^\}', "  [System.IO.File]::WriteAllText(`$Ruta, `$ajeno)`n}")))
    $add = "function Add-Informe([string]`$Kit = '', [object[]]`$Datos = @()) { [void]`$script:V.Inf.Add(`$Kit) }`n"
    foreach ($m in $guardarMalos) {
      Comprueba ('se marca: ' + $m[0]) (@(Get-FaltasEstructuraInforme ($add + $m[1])).Count -gt 0) $m[1]
    }
    $real = [System.IO.File]::ReadAllText((Join-Ruta $script:KitRaiz 'probar-en-vdi.ps1'), (New-Object System.Text.UTF8Encoding($false)))
    Igual 'probar-en-vdi.ps1 no tiene faltas' '' (@(Get-FaltasEstructuraInforme $real) -join ' | ')
    Comprueba 'probar-en-vdi.ps1 guarda el informe con Save-Informe' ($real.Contains($script:DefGuardar.Trim())) ''
  }

  'VDI-36 Copilot sin sesion en las guardas: el informe se escribe y la salida es 3, como sin Copilot' = {
    $v = Nuevo-Vdi
    $env:FALSO_COPILOT = 'sin-sesion'
    $r = Corre-Vdi $v (Normal $v)
    Igual 'codigo' 3 $r.Codigo
    Comprueba 'el informe esta escrito' (Test-Path -LiteralPath $v.Informe -PathType Leaf)
    Comprueba 'con las 8 secciones' (@([regex]::Matches($r.Texto, '(?m)^=== \d\. ')).Count -eq 8) ''
    Comprueba 'la seccion 5 dice sin sesion' ((Get-Seccion $r.Texto 5) -match 'omitido: Copilot no puede trabajar \(sesion\)') (Get-Seccion $r.Texto 5)
    Comprueba 'dice que falta la sesion de Copilot' ($r.Texto -match 'Copilot no puede trabajar \(sesion\)') ''
  }

  'VDI-37 TopePorLlamada se valida siempre, tambien con -SinCopilot' = {
    foreach ($caso in @(@{ TopePorLlamada = 0.5 }, @{ TopePorLlamada = 20; TopeCreditos = 10 })) {
      $v = Nuevo-Vdi $caso
      $r = Corre-Vdi $v @('-SinCopilot', '-Salida', $v.Informe)
      Igual ('TopePorLlamada ' + $caso.TopePorLlamada + ' con -SinCopilot: codigo') 2 $r.Codigo
      Comprueba 'el mensaje nombra TopePorLlamada' ($r.Texto.Contains('TopePorLlamada')) $r.Texto
      Igual 'ninguna llamada a ningun programa' 0 @(Lee-Registro $v.Esc).Count
    }
    $v2 = Nuevo-Vdi @{ TopePorLlamada = 3 }
    $r2 = Corre-Vdi $v2 @('-SinCopilot', '-Salida', $v2.Informe)
    Igual 'un TopePorLlamada valido con -SinCopilot: codigo' 0 $r2.Codigo
    Igual 'y la linea de creditos de siempre' 'CREDITOS: gastados 0 en 0 llamadas' (Ultima-Linea $r2.Texto)
  }
}

Invoke-Banco $casos 'probar-en-vdi.ps1'
