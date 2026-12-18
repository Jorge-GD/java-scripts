# probar-estatico.ps1 - Revisa el codigo del kit con el parser de PowerShell (6.4) y que sea ASCII (6.5).
# Los *.ps1 de la raiz, de lib/ y de tests/ (menos tests/datos/) se leen sin errores, cumplen la tabla de construcciones
# prohibidas por compatibilidad con 5.1, traen la ayuda completa y son ASCII de 7 bits sin BOM.
# Los tipos del AST se buscan por su nombre en texto, porque en 5.1 algunos no existen. Solo ASCII.
param([string]$Dir = '', [string]$Solo = '', [switch]$Conservar)
. (Join-Path $PSScriptRoot 'comun-pruebas.ps1')

$raiz = $script:KitRaiz
$dirMuestras = Join-Ruta $PSScriptRoot 'datos/estatico'
$esPs7 = ($PSVersionTable.PSVersion.Major -ge 6)

# ============================== EL COMPROBADOR ==============================
# Las reglas 7 a 16: un cmdlet y los parametros que no existen en 5.1.
$reglasParametro = @(
  @{ Regla = 7; Cmd = 'ForEach-Object'; Params = @('Parallel') },
  @{ Regla = 8; Cmd = 'ConvertFrom-Json'; Params = @('AsHashtable', 'Depth', 'NoEnumerate') },
  @{ Regla = 9; Cmd = 'ConvertTo-Json'; Params = @('EnumsAsStrings', 'AsArray') },
  @{ Regla = 10; Cmd = 'Split-Path'; Params = @('LeafBase', 'Extension') },
  @{ Regla = 11; Cmd = 'Join-Path'; Params = @('AdditionalChildPath') },
  @{ Regla = 12; Cmd = 'Get-Content'; Params = @('AsByteStream') },
  @{ Regla = 15; Cmd = 'Get-Date'; Params = @('AsUTC', 'UnixTimeSeconds') },
  @{ Regla = 16; Cmd = 'Measure-Object'; Params = @('StandardDeviation', 'AllStats') },
  @{ Regla = 16; Cmd = 'Sort-Object'; Params = @('Top', 'Bottom', 'Stable') },
  @{ Regla = 16; Cmd = 'Select-String'; Params = @('Raw') },
  @{ Regla = 16; Cmd = 'Out-String'; Params = @('NoNewline') },
  @{ Regla = 16; Cmd = 'Import-PowerShellDataFile'; Params = @('SkipLimitCheck') })
# Cmdlets que no existen en 5.1 (regla 7), de escritura a fichero (13), de red (22) y otros; cada uno con su regla.
$reglasOrden = @{
  'start-threadjob' = 7; 'join-string' = 7; 'get-error' = 7; 'test-json' = 7; 'convertfrom-markdown' = 7
  'set-content' = 13; 'add-content' = 13; 'out-file' = 13
  'invoke-expression' = 21
  'invoke-webrequest' = 22; 'invoke-restmethod' = 22; 'test-connection' = 22
  'new-temporaryfile' = 26
}
# Los alias que importan: el nombre corto pasa a su cmdlet.
$alias = @{
  '%' = 'foreach-object'; 'foreach' = 'foreach-object'; 'sort' = 'sort-object'; 'select' = 'select-object'
  'gc' = 'get-content'; 'cat' = 'get-content'; 'type' = 'get-content'
  'sc' = 'set-content'; 'ac' = 'add-content'; 'iex' = 'invoke-expression'; 'iwr' = 'invoke-webrequest'; 'irm' = 'invoke-restmethod'
  'curl' = 'invoke-webrequest'; 'wget' = 'invoke-webrequest'; 'start' = 'start-process'; 'saps' = 'start-process'
  'measure' = 'measure-object'; 'sls' = 'select-string'
}
$programasDirectos = @('git', 'mvn', 'gh', 'copilot', 'java', 'cmd', 'powershell', 'pwsh', 'taskkill')
$variablesProhibidas = @('IsWindows', 'IsLinux', 'IsMacOS', 'IsCoreCLR', 'PSStyle', 'PSNativeCommandArgumentPassing')
$parametrosComunes = @('Verbose', 'Debug', 'ErrorAction', 'WarningAction', 'InformationAction', 'ErrorVariable', 'WarningVariable', 'InformationVariable', 'OutVariable', 'OutBuffer', 'PipelineVariable', 'WhatIf', 'Confirm', 'ProgressAction')
$script:InfoComandos = @{}

function Get-InfoComando([string]$Nombre) {
  $clave = $Nombre.ToLowerInvariant()
  if ($script:InfoComandos.ContainsKey($clave)) { return $script:InfoComandos[$clave] }
  $info = $null
  try {
    $info = Get-Command -Name $Nombre -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($null -ne $info -and $info.CommandType.ToString() -eq 'Alias') { $info = $info.ResolvedCommand }
    if ($null -ne $info -and $info.CommandType.ToString() -eq 'Application') { $info = $null }
  }
  catch { $info = $null }
  $script:InfoComandos[$clave] = $info
  return $info
}

# Los parametros con nombre de un CommandAst (sin los dos puntos ni el valor).
function Get-NombresParametro($Nodo) {
  $lista = @()
  foreach ($e in $Nodo.CommandElements) {
    if ($e.GetType().Name -eq 'CommandParameterAst') { $lista += $e.ParameterName }
  }
  return $lista
}

