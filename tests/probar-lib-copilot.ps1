# probar-lib-copilot.ps1 - Pruebas de lib/copilot.ps1 y lib/creditos.ps1 (contrato 5.2), con el Copilot de mentira. Solo ASCII.
param([string]$Dir = '', [string]$Solo = '', [switch]$Conservar)
. (Join-Path $PSScriptRoot 'comun-pruebas.ps1')

function Captura([scriptblock]$Bloque) {
  try { [void](Invoke-Command -ScriptBlock $Bloque); return $null }
  catch { return $_ }
}

function Codigo-De([scriptblock]$Bloque) {
  $e = Captura $Bloque
  if ($null -eq $e) { return 'sin-error' }
  return (Get-CodigoKit $e)
}

# Una llamada a Invoke-Copilot con el falso. Devuelve { R (el resultado); Libro; DirLlamada }.
function Llama($Esc, [string]$Repo, $Libro, [string]$Perfil = 'edita', [string]$Prompt = 'Arregla el test.', [string]$Modelo = 'modelo-prueba', [int]$N = 1, [string[]]$Extra = $null) {
  $d = Join-Ruta $Esc.Raiz ('llamada-' + $N)
  if ($null -eq $Extra) { $r = Invoke-Copilot -Perfil $Perfil -Prompt $Prompt -Repo $Repo -Libro $Libro -DirLlamada $d -Modelo $Modelo }
  else { $r = Invoke-Copilot -Perfil $Perfil -Prompt $Prompt -Repo $Repo -Libro $Libro -DirLlamada $d -Modelo $Modelo -Extra $Extra }
  return [pscustomobject]@{ R = $r; Libro = $Libro; DirLlamada = $d }
}

$textosFallo = [ordered]@{
  tope = 'Error: reached the maximum AI credits limit set by --max-ai-credits (2).'
  cuota = 'Error: You have exceeded your monthly quota of premium requests (429).'
  sesion = "Error: Not logged in. Run 'copilot login' to authenticate."
  modelo = "Error: Model 'modelo-prueba' is not available for your account."
  opcion = "error: unknown option '--reasoning-effort'"
  red = 'Error: getaddrinfo ENOTFOUND api.example.invalid'
  otro = 'Error: something unexpected happened'
}

