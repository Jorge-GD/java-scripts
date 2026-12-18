# copilot.ps1 - La unica puerta hacia Copilot: monta la llamada con lista blanca, lee el gasto, clasifica los fallos
# y comprueba que el agente no movio ningun ref. Solo ASCII.
# Los creditos se llevan en el libro de lib/creditos.ps1.

# El valor de una propiedad de un objeto leido de JSON, o $null si no la tiene.
function Get-PropiedadJson($Objeto, [string]$Nombre) {
  if ($Objeto -isnot [pscustomobject]) { return $null }
  $p = $Objeto.PSObject.Properties[$Nombre]
  if ($null -eq $p) { return $null }
  return $p.Value
}

# Lee un fichero JSON entero y dice como fue: { Estado; Valor }. Estado es 'falta' (no hay fichero), 'ilegible' (hay fichero pero esta
# vacio, no es JSON o no se puede leer) o 'bien'.
function Read-JsonFicheroConEstado([string]$Fichero) {
  try {
    if (-not (Test-Path -LiteralPath $Fichero -PathType Leaf)) { return [pscustomobject]@{ Estado = 'falta'; Valor = $null } }
    $texto = [System.IO.File]::ReadAllText($Fichero, (New-Object System.Text.UTF8Encoding($false)))
    if ($texto.Trim() -eq '') { return [pscustomobject]@{ Estado = 'ilegible'; Valor = $null } }
    return [pscustomobject]@{ Estado = 'bien'; Valor = ($texto | ConvertFrom-Json) }
  }
  catch { return [pscustomobject]@{ Estado = 'ilegible'; Valor = $null } }
}

# Lee un fichero JSON entero. Un fichero que falta o que no es JSON da $null.
function Read-JsonFichero([string]$Fichero) {
  return (Read-JsonFicheroConEstado $Fichero).Valor
}

# Un gasto en nano-AIU que se puede creer: un numero, no negativo y de menos de 1e15 (un millon de creditos).
# Lo que pasa de ahi es un dato absurdo y cuenta como falta de dato.
function Test-NanoCreible($Valor) {
  return ((Test-Numero $Valor) -and [double]$Valor -ge 0 -and [double]$Valor -le 1e15)
}

# Suma las hojas numericas de un nodo de modelMetrics por categoria (entrada, salida, cache, razonamiento).
function Add-HojasUso($Nodo, [hashtable]$Suma) {
  if ($Nodo -is [pscustomobject]) {
    foreach ($p in $Nodo.PSObject.Properties) {
      if (Test-Numero $p.Value) {
        $clave = $p.Name.ToLowerInvariant().Replace('_', '')
        $destino = ''
        if (@('inputtokens', 'inputtokencount') -contains $clave) { $destino = 'Entrada' }
        elseif (@('outputtokens', 'outputtokencount') -contains $clave) { $destino = 'Salida' }
        elseif (@('cachereadtokens', 'cachedtokens', 'cachereadtokencount') -contains $clave) { $destino = 'Cache' }
        elseif (@('reasoningtokens', 'reasoningtokencount') -contains $clave) { $destino = 'Razonamiento' }
        if ($destino -ne '') {
          if ($null -eq $Suma[$destino]) { $Suma[$destino] = [double]0 }
          $Suma[$destino] += [double]$p.Value
        }
      }
      else { Add-HojasUso -Nodo $p.Value -Suma $Suma }
    }
  }
  elseif ($Nodo -is [array]) {
    foreach ($x in $Nodo) { Add-HojasUso -Nodo $x -Suma $Suma }
  }
}

# El fichero de uso que escribe --usage-output-file: { Creditos; NanoAiu; Premium; MsApi; TokensEntrada; TokensSalida; TokensCache; TokensRazonamiento }.
# Creditos son los nano-AIU entre mil millones. Un dato que falta, o un JSON roto, es $null y nunca 0.
function Read-UsoCopilot([string]$Fichero) {
  $j = Read-JsonFichero -Fichero $Fichero
  $nano = Get-PropiedadJson $j 'totalNanoAiu'
  $premium = Get-PropiedadJson $j 'totalPremiumRequestCost'
  $ms = Get-PropiedadJson $j 'totalApiDurationMs'
  $suma = @{}
  Add-HojasUso -Nodo (Get-PropiedadJson $j 'modelMetrics') -Suma $suma
  $creditos = $null
  if (Test-NanoCreible $nano) { $creditos = [double]$nano / 1e9 } else { $nano = $null }
  if (-not (Test-Numero $premium)) { $premium = $null }
  if (-not (Test-Numero $ms)) { $ms = $null }
  return [pscustomobject]@{
    Creditos = $creditos
    NanoAiu = $nano
    Premium = $premium
    MsApi = $ms
    TokensEntrada = $suma['Entrada']
    TokensSalida = $suma['Salida']
    TokensCache = $suma['Cache']
    TokensRazonamiento = $suma['Razonamiento']
  }
}