# Cuantas partes de ruta lleva un Join-Path: los valores de -Path, -ChildPath y -AdditionalChildPath mas los argumentos sin nombre.
# El valor de otro parametro con valor (-ErrorAction SilentlyContinue, -Credential x...) no es una parte, y un interruptor (-Resolve) no se come el siguiente.
function Get-NumPosicionales($Nodo) {
  $partes = @('Path', 'ChildPath', 'AdditionalChildPath')
  $conValor = $partes + @('Credential', 'ErrorAction', 'WarningAction', 'InformationAction', 'ErrorVariable', 'WarningVariable', 'InformationVariable', 'OutVariable', 'OutBuffer', 'PipelineVariable', 'ProgressAction')
  $cuenta = 0
  $elementos = @($Nodo.CommandElements)
  for ($i = 1; $i -lt $elementos.Count; $i++) {
    $e = $elementos[$i]
    if ($e.GetType().Name -eq 'CommandParameterAst') {
      $esParte = ($partes -contains $e.ParameterName)
      if ($null -ne $e.Argument) { if ($esParte) { $cuenta++ } }
      elseif ($conValor -contains $e.ParameterName) {
        $i++
        if ($esParte) { $cuenta++ }
      }
      continue
    }
    $cuenta++
  }
  return $cuenta
}

# Los tokens de un fichero y los de dentro de sus cadenas con comillas dobles ($(...) lleva codigo de verdad), a todos los niveles.
function Get-TokensPlanos($Tokens) {
  foreach ($t in @($Tokens)) {
    $t
    $anidados = $t.PSObject.Properties['NestedTokens']
    if ($null -ne $anidados -and $null -ne $anidados.Value) { Get-TokensPlanos $anidados.Value }
  }
}