$casos = [ordered]@{
  'COP-01 el falso registra exactamente los argumentos del perfil edita, en orden' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-Juguete $esc
    $env:FALSO_COPILOT = 'nada'
    $libro = New-LibroCreditos -Tope 10 -TopePorLlamada 0
    $x = Llama $esc $repo $libro
    Igual 'el estado' 'OK' $x.R.Estado
    $reg = @(Lee-Registro $esc 'copilot')
    Igual 'una llamada registrada' 1 $reg.Count
    $d = $x.DirLlamada
    $texto = 'Lee el fichero ' + (Join-Ruta $d 'prompt.md') + ' y sigue sus instrucciones. No hagas commit, push ni PR.'
    $esperados = @('-p', $texto, '--model=modelo-prueba', '--max-ai-credits=10', ('--usage-output-file=' + (Join-Ruta $d 'uso.json')), '--output-format=json', '--no-ask-user', '--no-auto-update', ('--add-dir=' + (Get-RutaAbsoluta $repo)), ('--add-dir=' + $d), '--allow-all-tools', '--deny-tool=shell(git)', '--deny-tool=shell(gh)')
    Igual 'los argumentos, en orden' ($esperados -join "`n") (@($reg[0].argumentos) -join "`n")
    Igual 'la llamada corre en la carpeta del repo' (Get-RutaAbsoluta $repo) $reg[0].dir
    # Con esfuerzo y sin instrucciones del repo, por la funcion pura.
    Actualiza-Config $esc @{ FlagEsfuerzo = '--esfuerzo-prueba' }
    $a = Get-ArgsCopilot -Perfil edita -Modelo 'modelo-prueba' -Cap 3 -FicheroPrompt (Join-Ruta $d 'prompt.md') -FicheroUso (Join-Ruta $d 'uso.json') -Repo $repo -Esfuerzo 'high' -SinInstrucciones
    Comprueba 'lleva el esfuerzo con el nombre del ajuste' (@($a.Argumentos) -contains '--esfuerzo-prueba=high') (@($a.Argumentos) -join ' ')
    Comprueba 'lleva --no-custom-instructions' (@($a.Argumentos) -contains '--no-custom-instructions')
    Comprueba 'lleva --max-ai-credits=3' (@($a.Argumentos) -contains '--max-ai-credits=3')
    $sin = Get-ArgsCopilot -Perfil edita -Modelo 'modelo-prueba' -Cap 3 -FicheroPrompt (Join-Ruta $d 'prompt.md') -FicheroUso (Join-Ruta $d 'uso.json') -Repo $repo
    Comprueba 'sin esfuerzo no lo lleva' (@($sin.Argumentos | Where-Object { $_ -like '--esfuerzo-prueba*' }).Count -eq 0)
    Comprueba 'sin la opcion no lleva --no-custom-instructions' (@($sin.Argumentos) -notcontains '--no-custom-instructions')
    Comprueba 'ninguna opcion lleva espacio en su nombre: va con =' (@($sin.Argumentos | Where-Object { $_ -match '^--[a-z-]+$' -and $_ -match 'model|credits|add-dir|usage' }).Count -eq 0)
  }

  'COP-02 auto, un modelo vacio o con espacios: cero llamadas' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-Juguete $esc
    $libro = New-LibroCreditos -Tope 10 -TopePorLlamada 0
    $n = 0
    foreach ($m in @('auto', 'AUTO ', '', 'modelo con espacios', '  ')) {
      $n++
      $cod = Codigo-De { [void](Llama $esc $repo $libro 'edita' 'x' $m $n) }
      Igual ("el modelo '" + $m + "' da 2") 2 $cod
    }
    Igual 'el falso no registro ninguna llamada' 0 @(Lee-Registro $esc 'copilot').Count
    Igual 'el libro sigue en cero' 0 $libro.Llamadas
    Igual 'sin gastar' 0 $libro.Gastado
  }

  'COP-03 con menos de 1 credito: TOPE y cero llamadas; el tope de cada llamada nunca pasa de lo que queda' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-Juguete $esc
    $pocos = New-LibroCreditos -Tope 0.5 -TopePorLlamada 0
    $x = Llama $esc $repo $pocos
    Igual 'con 0.5 de tope: TOPE' 'TOPE' $x.R.Estado
    Igual 'sin llamadas registradas' 0 @(Lee-Registro $esc 'copilot').Count
    Igual 'Get-CapLlamada con 0.5 da 0' 0 (Get-CapLlamada -Libro $pocos)
    # Tope 4, como mucho 3 por llamada, y cada llamada gasta 1.5: los topes son 3, 2 y 1; la cuarta no se lanza.
    $env:FALSO_COPILOT = 'gasta:1.5'
    $libro = New-LibroCreditos -Tope 4 -TopePorLlamada 3
    $estados = @()
    foreach ($n in 1..4) { $estados += (Llama $esc $repo $libro 'edita' 'x' 'modelo-prueba' $n).R.Estado }
    Igual 'los estados de las 4 llamadas' 'OK,OK,OK,TOPE' ($estados -join ',')
    $reg = @(Lee-Registro $esc 'copilot')
    Igual 'se lanzaron 3' 3 $reg.Count
    $topes = @($reg | ForEach-Object { @($_.argumentos | Where-Object { $_ -like '--max-ai-credits=*' })[0] })
    Igual 'los topes de cada llamada' '--max-ai-credits=3,--max-ai-credits=2,--max-ai-credits=1' ($topes -join ',')
    Igual 'gastado' 4.5 $libro.Gastado
  }

  'COP-04 -Extra: solo pasan deny-tool, disable-<x> y no-custom-instructions' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-Juguete $esc
    $extra = @('--allow-all-paths', '--model=x', '--max-ai-credits=99', '--yolo', '--deny-tool=shell(rm)', '--disable-mcp-server', '--no-custom-instructions')
    $d = Join-Ruta $esc.Raiz 'a'
    $a = Get-ArgsCopilot -Perfil edita -Modelo 'modelo-prueba' -Cap 3 -FicheroPrompt (Join-Ruta $d 'prompt.md') -FicheroUso (Join-Ruta $d 'uso.json') -Repo $repo -Extra $extra
    Igual 'las 4 ignoradas' '--allow-all-paths|--model=x|--max-ai-credits=99|--yolo' (@($a.Ignoradas) -join '|')
    Comprueba 'pasa --deny-tool=shell(rm)' (@($a.Argumentos) -contains '--deny-tool=shell(rm)')
    Comprueba 'pasa --disable-mcp-server' (@($a.Argumentos) -contains '--disable-mcp-server')
    Comprueba 'pasa --no-custom-instructions' (@($a.Argumentos) -contains '--no-custom-instructions')
    foreach ($malo in @('--allow-all-paths', '--model=x', '--max-ai-credits=99', '--yolo')) {
      Comprueba ($malo + ' no pasa') (@($a.Argumentos) -notcontains $malo) (@($a.Argumentos) -join ' ')
    }
    Igual 'un solo --model' 1 @($a.Argumentos | Where-Object { $_ -like '--model=*' }).Count
    Igual 'un solo --max-ai-credits' 1 @($a.Argumentos | Where-Object { $_ -like '--max-ai-credits=*' }).Count
    # Por Invoke-Copilot: el falso no ve las ignoradas.
    $env:FALSO_COPILOT = 'nada'
    $libro = New-LibroCreditos -Tope 10 -TopePorLlamada 0
    $x = Llama $esc $repo $libro 'edita' 'x' 'modelo-prueba' 1 $extra
    Igual 'Invoke-Copilot devuelve las ignoradas' 4 @($x.R.Ignoradas).Count
    $reg = @(Lee-Registro $esc 'copilot')
    Comprueba 'el falso no vio --yolo' (@($reg[0].argumentos) -notcontains '--yolo')
    Comprueba 'el falso vio --deny-tool=shell(rm)' (@($reg[0].argumentos) -contains '--deny-tool=shell(rm)')
    # Los extras del fichero de ajustes entran solos.
    Actualiza-Config $esc @{ CopilotArgsExtra = @('--yolo', '--deny-tool=shell(del)') }
    $libro2 = New-LibroCreditos -Tope 10 -TopePorLlamada 0
    $y = Llama $esc $repo $libro2 'edita' 'x' 'modelo-prueba' 2
    Igual 'los extras del fichero: una ignorada' 1 @($y.R.Ignoradas).Count
    $reg2 = @(Lee-Registro $esc 'copilot')
    Comprueba 'los extras del fichero pasan por la lista blanca' (@($reg2[1].argumentos) -contains '--deny-tool=shell(del)' -and @($reg2[1].argumentos) -notcontains '--yolo')
  }

  'COP-05 el gasto sale del fichero de uso; sin el, del JSONL; sin ninguno, cuenta el tope' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-Juguete $esc
    $libro = New-LibroCreditos -Tope 10 -TopePorLlamada 0
    $env:FALSO_COPILOT = 'gasta:2'
    $a = Llama $esc $repo $libro 'edita' 'x' 'modelo-prueba' 1
    Igual 'con fichero de uso: 2 creditos' 2 $a.R.Creditos
    Igual 'y hay dato' $false $a.R.SinDato
    $env:FALSO_COPILOT = 'sin-uso'
    $b = Llama $esc $repo $libro 'edita' 'x' 'modelo-prueba' 2
    Igual 'sin fichero, del JSONL (el punto de control va por detras)' 0.5 $b.R.Creditos
    Igual 'y hay dato' $false $b.R.SinDato
    $env:FALSO_COPILOT = 'json-roto'
    $c = Llama $esc $repo $libro 'edita' 'x' 'modelo-prueba' 3
    Igual 'sin ningun dato: cuenta el tope de la llamada (10 - 2 - 0.5 = 7.5, entero 7)' 7 $c.R.Creditos
    Igual 'SinDato en la llamada' $true $c.R.SinDato
    Igual 'SinDato en el libro' 1 $libro.SinDato
    Igual 'el libro suma 2 + 0.5 + 7' 9.5 $libro.Gastado
    Igual 'tres llamadas' 3 $libro.Llamadas
    # Las lecturas, una a una.
    $uso = Join-Ruta $esc.Raiz 'uso-ejemplo.json'
    Escribe $esc.Raiz 'uso-ejemplo.json' '{"totalNanoAiu": 1500000000, "totalPremiumRequestCost": 0.5, "totalApiDurationMs": 321, "modelMetrics": {"modelo-prueba": {"usage": {"inputTokens": 1000, "outputTokens": 100, "cacheReadTokens": 7, "reasoningTokens": 3}}}}'
    $u = Read-UsoCopilot -Fichero $uso
    Igual 'Creditos' 1.5 $u.Creditos
    Igual 'NanoAiu' 1500000000 $u.NanoAiu
    Igual 'Premium' 0.5 $u.Premium
    Igual 'MsApi' 321 $u.MsApi
    Igual 'TokensEntrada' 1000 $u.TokensEntrada
    Igual 'TokensSalida' 100 $u.TokensSalida
    Igual 'TokensCache' 7 $u.TokensCache
    Igual 'TokensRazonamiento' 3 $u.TokensRazonamiento
    Escribe $esc.Raiz 'uso-roto.json' 'esto no es json {'
    $roto = Read-UsoCopilot -Fichero (Join-Ruta $esc.Raiz 'uso-roto.json')
    Comprueba 'un JSON de uso roto da null, no 0' ($null -eq $roto.Creditos -and $null -eq $roto.NanoAiu -and $null -eq $roto.TokensEntrada)
    $nada = Read-UsoCopilot -Fichero (Join-Ruta $esc.Raiz 'no-existe.json')
    Comprueba 'sin fichero da null' ($null -eq $nada.Creditos)
    Escribe $esc.Raiz 'uso-vacio.json' '{}'
    $vacio = Read-UsoCopilot -Fichero (Join-Ruta $esc.Raiz 'uso-vacio.json')
    Comprueba 'sin el dato da null, no 0' ($null -eq $vacio.Creditos -and $null -eq $vacio.TokensSalida -and $null -eq $vacio.MsApi)
    $jsonl = Join-Ruta $esc.Raiz 'salida.jsonl'
    Escribe $esc.Raiz 'salida.jsonl' ((@(
          '{"type":"assistant.message","data":{"content":"primero","model":"modelo-a"}}',
          'esto no es json {',
          '{"type":"session.usage_checkpoint","data":{"totalNanoAiu":1000000000}}',
          '{"type":"session.usage_checkpoint","data":{"accountingSnapshot":{"totalNanoAiu":2500000000}}}',
          '{"type":"model.call_final_result","data":{"model":"modelo-b"}}',
          '{"type":"assistant.message","content":"ultimo mensaje"}',
          '[1,2]',
          '{"type":"result","exitCode":0}') -join "`n") + "`n")
    $j = Read-JsonlCopilot -Fichero $jsonl
    Igual 'JSONL: el ultimo modelo' 'modelo-b' $j.ModeloUsado
    Igual 'JSONL: el ultimo totalNanoAiu' 2500000000 $j.NanoAiu
    Igual 'JSONL: el ultimo mensaje' 'ultimo mensaje' $j.TextoFinal
    Igual 'JSONL: dos lineas que no son JSON de objeto' 2 $j.LineasMalas
    $jv = Read-JsonlCopilot -Fichero (Join-Ruta $esc.Raiz 'no-existe.jsonl')
    Comprueba 'JSONL sin fichero: todo null o vacio' ($null -eq $jv.ModeloUsado -and $null -eq $jv.NanoAiu -and $jv.TextoFinal -eq '' -and $jv.LineasMalas -eq 0)
  }

  'COP-06 una tabla de 7 textos de fallo da su categoria' = {
    foreach ($categoria in $textosFallo.Keys) {
      Igual ('el texto de ' + $categoria) $categoria (Get-FalloCopilot -Texto $textosFallo[$categoria] -Codigo 1)
    }
    # Prioridad: el tope va antes que la cuota aunque el texto diga las dos cosas.
    Igual 'tope antes que cuota' 'tope' (Get-FalloCopilot -Texto 'quota: max-ai-credits limit reached' -Codigo 1)
    # Por Invoke-Copilot: un fallo del entorno es ENTORNO y uno desconocido es FALLO.
    $esc = Nuevo-Escenario
    $repo = Nuevo-Juguete $esc
    $n = 0
    foreach ($par in @(@('cuota', 'ENTORNO', 'cuota'), @('sin-sesion', 'ENTORNO', 'sesion'), @('modelo-no', 'ENTORNO', 'modelo'), @('opcion-no', 'ENTORNO', 'opcion'))) {
      $n++
      $env:FALSO_COPILOT = $par[0]
      $x = Llama $esc $repo (New-LibroCreditos -Tope 10 -TopePorLlamada 0) 'edita' 'x' 'modelo-prueba' $n
      Igual ('el falso ' + $par[0] + ': estado') $par[1] $x.R.Estado
      Igual ('el falso ' + $par[0] + ': categoria') $par[2] $x.R.Categoria
    }
  }

  'COP-07 un Copilot colgado con un hijo: TIEMPO, sin huerfanos y con el tope contado' = {
    $esc = Nuevo-Escenario -Config @{ MinutosCopilot = 0.05 }
    $repo = Nuevo-Juguete $esc
    $env:FALSO_COPILOT = 'dormido'
    $libro = New-LibroCreditos -Tope 5 -TopePorLlamada 0
    $x = Llama $esc $repo $libro
    Igual 'estado' 'TIEMPO' $x.R.Estado
    Comprueba 'vuelve en menos de 20 s' ($x.R.Segundos -lt 20) ([string]$x.R.Segundos)
    $pids = @(Get-PidsFalso $esc)
    Comprueba 'el falso apunto sus dos PID' ($pids.Count -eq 2) ($pids -join ',')
    $vivos = @(Espera-Muertos $pids 10)
    Comprueba 'no quedan huerfanos' ($vivos.Count -eq 0) ($vivos -join ',')
    Igual 'el tope de la llamada cuenta como gastado' 5 $libro.Gastado
    Igual 'sin dato' 1 $libro.SinDato
    Igual 'una llamada' 1 $libro.Llamadas
  }

  'COP-08 prompt.md va en UTF-8 sin BOM, -p lo nombra y --add-dir apunta a su carpeta' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-Juguete $esc
    $env:FALSO_COPILOT = 'nada'
    $prompt = 'Corrige el m' + [char]0xE9 + 'todo de la ' + [char]0xF1 + 'andu "con comillas"' + "`n" + 'y un salto de l' + [char]0xED + 'nea.'
    $libro = New-LibroCreditos -Tope 10 -TopePorLlamada 0
    $x = Llama $esc $repo $libro 'edita' $prompt
    $fichero = Join-Ruta $x.DirLlamada 'prompt.md'
    $bytes = [System.IO.File]::ReadAllBytes($fichero)
    Comprueba 'no empieza por el BOM' (-not ($bytes.Length -ge 3 -and $bytes[0] -eq 239 -and $bytes[1] -eq 187 -and $bytes[2] -eq 191))
    Comprueba 'es el texto en UTF-8' (([System.Text.Encoding]::UTF8.GetString($bytes)) -ceq $prompt)
    Comprueba 'lleva los bytes UTF-8 de la e con tilde' ([System.Array]::IndexOf($bytes, [byte]195) -ge 0)
    $reg = @(Lee-Registro $esc 'copilot')
    $p = @($reg[0].argumentos)[1]
    Comprueba '-p nombra el fichero' ($p.Contains($fichero)) $p
    Comprueba 'el prompt no va en la linea de ordenes' ((@($reg[0].argumentos) -join ' ') -notlike '*andu*')
    Igual 'el falso leyo el prompt del fichero' $prompt $reg[0].prompt
    Comprueba '--add-dir apunta a la carpeta del prompt' (@($reg[0].argumentos) -contains ('--add-dir=' + $x.DirLlamada))
    Comprueba 'salida.jsonl existe' (Test-Path -LiteralPath (Join-Ruta $x.DirLlamada 'salida.jsonl') -PathType Leaf)
    Comprueba 'errores.txt existe' (Test-Path -LiteralPath (Join-Ruta $x.DirLlamada 'errores.txt') -PathType Leaf)
  }

  'COP-09 el falso hace commit en el repo: VIOLACION con el ref movido' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-Juguete $esc
    $env:FALSO_COPILOT = 'commit'
    $libro = New-LibroCreditos -Tope 10 -TopePorLlamada 0
    $x = Llama $esc $repo $libro
    Igual 'estado' 'VIOLACION' $x.R.Estado
    Comprueba 'HEAD movido' (@($x.R.RefsMovidas) -contains 'HEAD') (@($x.R.RefsMovidas) -join ',')
    Comprueba 'refs/heads/main movido' (@($x.R.RefsMovidas) -contains 'refs/heads/main') (@($x.R.RefsMovidas) -join ',')
    Igual 'se conto la llamada' 1 $libro.Llamadas
  }

  'COP-10 el perfil lee lleva sus 5 opciones y no lleva --allow-all-tools' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-Juguete $esc
    $d = Join-Ruta $esc.Raiz 'a'
    $a = @((Get-ArgsCopilot -Perfil lee -Modelo 'modelo-prueba' -Cap 3 -FicheroPrompt (Join-Ruta $d 'prompt.md') -FicheroUso (Join-Ruta $d 'uso.json') -Repo $repo -SinInstrucciones).Argumentos)
    foreach ($o in @('--available-tools=view', '--deny-tool=write', '--deny-tool=shell', '--disable-builtin-mcps', '--no-custom-instructions')) {
      Igual ('lleva ' + $o + ' una vez') 1 @($a | Where-Object { $_ -ceq $o }).Count
    }
    Comprueba 'no lleva --allow-all-tools' ($a -notcontains '--allow-all-tools')
    Comprueba 'no lleva el deny de git del perfil edita' ($a -notcontains '--deny-tool=shell(git)')
    foreach ($o in @('--no-ask-user', '--no-auto-update', '--output-format=json')) { Comprueba ('lleva ' + $o) ($a -contains $o) }
    # Por Invoke-Copilot, el falso ve las mismas opciones.
    $env:FALSO_COPILOT = 'nada'
    $libro = New-LibroCreditos -Tope 10 -TopePorLlamada 0
    $x = Llama $esc $repo $libro 'lee'
    Igual 'estado' 'OK' $x.R.Estado
    $reg = @(Lee-Registro $esc 'copilot')
    Comprueba 'el falso vio --available-tools=view' (@($reg[0].argumentos) -contains '--available-tools=view')
    Comprueba 'el falso no vio --allow-all-tools' (@($reg[0].argumentos) -notcontains '--allow-all-tools')
    $malo = Captura { [void](Get-ArgsCopilot -Perfil 'otro' -Modelo 'm' -Cap 1 -FicheroPrompt 'p' -FicheroUso 'u' -Repo $repo) }
    Comprueba 'un perfil desconocido da error' ($null -ne $malo)
  }

  'COP-11 si Copilot usa otro modelo, el resultado lo dice' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-Juguete $esc
    $env:FALSO_COPILOT = 'otro-modelo'
    $libro = New-LibroCreditos -Tope 10 -TopePorLlamada 0
    $x = Llama $esc $repo $libro
    Igual 'ModeloUsado' 'modelo-otro-prueba' $x.R.ModeloUsado
    Igual 'estado' 'OK' $x.R.Estado
    $env:FALSO_COPILOT = 'nada'
    $y = Llama $esc $repo $libro 'edita' 'x' 'modelo-prueba' 2
    Igual 'ModeloUsado normal' 'modelo-prueba' $y.R.ModeloUsado
    Igual 'TextoFinal' 'No he cambiado nada.' $y.R.TextoFinal
  }

  'CRE-01 las reservas y los cierres suman bien y la linea de creditos tiene el formato exacto' = {
    $libro = New-LibroCreditos -Tope 10 -TopePorLlamada 4
    Igual 'Tope' 10 $libro.Tope
    Igual 'cap inicial' 4 (Get-CapLlamada -Libro $libro)
    $r1 = Add-Reserva -Libro $libro -Cap 4
    Igual 'reservado 4' 4 $libro.Reservado
    Igual 'cap con 4 reservados' 4 (Get-CapLlamada -Libro $libro)
    $r2 = Add-Reserva -Libro $libro -Cap 4
    Igual 'reservado 8' 8 $libro.Reservado
    Igual 'cap con 8 reservados' 2 (Get-CapLlamada -Libro $libro)
    Close-Reserva -Libro $libro -Reserva $r1 -Real 1.25
    Igual 'gastado 1.25' 1.25 $libro.Gastado
    Igual 'reservado 4' 4 $libro.Reservado
    Igual 'una llamada' 1 $libro.Llamadas
    Close-Reserva -Libro $libro -Reserva $r2 -Real $null
    Igual 'sin dato cuenta el tope de la llamada' 5.25 $libro.Gastado
    Igual 'reservado 0' 0 $libro.Reservado
    Igual 'dos llamadas' 2 $libro.Llamadas
    Igual 'una sin dato' 1 $libro.SinDato
    Igual 'la linea con nota' 'CREDITOS: gastados 5.25 de 10 en 2 llamadas (1 sin dato, contadas a su tope)' (Format-LineaCreditos -Libro $libro)
    $otro = New-LibroCreditos -Tope 10 -TopePorLlamada 0
    $r = Add-Reserva -Libro $otro -Cap 10
    Close-Reserva -Libro $otro -Reserva $r -Real 1.25
    Igual 'una llamada: singular y sin nota' 'CREDITOS: gastados 1.25 de 10 en 1 llamada' (Format-LineaCreditos -Libro $otro)
    $cero = New-LibroCreditos -Tope 10 -TopePorLlamada 0
    Igual 'cero llamadas' 'CREDITOS: gastados 0 de 10 en 0 llamadas' (Format-LineaCreditos -Libro $cero)
    Igual 'sin libro' 'CREDITOS: gastados 0 en 0 llamadas' (Format-LineaCreditos -Libro $null)
    # El cap nunca baja de 1 entero: menos de 1 es 0.
    $casiLleno = New-LibroCreditos -Tope 3 -TopePorLlamada 0
    $rx = Add-Reserva -Libro $casiLleno -Cap 2
    Close-Reserva -Libro $casiLleno -Reserva $rx -Real 2.5
    Igual 'quedan 0.5: cap 0' 0 (Get-CapLlamada -Libro $casiLleno)
    # Los numeros salen con punto y como mucho 3 decimales, con cualquier cultura.
    $hilo = [System.Threading.Thread]::CurrentThread
    $antes = $hilo.CurrentCulture
    try {
      $rara = [System.Globalization.CultureInfo]::InvariantCulture.Clone()
      $rara.NumberFormat.NumberDecimalSeparator = ','
      $hilo.CurrentCulture = $rara
      $l = New-LibroCreditos -Tope 10 -TopePorLlamada 0
      $rr = Add-Reserva -Libro $l -Cap 10
      Close-Reserva -Libro $l -Reserva $rr -Real 0.12345
      Igual 'con coma decimal en la cultura' 'CREDITOS: gastados 0.123 de 10 en 1 llamada' (Format-LineaCreditos -Libro $l)
    }
    finally { $hilo.CurrentCulture = $antes }
  }

  'COP-12 FlagEsfuerzo: solo --letras-y-guiones y nunca uno de los que pone el kit; si no, 2 sin lanzar nada' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-Juguete $esc
    $d = Join-Ruta $esc.Raiz 'llamada-flag'
    foreach ($bueno in @('--reasoning-effort', '--esfuerzo-prueba', '--effort')) {
      Actualiza-Config $esc @{ FlagEsfuerzo = $bueno }
      $a = Get-ArgsCopilot -Perfil edita -Modelo 'modelo-prueba' -Cap 3 -FicheroPrompt (Join-Ruta $d 'prompt.md') -FicheroUso (Join-Ruta $d 'uso.json') -Repo $repo -Esfuerzo 'high'
      Comprueba ($bueno + ' vale') (@($a.Argumentos) -contains ($bueno + '=high')) (@($a.Argumentos) -join ' ')
    }
    $malos = @('--model', '--max-ai-credits', '--deny-tool', '--allow-all-paths', '--allow-all-tools', '--allow-tool', '--usage-output-file', '--prompt', '-p',
      '--add-dir', '--no-ask-user', '--output-format', '--available-tools', '--disable-builtin-mcps', '--no-custom-instructions',
      'reasoning', '--Reasoning', '--effort2', '--effort=high', '--effort high', '--', '')
    foreach ($malo in $malos) {
      Actualiza-Config $esc @{ FlagEsfuerzo = $malo }
      $c = Codigo-De { [void](Get-ArgsCopilot -Perfil edita -Modelo 'modelo-prueba' -Cap 3 -FicheroPrompt (Join-Ruta $d 'prompt.md') -FicheroUso (Join-Ruta $d 'uso.json') -Repo $repo -Esfuerzo 'high') }
      Igual ('"' + $malo + '" da 2') 2 $c
    }
    Actualiza-Config $esc @{ FlagEsfuerzo = '--allow-all-paths'; Esfuerzo = 'high' }
    $libro = New-LibroCreditos -Tope 10 -TopePorLlamada 0
    $env:FALSO_COPILOT = 'nada'
    Igual 'Invoke-Copilot con un flag peligroso da 2' 2 (Codigo-De { [void](Llama $esc $repo $libro) })
    Igual 'y no lanza a Copilot' 0 @(Lee-Registro $esc 'copilot').Count
    Igual 'ni gasta del libro' 0 $libro.Reservado
  }

  'COP-13 si Copilot declara mas que el tope de la llamada, sale un aviso con los dos numeros; si no, ninguno' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-Juguete $esc
    $libro = New-LibroCreditos -Tope 10 -TopePorLlamada 0
    $env:FALSO_COPILOT = 'gasta:50'
    $todo = @(Llama $esc $repo $libro 'edita' 'x' 'modelo-prueba' 1 6>&1)
    $avisos = @($todo | Where-Object { $_ -is [System.Management.Automation.InformationRecord] } | ForEach-Object { [string]$_.MessageData.Message })
    Comprueba 'el aviso dice lo declarado y el tope' (@($avisos | Where-Object { $_.Contains('Copilot declaro 50 creditos con un tope de 10') }).Count -eq 1) ($avisos -join ' | ')
    $x = @($todo | Where-Object { $_ -isnot [System.Management.Automation.InformationRecord] })[-1]
    Igual 'el gasto declarado se cuenta tal cual' 50 $x.R.Creditos
    $env:FALSO_COPILOT = 'gasta:2'
    $libro2 = New-LibroCreditos -Tope 10 -TopePorLlamada 0
    $otro = @(Llama $esc $repo $libro2 'edita' 'x' 'modelo-prueba' 2 6>&1)
    Igual 'con 2 de 10 no hay aviso de gasto' 0 @($otro | Where-Object { $_ -is [System.Management.Automation.InformationRecord] -and ([string]$_.MessageData.Message).Contains('declaro') }).Count
  }

  'COP-14 un gasto absurdo (mas de 1e15 nano) cuenta como sin dato, en el fichero de uso y en el JSONL' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-Juguete $esc
    $libro = New-LibroCreditos -Tope 10 -TopePorLlamada 0
    $env:FALSO_COPILOT = 'uso-enorme'
    $x = Llama $esc $repo $libro
    Igual 'cuenta el tope de la llamada' 10 $x.R.Creditos
    Igual 'SinDato en la llamada' $true $x.R.SinDato
    Igual 'SinDato en el libro' 1 $libro.SinDato
    Escribe $esc.Raiz 'uso-enorme.json' '{"totalNanoAiu": 1e30}'
    $u = Read-UsoCopilot -Fichero (Join-Ruta $esc.Raiz 'uso-enorme.json')
    Comprueba 'el fichero de uso con 1e30 da null' ($null -eq $u.Creditos -and $null -eq $u.NanoAiu)
    Escribe $esc.Raiz 'uso-limite.json' '{"totalNanoAiu": 1000000000000000}'
    Igual 'justo 1e15 nano vale: un millon de creditos' 1000000 (Read-UsoCopilot -Fichero (Join-Ruta $esc.Raiz 'uso-limite.json')).Creditos
    Escribe $esc.Raiz 'uso-pasado.json' '{"totalNanoAiu": 1000000000000001}'
    Comprueba 'un nano mas de 1e15 ya es absurdo' ($null -eq (Read-UsoCopilot -Fichero (Join-Ruta $esc.Raiz 'uso-pasado.json')).Creditos)
    Escribe $esc.Raiz 'salida-enorme.jsonl' "{`"type`":`"session.usage_checkpoint`",`"data`":{`"totalNanoAiu`":1e30}}`n"
    Comprueba 'el JSONL con 1e30 da null' ($null -eq (Read-JsonlCopilot -Fichero (Join-Ruta $esc.Raiz 'salida-enorme.jsonl')).NanoAiu)
  }

  'COP-15 el JSONL lee el evento result y una linea que no es un objeto cuenta como mala' = {
    $esc = Nuevo-Escenario
    Escribe $esc.Raiz 'solo-result.jsonl' ('{"type":"result","exitCode":0,"result":"texto del resultado","usage":{"totalNanoAiu":4000000000},"data":{"model":"modelo-r"}}' + "`n")
    $r = Read-JsonlCopilot -Fichero (Join-Ruta $esc.Raiz 'solo-result.jsonl')
    Igual 'nano de usage' 4000000000 $r.NanoAiu
    Igual 'texto de result' 'texto del resultado' $r.TextoFinal
    Igual 'modelo de data.model' 'modelo-r' $r.ModeloUsado
    Escribe $esc.Raiz 'result-data.jsonl' ('{"type":"result","data":{"totalNanoAiu":5000000000}}' + "`n")
    Igual 'nano de data.totalNanoAiu' 5000000000 (Read-JsonlCopilot -Fichero (Join-Ruta $esc.Raiz 'result-data.jsonl')).NanoAiu
    Escribe $esc.Raiz 'result-data-usage.jsonl' ('{"type":"result","data":{"usage":{"totalNanoAiu":6000000000}}}' + "`n")
    Igual 'nano de data.usage.totalNanoAiu' 6000000000 (Read-JsonlCopilot -Fichero (Join-Ruta $esc.Raiz 'result-data-usage.jsonl')).NanoAiu
    Escribe $esc.Raiz 'result-despues.jsonl' ((@(
          '{"type":"assistant.message","data":{"content":"el mensaje","model":"modelo-a"}}',
          '{"type":"session.usage_checkpoint","data":{"totalNanoAiu":1000000000}}',
          '{"type":"result","result":"otro texto","usage":{"totalNanoAiu":3000000000}}') -join "`n") + "`n")
    $c = Read-JsonlCopilot -Fichero (Join-Ruta $esc.Raiz 'result-despues.jsonl')
    Igual 'el gasto final de result gana al punto de control' 3000000000 $c.NanoAiu
    Igual 'el texto ya dicho no se pisa' 'el mensaje' $c.TextoFinal
    Escribe $esc.Raiz 'no-objetos.jsonl' ((@('12', '"x"', 'true', 'null', '[1,2]', 'esto no es json {', '{"type":"assistant.message","content":"bien"}') -join "`n") + "`n")
    $n = Read-JsonlCopilot -Fichero (Join-Ruta $esc.Raiz 'no-objetos.jsonl')
    Igual 'seis lineas que no son un objeto' 6 $n.LineasMalas
    Igual 'la buena se lee' 'bien' $n.TextoFinal
  }

  'COP-16 un proceso que Copilot deja vivo en segundo plano muere al acabar la llamada y la marca del entorno no se queda' = {
    if (Test-EsWindows) { throw 'OMITIR-CASO:matar lo que deja Copilot solo se puede fuera de Windows' }
    $esc = Nuevo-Escenario
    $repo = Nuevo-Juguete $esc
    $libro = New-LibroCreditos -Tope 10 -TopePorLlamada 0
    $env:FALSO_COPILOT = 'fondo'
    $antes = [System.Environment]::GetEnvironmentVariable('JSKIT_MARCA_COPILOT')
    $x = Llama $esc $repo $libro
    Igual 'estado' 'OK' $x.R.Estado
    Igual 'la marca del entorno queda como estaba' $antes ([System.Environment]::GetEnvironmentVariable('JSKIT_MARCA_COPILOT'))
    $pids = @([System.IO.File]::ReadAllLines((Join-Ruta $esc.Estado 'fondo.pid')) | Where-Object { $_ } | ForEach-Object { [int]$_ })
    Igual 'el falso apunto un proceso' 1 $pids.Count
    $vivos = @(Espera-Muertos $pids 5)
    Comprueba 'ya no vive' ($vivos.Count -eq 0) ($vivos -join ',')
    Start-Sleep -Seconds 3
    Comprueba 'y no pudo escribir en el test' (-not (Lee $repo 'src/test/java/com/ejemplo/CalculadoraTest.java').Contains('SABOTEADO'))
  }

  'CRE-02 un tope por llamada mayor que el tope de la orden, o menor que 1, da 2 al crear el libro' = {
    Igual 'mayor que el tope' 2 (Codigo-De { [void](New-LibroCreditos -Tope 10 -TopePorLlamada 20) })
    Igual 'menor que 1' 2 (Codigo-De { [void](New-LibroCreditos -Tope 10 -TopePorLlamada 0.5) })
    $e = Captura { [void](New-LibroCreditos -Tope 10 -TopePorLlamada 20) }
    Comprueba 'el mensaje nombra el ajuste y su fichero' ($null -ne $e -and $e.Exception.Message.Contains('TopePorLlamada') -and $e.Exception.Message.Contains('config.local.psd1')) "$($e.Exception.Message)"
    Igual 'igual al tope vale' 'sin-error' (Codigo-De { [void](New-LibroCreditos -Tope 10 -TopePorLlamada 10) })
    Igual 'cero (sin tope por llamada) vale' 'sin-error' (Codigo-De { [void](New-LibroCreditos -Tope 10 -TopePorLlamada 0) })
    Igual 'uno vale' 'sin-error' (Codigo-De { [void](New-LibroCreditos -Tope 10 -TopePorLlamada 1) })
    Igual 'un tope de orden menor que 1 sin tope por llamada vale' 'sin-error' (Codigo-De { [void](New-LibroCreditos -Tope 0.5 -TopePorLlamada 0) })
  }
}

Invoke-Banco $casos 'probar-lib-copilot.ps1'