# El JSONL de salida de Copilot: { ModeloUsado; NanoAiu; TextoFinal; LineasMalas }.
# Lee assistant.message, model.call_final_result, session.auto_mode_resolved, session.usage_checkpoint y result; gana lo ultimo que se dijo.
# El evento result da el gasto final (usage.totalNanoAiu, data.totalNanoAiu o data.usage.totalNanoAiu), el modelo (data.model) y, si
# aun no hay texto, su campo result. Una linea que no es un objeto JSON (un numero, un texto, true, null, una lista) suma a LineasMalas.
function Read-JsonlCopilot([string]$Fichero) {
  $modelo = $null
  $elegido = $null
  $nano = $null
  $texto = ''
  $malas = 0
  if (Test-Path -LiteralPath $Fichero -PathType Leaf) {
    $lineas = @()
    try { $lineas = @([System.IO.File]::ReadAllLines($Fichero, (New-Object System.Text.UTF8Encoding($false)))) }
    catch { $lineas = @() }
    foreach ($linea in $lineas) {
      if ($linea.Trim() -eq '') { continue }
      $e = $null
      try { $e = $linea | ConvertFrom-Json }
      catch { $e = $null }
      if ($null -eq $e -or $e.GetType().FullName -cne 'System.Management.Automation.PSCustomObject') { $malas++; continue }
      $tipo = Get-PropiedadJson $e 'type'
      $datos = Get-PropiedadJson $e 'data'
      if ($tipo -eq 'assistant.message') {
        $contenido = Get-PropiedadJson $e 'content'
        if ($contenido -isnot [string] -or $contenido -eq '') { $contenido = Get-PropiedadJson $datos 'content' }
        if ($contenido -is [string] -and $contenido -ne '') { $texto = $contenido }
      }
      if ($tipo -eq 'assistant.message' -or $tipo -eq 'model.call_final_result') {
        $m = Get-PropiedadJson $datos 'model'
        if ($m -is [string] -and $m -ne '') { $modelo = $m }
      }
      elseif ($tipo -eq 'session.auto_mode_resolved') {
        $m = Get-PropiedadJson $datos 'chosenModel'
        if ($m -is [string] -and $m -ne '') { $elegido = $m }
      }
      elseif ($tipo -eq 'session.usage_checkpoint') {
        $n = Get-PropiedadJson $datos 'totalNanoAiu'
        if (-not (Test-NanoCreible $n)) { $n = Get-PropiedadJson (Get-PropiedadJson $datos 'accountingSnapshot') 'totalNanoAiu' }
        if (Test-NanoCreible $n) { $nano = $n }
      }
      elseif ($tipo -eq 'result') {
        $n = Get-PropiedadJson (Get-PropiedadJson $e 'usage') 'totalNanoAiu'
        if (-not (Test-NanoCreible $n)) { $n = Get-PropiedadJson $datos 'totalNanoAiu' }
        if (-not (Test-NanoCreible $n)) { $n = Get-PropiedadJson (Get-PropiedadJson $datos 'usage') 'totalNanoAiu' }
        if (Test-NanoCreible $n) { $nano = $n }
        $m = Get-PropiedadJson $datos 'model'
        if ($m -is [string] -and $m -ne '') { $modelo = $m }
        $resultado = Get-PropiedadJson $e 'result'
        if ($texto -eq '' -and $resultado -is [string]) { $texto = $resultado }
      }
    }
  }
  if ($null -eq $modelo) { $modelo = $elegido }
  return [pscustomobject]@{ ModeloUsado = $modelo; NanoAiu = $nano; TextoFinal = $texto; LineasMalas = $malas }
}