# Lee un fichero y devuelve { Errores; Hallazgos }. Rel es la ruta del fichero dentro del kit (con /): de ella dependen las
# excepciones de las reglas 20 y 23. Cada hallazgo es { Regla; Linea; Detalle }.
function Analiza-Fichero([string]$Ruta, [string]$Rel) {
  $tokens = $null
  $errores = $null
  $ast = [System.Management.Automation.Language.Parser]::ParseFile($Ruta, [ref]$tokens, [ref]$errores)
  $salida = @()
  foreach ($e in @($errores)) { $salida += ('linea ' + $e.Extent.StartLineNumber + ': ' + $e.Message) }
  $h = New-Object System.Collections.ArrayList
  $exento23 = ($Rel -like 'tests/falsos/*' -or $Rel -eq 'tests/comun-pruebas.ps1' -or $Rel -eq 'lib/proceso.ps1')
  $exento20 = ($Rel -eq 'lib/proceso.ps1')

  foreach ($t in @(Get-TokensPlanos $tokens)) {
    $kind = $t.Kind.ToString()
    $regla = 0
    if ($kind -eq 'AndAnd' -or $kind -eq 'OrOr') { $regla = 2 }
    elseif ($kind -eq 'QuestionQuestion' -or $kind -eq 'QuestionQuestionEquals') { $regla = 3 }
    elseif ($kind -eq 'QuestionDot' -or $kind -eq 'QuestionLBracket') { $regla = 4 }
    if ($regla -gt 0) { [void]$h.Add([pscustomobject]@{ Regla = $regla; Linea = $t.Extent.StartLineNumber; Detalle = $kind }) }
  }

  $req = $ast.ScriptRequirements
  if ($null -ne $req) {
    if ($null -ne $req.RequiredPSVersion -and $req.RequiredPSVersion -gt [version]'5.1') { [void]$h.Add([pscustomobject]@{ Regla = 24; Linea = 1; Detalle = 'requires version' }) }
    if (@($req.RequiredPSEditions) -contains 'Core') { [void]$h.Add([pscustomobject]@{ Regla = 24; Linea = 1; Detalle = 'requires edition' }) }
  }

  $nodos = $ast.FindAll({ param($a) $true }, $true)
  foreach ($n in $nodos) {
    $tipo = $n.GetType().Name
    $linea = $n.Extent.StartLineNumber
    switch ($tipo) {
      'TernaryExpressionAst' { [void]$h.Add([pscustomobject]@{ Regla = 1; Linea = $linea; Detalle = 'ternario' }) }
      'PipelineChainAst' { [void]$h.Add([pscustomobject]@{ Regla = 2; Linea = $linea; Detalle = 'cadena de pipeline' }) }
      'NullConditionalMemberExpressionAst' { [void]$h.Add([pscustomobject]@{ Regla = 4; Linea = $linea; Detalle = 'acceso condicional' }) }
      'NullConditionalIndexExpressionAst' { [void]$h.Add([pscustomobject]@{ Regla = 4; Linea = $linea; Detalle = 'indice condicional' }) }
      'TypeDefinitionAst' { [void]$h.Add([pscustomobject]@{ Regla = 6; Linea = $linea; Detalle = 'class o enum' }) }
      'UsingStatementAst' { [void]$h.Add([pscustomobject]@{ Regla = 6; Linea = $linea; Detalle = 'using' }) }
      'ScriptBlockAst' {
        if ($null -ne $n.PSObject.Properties['CleanBlock'] -and $null -ne $n.CleanBlock) {
          [void]$h.Add([pscustomobject]@{ Regla = 5; Linea = $n.CleanBlock.Extent.StartLineNumber; Detalle = 'clean' })
        }
      }
      'VariableExpressionAst' {
        $variable = $n.VariablePath.UserPath
        if ($variablesProhibidas -contains ($variable -replace '^(global|script|local|private|using):', '')) { [void]$h.Add([pscustomobject]@{ Regla = 17; Linea = $linea; Detalle = $variable }) }
        if ($variable -match '^env:(TEMP|TMP|TMPDIR)$') { [void]$h.Add([pscustomobject]@{ Regla = 26; Linea = $linea; Detalle = $variable }) }
      }
      'BinaryExpressionAst' {
        if ($n.Operator.ToString() -match 'replace$') {
          $der = @($n.Right)
          if ($n.Right.GetType().Name -eq 'ArrayLiteralAst') { $der = @($n.Right.Elements) }
          foreach ($d in $der) {
            if ($d.GetType().Name -eq 'ScriptBlockExpressionAst') { [void]$h.Add([pscustomobject]@{ Regla = 18; Linea = $linea; Detalle = 'replace con bloque' }) }
          }
        }
      }
      'FileRedirectionAst' {
        $aNull = ($n.Location.GetType().Name -eq 'VariableExpressionAst' -and $n.Location.VariablePath.UserPath -eq 'null')
        if (-not ($aNull -and $n.FromStream.ToString() -eq 'Error')) { [void]$h.Add([pscustomobject]@{ Regla = 13; Linea = $linea; Detalle = 'redireccion a fichero' }) }
      }
      { $_ -eq 'TypeExpressionAst' -or $_ -eq 'TypeConstraintAst' -or $_ -eq 'ConvertExpressionAst' } {
        # PowerShell completa 'System.' en un tipo corto: [Text.Json.X], [Range] y [Net.Http.X] son los mismos que con 'System.' delante.
        # Un ConvertExpressionAst no lleva el tipo: lo lleva su TypeConstraintAst hijo, que se visita aparte.
        $nombreTipo = ''
        if ($null -ne $n.TypeName) { $nombreTipo = $n.TypeName.FullName }
        $tipoLargo = $nombreTipo
        if ($tipoLargo -ne '' -and -not $tipoLargo.StartsWith('System.', [System.StringComparison]::OrdinalIgnoreCase)) { $tipoLargo = 'System.' + $tipoLargo }
        if ($tipoLargo -match '^System\.Text\.Json' -or $tipoLargo -match '^System\.(Range|Index)$') { [void]$h.Add([pscustomobject]@{ Regla = 19; Linea = $linea; Detalle = $nombreTipo }) }
        if ($tipoLargo -match '^System\.Net\.WebClient$' -or $tipoLargo -match '^System\.Net\.Http') { [void]$h.Add([pscustomobject]@{ Regla = 22; Linea = $linea; Detalle = $nombreTipo }) }
      }
      { $_ -eq 'StringConstantExpressionAst' -or $_ -eq 'ExpandableStringExpressionAst' } {
        $valor = [string]$n.Value
        if ($valor -match '^utf8(No)?BOM$') { [void]$h.Add([pscustomobject]@{ Regla = 14; Linea = $linea; Detalle = 'codificacion nueva' }) }
        if ($valor -match '^(System\.)?Text\.Json') { [void]$h.Add([pscustomobject]@{ Regla = 19; Linea = $linea; Detalle = 'json de .NET' }) }
        if ($valor -match '^(System\.)?Net\.WebClient$' -or $valor -match '^(System\.)?Net\.Http') { [void]$h.Add([pscustomobject]@{ Regla = 22; Linea = $linea; Detalle = 'red' }) }
        $dobles = ($n.StringConstantType.ToString() -like 'DoubleQuoted*' -or $tipo -eq 'ExpandableStringExpressionAst')
        if ($dobles -and $n.Extent.Text.Contains('`u{')) { [void]$h.Add([pscustomobject]@{ Regla = 14; Linea = $linea; Detalle = 'escape u{}' }) }
      }
      'MemberExpressionAst' {
        if ($n.Member.GetType().Name -eq 'StringConstantExpressionAst' -and $n.Member.Value -eq 'ArgumentList') { [void]$h.Add([pscustomobject]@{ Regla = 19; Linea = $linea; Detalle = 'ArgumentList' }) }
      }
      'InvokeMemberExpressionAst' {
        if ($n.Member.GetType().Name -eq 'StringConstantExpressionAst') {
          $m = [string]$n.Member.Value
          if ($m -eq 'Split' -and -not $n.Static) { [void]$h.Add([pscustomobject]@{ Regla = 19; Linea = $linea; Detalle = '.Split(' }) }
          if ($m -eq 'GetRelativePath') { [void]$h.Add([pscustomobject]@{ Regla = 19; Linea = $linea; Detalle = $m }) }
          if ($m -eq 'Join' -and $n.Static -and $n.Expression.GetType().Name -eq 'TypeExpressionAst' -and $n.Expression.TypeName.FullName -match '(^|\.)Path$') { [void]$h.Add([pscustomobject]@{ Regla = 19; Linea = $linea; Detalle = 'Path.Join' }) }
          if ($m -match 'Async$' -and $m -ne 'ReadToEndAsync') { [void]$h.Add([pscustomobject]@{ Regla = 19; Linea = $linea; Detalle = $m }) }
          if ($m -eq 'Kill' -and -not $exento20) { [void]$h.Add([pscustomobject]@{ Regla = 20; Linea = $linea; Detalle = '.Kill(' }) }
          if ($m -eq 'GetTempPath' -or $m -eq 'GetTempFileName') { [void]$h.Add([pscustomobject]@{ Regla = 26; Linea = $linea; Detalle = $m }) }
          if ($m -eq 'Start' -and $n.Static -and -not $exento23 -and $n.Expression.GetType().Name -eq 'TypeExpressionAst' -and $n.Expression.TypeName.FullName -match '^(System\.)?Diagnostics\.Process$') {
            [void]$h.Add([pscustomobject]@{ Regla = 23; Linea = $linea; Detalle = 'Process.Start' })
          }
        }
      }
      'CommandAst' {
        $nombre = $n.GetCommandName()
        $params = @(Get-NombresParametro $n)
        if ($null -ne $nombre) {
          # Un nombre con el modulo delante (Microsoft.PowerShell.Management\Start-Process) es el mismo comando.
          $corto = $nombre -replace '^[A-Za-z][\w.]*\\', ''
          $bajo = $corto.ToLowerInvariant()
          if ($alias.ContainsKey($bajo)) { $bajo = $alias[$bajo] }
          if ($reglasOrden.ContainsKey($bajo)) { [void]$h.Add([pscustomobject]@{ Regla = $reglasOrden[$bajo]; Linea = $linea; Detalle = $nombre }) }
          foreach ($r in $reglasParametro) {
            if ($r.Cmd.ToLowerInvariant() -ne $bajo) { continue }
            foreach ($p in $r.Params) {
              if ($params -contains $p) { [void]$h.Add([pscustomobject]@{ Regla = $r.Regla; Linea = $linea; Detalle = ($nombre + ' -' + $p) }) }
            }
          }
          if ($bajo -eq 'convertto-json' -and $params -notcontains 'Depth') { [void]$h.Add([pscustomobject]@{ Regla = 9; Linea = $linea; Detalle = 'ConvertTo-Json sin -Depth' }) }
          if ($bajo -eq 'get-content' -and $params -notcontains 'Encoding') { [void]$h.Add([pscustomobject]@{ Regla = 12; Linea = $linea; Detalle = 'Get-Content sin -Encoding' }) }
          if ($bajo -eq 'join-path' -and (Get-NumPosicionales $n) -gt 2) { [void]$h.Add([pscustomobject]@{ Regla = 11; Linea = $linea; Detalle = 'Join-Path con mas de 2 partes' }) }
          if ($bajo -eq 'add-type' -and $params -notcontains 'AssemblyName') { [void]$h.Add([pscustomobject]@{ Regla = 21; Linea = $linea; Detalle = 'Add-Type sin -AssemblyName' }) }
          if (-not $exento23) {
            $sinExt = [System.IO.Path]::GetFileNameWithoutExtension($corto).ToLowerInvariant()
            if ($bajo -eq 'start-process' -or $programasDirectos -contains $sinExt) { [void]$h.Add([pscustomobject]@{ Regla = 23; Linea = $linea; Detalle = $nombre }) }
          }
          # Regla 25: un nombre que no es exacto pero abrevia a uno real (o es su alias).
          $info = Get-InfoComando $corto
          if ($null -ne $info -and $null -ne $info.Parameters) {
            $claves = @($info.Parameters.Keys)
            $aliasesParam = @()
            foreach ($v in $info.Parameters.Values) { $aliasesParam += @($v.Aliases) }
            foreach ($p in $params) {
              if ($claves -contains $p) { continue }
              $prefijo = (@($claves | Where-Object { $_.StartsWith($p, [System.StringComparison]::OrdinalIgnoreCase) }).Count -gt 0)
              $esAlias = ($aliasesParam -contains $p)
              if ($prefijo -or $esAlias) { [void]$h.Add([pscustomobject]@{ Regla = 25; Linea = $linea; Detalle = ($nombre + ' -' + $p) }) }
            }
          }
        }
        elseif (-not $exento23 -and $n.InvocationOperator.ToString() -eq 'Ampersand') {
          $primero = $n.CommandElements[0].GetType().Name
          if (@('VariableExpressionAst', 'IndexExpressionAst', 'MemberExpressionAst', 'ParenExpressionAst', 'ExpandableStringExpressionAst', 'SubExpressionAst') -contains $primero) {
            [void]$h.Add([pscustomobject]@{ Regla = 23; Linea = $linea; Detalle = '& con variable' })
          }
        }
      }
    }
  }
  return [pscustomobject]@{ Errores = $salida; Hallazgos = @($h.ToArray()) }
}