# La categoria de un fallo de Copilot por su texto: tope, cuota, sesion, modelo, opcion, red u otro, en ese orden de prioridad.
# Con el codigo 0 no hay fallo: otro. Las regex de partida son las de los falsos y se ajustan en la VDI.
function Get-FalloCopilot([string]$Texto, [int]$Codigo) {
  if ($Codigo -eq 0) { return 'otro' }
  $tabla = @(
    @('tope', '(?i)max(?:imum)?[- ]ai[- ]credits|credits? limit'),
    @('cuota', '(?i)quota|rate[ -]?limit|too many requests|(?<![\w.])429(?![\w.])'),
    @('sesion', '(?i)not logged in|not authenticated|copilot login|authentication (?:required|failed)|please (?:log ?in|sign in)|unauthori[sz]ed|bad credentials|(?<![\w.])401(?![\w.])'),
    @('modelo', '(?i)model[^\r\n]{0,80}(?:not (?:available|found|supported)|unavailable|does not exist|invalid)|(?:invalid|unknown|unsupported|unrecognized) model'),
    @('opcion', '(?i)unknown option|unrecognized option|invalid option|unknown argument|unexpected argument|too many arguments'),
    @('red', '(?i)ENOTFOUND|ECONNREFUSED|ECONNRESET|ETIMEDOUT|EAI_AGAIN|getaddrinfo|network (?:is )?unreachable|connect timed out|fetch failed|socket hang up|unable to verify|self[- ]signed|certificate|\bSSL\b|\bTLS\b|proxy|(?<![\w.])407(?![\w.])'))
  foreach ($fila in $tabla) {
    if ($Texto -match $fila[1]) { return $fila[0] }
  }
  return 'otro'
}

# Comprueba FlagEsfuerzo: solo --letras-y-guiones, y nunca una opcion que ya pone el kit o que las deshace (permisos, modelo, tope,
# fichero de uso, prompt...). Si no vale, el codigo 2. Lo llaman Get-ArgsCopilot y, antes del primer Maven, las ordenes que llaman a Copilot.
function Assert-FlagEsfuerzo([string]$Flag) {
  $delKit = '^--(?:model|max-ai-credits|usage-output-file|output-format|add-dir|prompt|yolo|allow[a-z-]*|deny[a-z-]*|disable[a-z-]*|available[a-z-]*|excluded[a-z-]*|no-[a-z-]+)\z'
  if ($Flag -cnotmatch '^--[a-z][a-z-]*\z' -or $Flag -cmatch $delKit) {
    New-ErrorKit -Codigo 2 -Mensaje ('FlagEsfuerzo no tiene la forma de una opcion de esfuerzo (--nombre) o es una opcion que ya pone el kit: ' + $Flag + '. Corrigela en config.local.psd1.')
  }
}

# Los argumentos de una llamada a Copilot, desde cero y con lista blanca. Cada opcion va en un solo token con =.
# Devuelve { Argumentos; Ignoradas }. De -Extra solo pasan --deny-tool=..., --disable-<nombre> y --no-custom-instructions.
function Get-ArgsCopilot {
  param(
    [Parameter(Mandatory = $true)][ValidateSet('edita', 'lee')][string]$Perfil,
    [string]$Modelo,
    [int]$Cap,
    [string]$FicheroPrompt,
    [string]$FicheroUso,
    [string]$Repo,
    [string]$Esfuerzo = '',
    [switch]$SinInstrucciones,
    [string[]]$Extra = @()
  )
  $cfg = Get-ConfigActiva
  $dirPrompt = [System.IO.Path]::GetDirectoryName((Get-RutaAbsoluta $FicheroPrompt))
  $lista = New-Object System.Collections.ArrayList
  foreach ($a in @(
      '-p',
      ('Lee el fichero ' + $FicheroPrompt + ' y sigue sus instrucciones. No hagas commit, push ni PR.'),
      ('--model=' + $Modelo),
      ('--max-ai-credits=' + [string]$Cap),
      ('--usage-output-file=' + $FicheroUso),
      '--output-format=json',
      '--no-ask-user',
      '--no-auto-update',
      ('--add-dir=' + (Get-RutaAbsoluta $Repo)),
      ('--add-dir=' + $dirPrompt))) { [void]$lista.Add($a) }
  if ($Perfil -eq 'edita') {
    foreach ($a in @('--allow-all-tools', '--deny-tool=shell(git)', '--deny-tool=shell(gh)')) { [void]$lista.Add($a) }
  }
  else {
    foreach ($a in @('--available-tools=view', '--deny-tool=write', '--deny-tool=shell', '--disable-builtin-mcps', '--no-custom-instructions')) { [void]$lista.Add($a) }
  }
  if ($Esfuerzo -ne '') {
    $flag = [string]$cfg.FlagEsfuerzo
    Assert-FlagEsfuerzo $flag
    [void]$lista.Add($flag + '=' + $Esfuerzo)
  }
  if ($SinInstrucciones -and -not $lista.Contains('--no-custom-instructions')) { [void]$lista.Add('--no-custom-instructions') }
  $ignoradas = @()
  foreach ($x in @($Extra)) {
    $e = [string]$x
    $vale = ($e -cmatch '^--deny-tool=[^"%!&|<>^;`$\r\n]+\z') -or ($e -cmatch '^--disable-[a-z][a-z0-9-]{0,40}\z') -or ($e -ceq '--no-custom-instructions')
    if (-not $vale) { $ignoradas += $e; continue }
    if (-not $lista.Contains($e)) { [void]$lista.Add($e) }
  }
  return [pscustomobject]@{ Argumentos = @($lista); Ignoradas = @($ignoradas) }
}

# Un resultado de Invoke-Copilot sin llamada.
function New-ResultadoCopilot([string]$Estado, [string]$Categoria) {
  return [pscustomobject]@{
    Estado = $Estado; Categoria = $Categoria; Creditos = [double]0; SinDato = $false; ModeloUsado = $null; TextoFinal = ''
    Segundos = [double]0; RefsMovidas = @(); IndiceCambiado = $false; Ignoradas = @(); Detalle = ''
  }
}

# Para los procesos que Copilot dejo vivos al acabar, aunque se hayan separado de su padre: llevan en el entorno la marca de esta
# llamada y la heredan todos sus hijos. Solo se sabe en Linux (/proc/<pid>/environ); en Windows no hay forma y no se hace nada.
# Devuelve cuantos paro.
function Stop-ProcesosConMarca([string]$Marca) {
  if ((Test-EsWindows) -or $Marca -eq '') { return 0 }
  $buscada = 'JSKIT_MARCA_COPILOT=' + $Marca
  $parados = 0
  foreach ($carpeta in @([System.IO.Directory]::GetDirectories('/proc'))) {
    $num = [System.IO.Path]::GetFileName($carpeta)
    if ($num -cnotmatch '^[0-9]+$' -or [int]$num -eq $PID) { continue }
    try {
      $entorno = [System.Text.Encoding]::GetEncoding(28591).GetString([System.IO.File]::ReadAllBytes($carpeta + '/environ'))
      if ($entorno.IndexOf($buscada, [System.StringComparison]::Ordinal) -lt 0) { continue }
      Stop-ArbolProceso ([System.Diagnostics.Process]::GetProcessById([int]$num))
      $parados++
    }
    catch { $null = $_ }
  }
  return $parados
}