# Las reglas de cadenas (EST-05) para un fichero de la raiz o de lib/. Rel dice como se trata: lib/juguete.ps1 y lib/git.ps1 tienen permisos.
function Get-CadenasProhibidas([string]$Ruta, [string]$Rel) {
  $tokens = $null
  $errores = $null
  $ast = [System.Management.Automation.Language.Parser]::ParseFile($Ruta, [ref]$tokens, [ref]$errores)
  $hallazgos = @()
  $nodos = $ast.FindAll({ param($a) $a.GetType().Name -eq 'StringConstantExpressionAst' -or $a.GetType().Name -eq 'ExpandableStringExpressionAst' }, $true)
  foreach ($n in $nodos) {
    $valor = [string]$n.Value
    if ($n.GetType().Name -eq 'StringConstantExpressionAst') {
      $ordenes = @('commit', 'push', 'add')
      if ($Rel -eq 'lib/juguete.ps1') { $ordenes = @() }
      elseif ($Rel -eq 'lib/git.ps1') { $ordenes = @('commit', 'push') }
      if ($ordenes -ccontains $valor) { $hallazgos += [pscustomobject]@{ Linea = $n.Extent.StartLineNumber; Detalle = $valor } }
    }
    if ($valor.Contains('--force') -and $Rel -ne 'lib/git.ps1') { $hallazgos += [pscustomobject]@{ Linea = $n.Extent.StartLineNumber; Detalle = '--force' } }
  }
  return $hallazgos
}