# Una llamada a Copilot. Devuelve { Estado (OK|FALLO|TIEMPO|TOPE|ENTORNO|VIOLACION); Categoria; Creditos; SinDato; ModeloUsado; TextoFinal;
# Segundos; RefsMovidas; IndiceCambiado; Ignoradas; Detalle }. Detalle es un trozo del error, ya sin secretos.
# El modelo es obligatorio y nunca auto (el codigo 2). Sin creditos para una llamada, TOPE y no lanza nada.
function Invoke-Copilot {
  param(
    [Parameter(Mandatory = $true)][ValidateSet('edita', 'lee')][string]$Perfil,
    [Parameter(Mandatory = $true)][string]$Prompt,
    [Parameter(Mandatory = $true)][string]$Repo,
    [Parameter(Mandatory = $true)]$Libro,
    [Parameter(Mandatory = $true)][string]$DirLlamada,
    [string]$Modelo = '',
    [string]$Esfuerzo = '',
    [switch]$SinInstrucciones,
    [string[]]$Extra = @()
  )
  $cfg = Get-ConfigActiva
  $modeloOk = Resolve-Modelo -Valor $Modelo -Config $null
  $nivel = $Esfuerzo
  if (-not $PSBoundParameters.ContainsKey('Esfuerzo')) { $nivel = [string]$cfg.Esfuerzo }
  if ($nivel -ne '' -and @('low', 'medium', 'high', 'xhigh') -cnotcontains $nivel) {
    New-ErrorKit -Codigo 2 -Mensaje ('El esfuerzo debe ser low, medium, high o xhigh: ' + $nivel)
  }
  $cap = Get-CapLlamada -Libro $Libro
  if ($cap -lt 1) { return (New-ResultadoCopilot -Estado 'TOPE' -Categoria 'tope') }
  $lanzable = Get-Lanzable $cfg.CopilotExe
  if ($lanzable.Ruta -eq '') { New-ErrorKit -Codigo 3 -Mensaje $lanzable.Mensaje }

  $dir = Get-RutaAbsoluta $DirLlamada
  $ficheroPrompt = Join-Ruta $dir 'prompt.md'
  $ficheroUso = Join-Ruta $dir 'uso.json'
  $ficheroSalida = Join-Ruta $dir 'salida.jsonl'
  $ficheroErrores = Join-Ruta $dir 'errores.txt'
  Write-TextoUtf8 -Ruta $ficheroPrompt -Texto $Prompt
  $sinInstrucciones = ($SinInstrucciones.IsPresent -or -not $cfg.InstruccionesRepo)
  $extras = @($cfg.CopilotArgsExtra) + @($Extra)
  $montado = Get-ArgsCopilot -Perfil $Perfil -Modelo $modeloOk -Cap $cap -FicheroPrompt $ficheroPrompt -FicheroUso $ficheroUso -Repo $Repo -Esfuerzo $nivel -SinInstrucciones:$sinInstrucciones -Extra $extras
  $refsAntes = Get-EstadoRefs -Repo $Repo

  $reserva = Add-Reserva -Libro $Libro -Cap $cap
  $lanzado = $false
  $real = $null
  $ejecucion = $null
  $jsonl = $null
  $marca = [guid]::NewGuid().ToString('N')
  $marcaAntes = [System.Environment]::GetEnvironmentVariable('JSKIT_MARCA_COPILOT')
  try {
    [System.Environment]::SetEnvironmentVariable('JSKIT_MARCA_COPILOT', $marca)
    $ejecucion = Invoke-Proceso -Exe $cfg.CopilotExe -Argumentos $montado.Argumentos -Dir $Repo -Segundos ([double]$cfg.MinutosCopilot * 60)
    $lanzado = $true
    Write-TextoUtf8 -Ruta $ficheroSalida -Texto $ejecucion.Salida
    Write-TextoUtf8 -Ruta $ficheroErrores -Texto $ejecucion.Errores
    $uso = Read-UsoCopilot -Fichero $ficheroUso
    $jsonl = Read-JsonlCopilot -Fichero $ficheroSalida
    $real = $uso.Creditos
    if ($null -eq $real -and $null -ne $jsonl.NanoAiu) { $real = [double]$jsonl.NanoAiu / 1e9 }
  }
  finally {
    [System.Environment]::SetEnvironmentVariable('JSKIT_MARCA_COPILOT', $marcaAntes)
    [void](Stop-ProcesosConMarca -Marca $marca)
    if ($lanzado) { Close-Reserva -Libro $Libro -Reserva $reserva -Real $real }
    else { Remove-Reserva -Libro $Libro -Reserva $reserva }
  }

  $cambio = Compare-EstadoRefs $refsAntes (Get-EstadoRefs -Repo $Repo)
  $cola = [string]$ejecucion.Salida
  if ($cola.Length -gt 4000) { $cola = $cola.Substring($cola.Length - 4000) }
  $textoFallo = [string]$ejecucion.Errores + "`n" + $cola
  $estado = 'OK'
  $categoria = ''
  if (@($cambio.RefsMovidas).Count -gt 0) { $estado = 'VIOLACION'; $categoria = 'violacion' }
  elseif ($ejecucion.Agotado) { $estado = 'TIEMPO'; $categoria = 'tiempo' }
  elseif ($ejecucion.Codigo -ne 0) {
    $categoria = Get-FalloCopilot -Texto $textoFallo -Codigo $ejecucion.Codigo
    if (@('cuota', 'sesion', 'modelo', 'opcion', 'red') -contains $categoria) { $estado = 'ENTORNO' } else { $estado = 'FALLO' }
  }
  $detalle = ''
  if ($estado -eq 'ENTORNO' -or $estado -eq 'FALLO') {
    $fuente = ([string]$ejecucion.Errores).Trim()
    if ($fuente -eq '') { $fuente = $cola.Trim() }
    if ($fuente.Length -gt 300) { $fuente = $fuente.Substring(0, 300) }
    $detalle = (Protect-Secretos -Texto $fuente).Texto
  }
  if ($null -ne $real -and $real -gt $cap) {
    Write-Aviso ('Copilot declaro ' + (Format-Num $real) + ' creditos con un tope de ' + (Format-Num $cap))
  }
  if ($null -ne $jsonl.ModeloUsado -and $jsonl.ModeloUsado -ne $modeloOk) {
    Write-Aviso ('Copilot uso otro modelo: pedi ' + $modeloOk + ' y uso ' + $jsonl.ModeloUsado + '.')
  }
  $creditos = $real
  if ($null -eq $creditos) { $creditos = [double]$cap }
  return [pscustomobject]@{
    Estado = $estado; Categoria = $categoria; Creditos = [double]$creditos; SinDato = ($null -eq $real); ModeloUsado = $jsonl.ModeloUsado
    TextoFinal = $jsonl.TextoFinal; Segundos = $ejecucion.Segundos; RefsMovidas = @($cambio.RefsMovidas); IndiceCambiado = $cambio.IndiceCambiado
    Ignoradas = @($montado.Ignoradas); Detalle = $detalle
  }
}