# La ayuda completa de 5.0, con Get-Help. Devuelve la lista de lo que falta.
function Get-FaltasAyuda([string]$Ruta) {
  $faltas = @()
  $h = Get-Help -Name $Ruta -Full
  $cmd = Get-Command -Name $Ruta
  if ([string]::IsNullOrWhiteSpace([string]$h.Synopsis) -or ([string]$h.Synopsis) -match '\[-') { $faltas += 'falta .SYNOPSIS' }
  if ($null -eq $h.description) { $faltas += 'falta .DESCRIPTION' }
  if ($null -eq $h.examples) { $faltas += 'falta .EXAMPLE' }
  $notas = ''
  if ($null -ne $h.alertSet) { $notas = (@($h.alertSet.alert | ForEach-Object { $_.Text }) -join ' ') }
  if ($notas -notmatch 'Codigos de salida') { $faltas += 'falta Codigos de salida en .NOTES' }
  foreach ($nombre in @($cmd.Parameters.Keys)) {
    if ($parametrosComunes -contains $nombre) { continue }
    $doc = $null
    if ($null -ne $h.parameters) { $doc = @($h.parameters.parameter | Where-Object { $_.name -eq $nombre })[0] }
    $texto = ''
    if ($null -ne $doc -and $null -ne $doc.description) { $texto = (@($doc.description | ForEach-Object { $_.Text }) -join ' ').Trim() }
    if ($texto -eq '') { $faltas += ('falta .PARAMETER ' + $nombre) }
  }
  return $faltas
}

# Los nombres de los casos de un banco, leidos del AST: las claves de la hashtable asignada a $casos.
function Get-NombresCasos([string]$Ruta) {
  $tokens = $null
  $errores = $null
  $ast = [System.Management.Automation.Language.Parser]::ParseFile($Ruta, [ref]$tokens, [ref]$errores)
  $nombres = @()
  $asignaciones = $ast.FindAll({ param($a) $a.GetType().Name -eq 'AssignmentStatementAst' -and $a.Left.GetType().Name -eq 'VariableExpressionAst' -and $a.Left.VariablePath.UserPath -eq 'casos' }, $true)
  foreach ($asig in $asignaciones) {
    $tabla = $asig.Right.Expression
    if ($null -ne $tabla -and $tabla.GetType().Name -eq 'ConvertExpressionAst') { $tabla = $tabla.Child }
    if ($null -eq $tabla -or $tabla.GetType().Name -ne 'HashtableAst') { continue }
    foreach ($par in $tabla.KeyValuePairs) {
      if ($par.Item1.GetType().Name -eq 'StringConstantExpressionAst') { $nombres += [string]$par.Item1.Value }
    }
  }
  return $nombres
}

# Cobertura del contrato (EST-07): los IDs de cada seccion cuyos ficheros existen y que no salen en ningun caso.
function Get-IdsSinCaso([string]$TextoContrato, [string[]]$NombresCasos, [string]$RaizKit) {
  $faltan = @()
  foreach ($seccion in @($TextoContrato -split '(?m)^(?=### )')) {
    if (-not $seccion.StartsWith('### ')) { continue }
    $lineas = @($seccion -split "`r?`n")
    $ficheros = @([regex]::Matches($lineas[0], '[A-Za-z0-9_./-]+\.(?:ps1|md|json|psd1|tsv)') | ForEach-Object { $_.Value })
    if ($ficheros.Count -eq 0) { continue }
    $todos = $true
    foreach ($f in $ficheros) { if (-not (Test-Path -LiteralPath (Join-Ruta $RaizKit $f))) { $todos = $false } }
    if (-not $todos) { continue }
    foreach ($l in $lineas) {
      $m = [regex]::Match($l, '^\|\s*([A-Z]{3}-\d{2})\s*\|[^|]*\|\s*(.*?)\s*\|\s*$')
      if (-not $m.Success) { continue }
      if ($m.Groups[2].Value.StartsWith('Manual:')) { continue }
      $id = $m.Groups[1].Value
      $hay = @($NombresCasos | Where-Object { $_.Contains($id) }).Count -gt 0
      if (-not $hay) { $faltan += $id }
    }
  }
  return $faltan
}

function Get-RutaRel([string]$Ruta) {
  return $Ruta.Substring($raiz.Length).TrimStart('/', '\').Replace('\', '/')
}

# Los .ps1 del kit: la raiz, lib/ y tests/, menos tests/datos/.
function Get-ArchivosKit {
  $lista = @()
  $lista += @(Get-ChildItem -LiteralPath $raiz -Filter '*.ps1' -File | Where-Object { $_.Extension -ceq '.ps1' })
  foreach ($sub in @('lib', 'tests')) {
    $d = Join-Path $raiz $sub
    if (Test-Path -LiteralPath $d) { $lista += @(Get-ChildItem -LiteralPath $d -Filter '*.ps1' -File -Recurse | Where-Object { $_.Extension -ceq '.ps1' }) }
  }
  return @($lista | Where-Object { (Get-RutaRel $_.FullName) -notlike 'tests/datos/*' } | Sort-Object FullName)
}

# El analisis de cada fichero del kit, una sola vez por corrida.
$script:AnalisisKit = $null
function Get-AnalisisKit {
  if ($null -eq $script:AnalisisKit) {
    $todo = @()
    foreach ($f in (Get-ArchivosKit)) {
      $rel = Get-RutaRel $f.FullName
      $a = Analiza-Fichero -Ruta $f.FullName -Rel $rel
      $todo += [pscustomobject]@{ Ruta = $f.FullName; Rel = $rel; Errores = $a.Errores; Hallazgos = $a.Hallazgos }
    }
    $script:AnalisisKit = $todo
  }
  return $script:AnalisisKit
}

function Get-LineasMarcadas([string]$Ruta) {
  $marcadas = @()
  $lineas = [System.IO.File]::ReadAllLines($Ruta)
  for ($i = 0; $i -lt $lineas.Count; $i++) { if ($lineas[$i] -match '# MALO$') { $marcadas += ($i + 1) } }
  return $marcadas
}

# ============================== LOS CASOS ==============================
$casos = [ordered]@{
  'EST-01 todos los .ps1 del kit se leen sin errores de sintaxis' = {
    $archivos = @(Get-AnalisisKit)
    Comprueba 'hay ficheros que revisar' ($archivos.Count -gt 10) "$($archivos.Count)"
    foreach ($a in $archivos) {
      Comprueba ($a.Rel + ' se lee sin errores') (@($a.Errores).Count -eq 0) (@($a.Errores) -join ' | ')
    }
  }

  'EST-02 cada construccion prohibida tiene su malo-<n>.ps1 y se marca; bueno.ps1 pasa limpio' = {
    foreach ($n in 1..26) {
      $f = Join-Path $dirMuestras ('malo-' + $n + '.ps1')
      if (-not (Test-Path -LiteralPath $f)) { Comprueba ("existe malo-$n.ps1") $false; continue }
      $a = Analiza-Fichero -Ruta $f -Rel 'lib/muestra.ps1'
      if (-not $esPs7 -and @($a.Errores).Count -gt 0) { continue }
      if ($esPs7) { Comprueba ("malo-$n se lee sin errores de sintaxis") (@($a.Errores).Count -eq 0) (@($a.Errores) -join ' | ') }
      $deLaRegla = @($a.Hallazgos | Where-Object { $_.Regla -eq $n })
      Comprueba ("malo-$n se marca con la regla $n") ($deLaRegla.Count -gt 0) ('hallazgos: ' + (@($a.Hallazgos | ForEach-Object { $_.Regla }) -join ','))
      foreach ($l in @(Get-LineasMarcadas $f)) {
        Comprueba ("malo-$n linea $l marcada") (@($deLaRegla | Where-Object { $_.Linea -eq $l }).Count -gt 0) ('marcadas: ' + (@($deLaRegla | ForEach-Object { $_.Linea }) -join ','))
      }
    }
    $b = Analiza-Fichero -Ruta (Join-Path $dirMuestras 'bueno.ps1') -Rel 'lib/muestra.ps1'
    Igual 'bueno.ps1 sin errores de sintaxis' 0 @($b.Errores).Count
    Comprueba 'bueno.ps1 pasa limpio' (@($b.Hallazgos).Count -eq 0) (@($b.Hallazgos | ForEach-Object { 'regla ' + $_.Regla + ' linea ' + $_.Linea }) -join ', ')
    # Las excepciones: un falso puede llamar a git; un fichero que no sea lib/proceso.ps1 no puede matar procesos.
    $r23 = Analiza-Fichero -Ruta (Join-Path $dirMuestras 'malo-23.ps1') -Rel 'tests/falsos/x.ps1'
    Comprueba 'un falso queda fuera de la regla 23' (@($r23.Hallazgos | Where-Object { $_.Regla -eq 23 }).Count -eq 0)
    $r20 = Analiza-Fichero -Ruta (Join-Path $dirMuestras 'malo-20.ps1') -Rel 'lib/proceso.ps1'
    Comprueba 'lib/proceso.ps1 queda fuera de la regla 20' (@($r20.Hallazgos | Where-Object { $_.Regla -eq 20 }).Count -eq 0)
  }

  'EST-09 las variantes de lo prohibido (cadenas con $(), alias, modulo delante, tipos cortos, ambitos, Join-Path) se marcan y las buenas pasan' = {
    $malas = Join-Path $dirMuestras 'variantes-malas.ps1'
    $a = Analiza-Fichero -Ruta $malas -Rel 'lib/muestra.ps1'
    if (-not $esPs7 -and @($a.Errores).Count -gt 0) { return }
    Igual 'variantes-malas.ps1 se lee sin errores de sintaxis' 0 @($a.Errores).Count
    $lineas = [System.IO.File]::ReadAllLines($malas)
    $marcadas = 0
    for ($i = 0; $i -lt $lineas.Count; $i++) {
      $m = [regex]::Match($lineas[$i], '# MALO (\d+)$')
      if (-not $m.Success) { continue }
      $marcadas++
      $regla = [int]$m.Groups[1].Value
      $hay = (@($a.Hallazgos | Where-Object { $_.Regla -eq $regla -and $_.Linea -eq ($i + 1) }).Count -gt 0)
      Comprueba ('variantes-malas.ps1 linea ' + ($i + 1) + ' se marca con la regla ' + $regla) $hay ($lineas[$i] + ' :: reglas de esa linea: ' + (@($a.Hallazgos | Where-Object { $_.Linea -eq ($i + 1) } | ForEach-Object { $_.Regla }) -join ','))
    }
    Comprueba 'hay variantes marcadas' ($marcadas -ge 30) "$marcadas"
    $b = Analiza-Fichero -Ruta (Join-Path $dirMuestras 'variantes-buenas.ps1') -Rel 'lib/muestra.ps1'
    Igual 'variantes-buenas.ps1 se lee sin errores de sintaxis' 0 @($b.Errores).Count
    Comprueba 'variantes-buenas.ps1 pasa limpio' (@($b.Hallazgos).Count -eq 0) (@($b.Hallazgos | ForEach-Object { 'regla ' + $_.Regla + ' linea ' + $_.Linea }) -join ', ')
  }

  'EST-03 ningun .ps1 del kit incumple la tabla' = {
    foreach ($a in @(Get-AnalisisKit)) {
      foreach ($x in @($a.Hallazgos)) {
        Comprueba ($a.Rel + ':' + $x.Linea + ' regla ' + $x.Regla) $false $x.Detalle
      }
    }
  }

  'EST-04 cada script de cara al usuario tiene la ayuda completa' = {
    $buena = @(Get-FaltasAyuda (Join-Path $dirMuestras 'ayuda-buena.ps1'))
    Comprueba 'ayuda-buena.ps1 esta completa' ($buena.Count -eq 0) ($buena -join ', ')
    $mala = @(Get-FaltasAyuda (Join-Path $dirMuestras 'ayuda-mala.ps1'))
    Comprueba 'ayuda-mala.ps1 se marca' ($mala.Count -gt 0)
    Comprueba 'ayuda-mala.ps1: falta el parametro Dos' ($mala -contains 'falta .PARAMETER Dos') ($mala -join ', ')
    Comprueba 'ayuda-mala.ps1: faltan los codigos de salida' ($mala -contains 'falta Codigos de salida en .NOTES') ($mala -join ', ')
    $deCara = @('arreglar', 'antes-del-push', 'probar-en-vdi', 'medir', 'revisar', 'sonar', 'checks-pr', 'bucle', 'doctor')
    foreach ($nombre in $deCara) {
      $f = Join-Path $raiz ($nombre + '.ps1')
      if (-not (Test-Path -LiteralPath $f)) { continue }
      $faltas = @(Get-FaltasAyuda $f)
      Comprueba ($nombre + '.ps1 tiene la ayuda completa') ($faltas.Count -eq 0) ($faltas -join ', ')
    }
  }

  'EST-05 solo juguete.ps1 escribe commit, push y add; solo git.ps1 escribe --force' = {
    $malo = Join-Path $dirMuestras 'malo-cadenas.ps1'
    $comoLib = @(Get-CadenasProhibidas $malo 'lib/otro.ps1' | ForEach-Object { $_.Detalle })
    foreach ($esperada in @('push', 'commit', 'add', '--force')) { Comprueba ("un fichero de lib marca '$esperada'") ($comoLib -contains $esperada) ($comoLib -join ',') }
    $comoGit = @(Get-CadenasProhibidas $malo 'lib/git.ps1' | ForEach-Object { $_.Detalle })
    Comprueba 'lib/git.ps1 puede escribir add y --force' ($comoGit -notcontains 'add' -and $comoGit -notcontains '--force') ($comoGit -join ',')
    Comprueba 'lib/git.ps1 no puede escribir push ni commit' ($comoGit -contains 'push' -and $comoGit -contains 'commit') ($comoGit -join ',')
    $comoJuguete = @(Get-CadenasProhibidas $malo 'lib/juguete.ps1' | ForEach-Object { $_.Detalle })
    Comprueba 'lib/juguete.ps1 puede escribir commit, push y add' ($comoJuguete -notcontains 'push' -and $comoJuguete -notcontains 'commit' -and $comoJuguete -notcontains 'add') ($comoJuguete -join ',')
    Comprueba 'lib/juguete.ps1 no puede escribir --force' ($comoJuguete -contains '--force') ($comoJuguete -join ',')
    Igual 'bueno.ps1 no tiene ninguna' 0 @(Get-CadenasProhibidas (Join-Path $dirMuestras 'bueno.ps1') 'lib/otro.ps1').Count
    foreach ($a in @(Get-AnalisisKit)) {
      if ($a.Rel -like 'tests/*') { continue }
      foreach ($x in @(Get-CadenasProhibidas $a.Ruta $a.Rel)) { Comprueba ($a.Rel + ':' + $x.Linea + ' cadena prohibida') $false $x.Detalle }
    }
  }

  'EST-06 cada caso de los bancos empieza por un ID y los IDs no se repiten' = {
    $vistos = @{}
    $hayBancos = 0
    foreach ($f in @(Get-ChildItem -LiteralPath $PSScriptRoot -Filter 'probar-*.ps1' -File | Where-Object { $_.Extension -ceq '.ps1' } | Sort-Object Name)) {
      $nombres = @(Get-NombresCasos $f.FullName)
      if ($nombres.Count -gt 0) { $hayBancos++ }
      foreach ($nombre in $nombres) {
        $m = [regex]::Match($nombre, '^([A-Z]{3}-\d{2}) ')
        if (-not $m.Success) { Comprueba ($f.Name + ': el caso empieza por un ID') $false $nombre; continue }
        $id = $m.Groups[1].Value
        if ($vistos.ContainsKey($id)) { Comprueba ('ID repetido ' + $id) $false ($vistos[$id] + ' y ' + $f.Name) }
        else { $vistos[$id] = $f.Name }
      }
    }
    Comprueba 'hay bancos con casos' ($hayBancos -ge 3) "$hayBancos"
  }

  'EST-07 cada ID del contrato, de las secciones ya hechas, sale en algun caso' = {
    $nombres = @()
    foreach ($f in @(Get-ChildItem -LiteralPath $PSScriptRoot -Filter 'probar-*.ps1' -File | Where-Object { $_.Extension -ceq '.ps1' })) { $nombres += @(Get-NombresCasos $f.FullName) }
    $contrato = Join-Path $raiz 'docs/contrato.md'
    Comprueba 'existe docs/contrato.md' (Test-Path -LiteralPath $contrato)
    $texto = [System.IO.File]::ReadAllText($contrato, (New-Object System.Text.UTF8Encoding($false)))
    $faltan = @(Get-IdsSinCaso $texto $nombres $raiz)
    Comprueba 'ningun ID del contrato queda sin caso' ($faltan.Count -eq 0) ($faltan -join ', ')
    # El comprobador no es vacuo: con un contrato inventado marca el ID que falta y deja pasar lo manual y lo que aun no existe.
    $nl = "`n"
    $falso = '### 9.1 lib/comun.ps1' + $nl + '| ABC-01 | P | algo |' + $nl + '| ABC-02 | P | Manual: otra cosa |' + $nl + '### 9.2 lib/no-existe.ps1' + $nl + '| XYZ-01 | P | algo |' + $nl
    Igual 'sin casos solo falta ABC-01' 'ABC-01' (@(Get-IdsSinCaso $falso @() $raiz) -join ',')
    Igual 'con el caso no falta nada' '' (@(Get-IdsSinCaso $falso @('ABC-01 hecho') $raiz) -join ',')
  }

  'EST-08 .gitignore y .gitattributes llevan sus lineas' = {
    $ign = @([System.IO.File]::ReadAllLines((Join-Path $raiz '.gitignore')) | ForEach-Object { $_.Trim() })
    Comprueba '.gitignore lleva config.local.psd1' ($ign -contains 'config.local.psd1')
    Comprueba '.gitignore lleva .trabajo/' ($ign -contains '.trabajo/')
    $att = @([System.IO.File]::ReadAllLines((Join-Path $raiz '.gitattributes')) | ForEach-Object { $_.Trim() })
    Comprueba '.gitattributes lleva * text=auto eol=lf' ($att -contains '* text=auto eol=lf')
    Comprueba '.gitattributes lleva *.xlsx binary' ($att -contains '*.xlsx binary')
  }

  'ASC-01 ningun .ps1 del kit tiene un byte mayor de 0x7F ni BOM' = {
    foreach ($f in @(Get-ArchivosKit)) {
      $bytes = [System.IO.File]::ReadAllBytes($f.FullName)
      $rel = Get-RutaRel $f.FullName
      $alto = -1
      for ($i = 0; $i -lt $bytes.Length; $i++) { if ($bytes[$i] -gt 127) { $alto = $i; break } }
      Comprueba ($rel + ' es ASCII de 7 bits') ($alto -lt 0) ('primer byte alto en la posicion ' + $alto)
      $bom = ($bytes.Length -ge 3 -and $bytes[0] -eq 239 -and $bytes[1] -eq 187 -and $bytes[2] -eq 191)
      Comprueba ($rel + ' no lleva BOM') (-not $bom)
    }
  }

  'ASC-02 tilde.ps1 y bom.ps1 se marcan' = {
    $bytesTilde = [System.IO.File]::ReadAllBytes((Join-Path $dirMuestras 'tilde.ps1'))
    $alto = @($bytesTilde | Where-Object { $_ -gt 127 }).Count
    Comprueba 'tilde.ps1 tiene un byte mayor de 0x7F' ($alto -gt 0)
    $bytesBom = [System.IO.File]::ReadAllBytes((Join-Path $dirMuestras 'bom.ps1'))
    Comprueba 'bom.ps1 empieza por el BOM' ($bytesBom.Length -ge 3 -and $bytesBom[0] -eq 239 -and $bytesBom[1] -eq 187 -and $bytesBom[2] -eq 191)
  }
}

Invoke-Banco $casos
