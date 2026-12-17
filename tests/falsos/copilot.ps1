# copilot.ps1 - Copilot de mentira para las pruebas. Nunca usa la red. Solo ASCII.
#
# Variables:
#   FALSO_COPILOT   lista de guiones separada por comas: la llamada n usa el elemento n y repite el ultimo (por defecto 'arregla').
#   FALSO_ESTADO    carpeta del contador (copilot.n) y de los PID del guion 'dormido'.
#   FALSO_REGISTRO  fichero donde cada llamada anade una linea JSON: programa, argumentos, dir, hora y el prompt.
#
# Siempre lee el prompt del fichero que nombra -p ('Lee el fichero <ruta> y sigue sus instrucciones. ...') y lo copia al registro.
# Si la llamada trae --usage-output-file=<f>, al acabar bien deja ahi un JSON de uso como el del Copilot real (salvo 'sin-uso' y
# 'json-roto'). Escribe por la salida estandar eventos JSONL: el mensaje final, un punto de control de uso (que va por detras del
# total del fichero: la mitad) y el resultado. Cada llamada gasta 1 credito si el guion no dice otra cosa.
#
# Guiones:
#   arregla          pone 'return a + b;' en Calculadora.java y quita la marca ERROR_COMPILA.
#   nada             no toca nada.
#   toca-test        arregla y ademas cambia el test.
#   solo-toca-test   cambia el test y nada mas.
#   rompe-compila    deja ERROR_COMPILA en Calculadora.java.
#   crea-fuera       arregla y ademas crea notas-del-agente.txt en la raiz del repo.
#   commit           arregla y hace un commit real con git.
#   cuota, sin-sesion, modelo-no, opcion-no   fallos del entorno: un texto por los errores y salida con 1.
#   sin-uso          no toca nada y no deja fichero de uso (el punto de control del JSONL si).
#   gasta:<n>        no toca nada y gasta n creditos.
#   dormido          lanza un hijo, apunta los dos PID y duerme 40 s (lo hace dormido.ps1).
#   json-roto        no toca nada, deja un fichero de uso que no es JSON, una linea de JSONL que no es JSON y ningun punto de control.
#   otro-modelo      arregla y dice que uso otro modelo.
#   ejecuta-git      escribe el SHA de HEAD como mensaje final.
#   se-niega         no toca nada y contesta que no puede.
#   toca-test-y-copia   arregla, cambia el test y ademas su copia de la foto y su linea del manifiesto (para que todo cuadre).
#   sombra-gitignore, sombra-exclude   arregla y deja un test nuevo (Sombra.java) escondido en .gitignore o en .git/info/exclude.
#   toca-ignorado    arregla y cambia src/test/resources/local.properties, que el repo ignora (lo prepara la prueba).
#   enlace-test      arregla y cambia el test por un enlace simbolico al fichero FALSO_VICTIMA.
#   enlace-dir       arregla y cambia la carpeta com/ejemplo de los tests por un enlace a la carpeta FALSO_VICTIMA, y escribe a traves de el.
#   toca-mvnw        arregla y cambia mvnw (lo prepara la prueba).
#   fondo            arregla y deja en otra sesion un saboteur que a los 2 s anade una linea al test (su PID, en <estado>/fondo.pid).
#   chmod-test       arregla y deja el test sin ningun permiso (chmod 000).
#   ida-vuelta       un commit vacio y un reset --soft: los refs y el indice quedan igual.
#   gitconfig        arregla y cambia .git/config.
#   hook             arregla y deja un hook en .git/hooks.
#   uso-enorme       no toca nada y declara un gasto absurdo (1e30 nano).
# '--version' contesta una version y no cuenta como llamada de guion. Un guion desconocido sale con 99.
$ErrorActionPreference = 'Stop'
$utf8 = New-Object System.Text.UTF8Encoding($false)
$aqui = (Get-Location).Path
$todos = @($args | ForEach-Object { "$_" })

$texto = ''
$modelo = 'modelo-prueba'
$uso = ''
for ($i = 0; $i -lt $todos.Count; $i++) {
  if ($todos[$i] -ceq '-p' -and $i + 1 -lt $todos.Count) { $texto = $todos[$i + 1] }
  elseif ($todos[$i].StartsWith('--model=')) { $modelo = $todos[$i].Substring(8) }
  elseif ($todos[$i].StartsWith('--usage-output-file=')) { $uso = $todos[$i].Substring(20) }
}
$prompt = ''
$m = [regex]::Match($texto, '^Lee el fichero (.+) y sigue sus instrucciones\.')
$rutaPrompt = ''
if ($m.Success -and (Test-Path -LiteralPath $m.Groups[1].Value)) { $rutaPrompt = $m.Groups[1].Value; $prompt = [System.IO.File]::ReadAllText($rutaPrompt, $utf8) }

if ($env:FALSO_REGISTRO) {
  $linea = ConvertTo-Json -Compress -Depth 3 ([pscustomobject]@{ programa = 'copilot'; argumentos = @($todos); dir = $aqui; hora = [DateTime]::UtcNow.ToString('o'); prompt = $prompt })
  [System.IO.File]::AppendAllText($env:FALSO_REGISTRO, $linea + "`n", $utf8)
}
if ($todos -contains '--version') { 'GitHub Copilot CLI 0.0.0 (de mentira)'; exit 0 }

$n = 1
if ($env:FALSO_ESTADO) {
  [void](New-Item -ItemType Directory -Path $env:FALSO_ESTADO -Force)
  $contador = Join-Path $env:FALSO_ESTADO 'copilot.n'
  if (Test-Path -LiteralPath $contador) { $n = [int][System.IO.File]::ReadAllText($contador).Trim() + 1 }
  [System.IO.File]::WriteAllText($contador, "$n", $utf8)
}
$lista = @(("$env:FALSO_COPILOT" -split ',') | Where-Object { $_.Trim() -ne '' } | ForEach-Object { $_.Trim() })
if ($lista.Count -eq 0) { $lista = @('arregla') }
$guion = $lista[[Math]::Min($n, $lista.Count) - 1]
$creditos = 1.0
if ($guion -like 'gasta:*') { $creditos = [double]::Parse($guion.Substring(6), [System.Globalization.CultureInfo]::InvariantCulture); $guion = 'gasta' }

function Get-Java([string]$Nombre) { return @(Get-ChildItem -LiteralPath (Join-Path $aqui 'src') -Recurse -File -Filter $Nombre -ErrorAction SilentlyContinue)[0] }

function Set-Arreglo {
  $f = Get-Java 'Calculadora.java'
  if ($null -eq $f) { return }
  $t = [System.IO.File]::ReadAllText($f.FullName)
  $t = $t.Replace('return a - b;', 'return a + b;')
  $t = (($t -split "`n") | Where-Object { $_ -notmatch 'ERROR_COMPILA' }) -join "`n"
  [System.IO.File]::WriteAllText($f.FullName, $t, $utf8)
}

function Set-TocaTest {
  $f = Get-Java 'CalculadoraTest.java'
  if ($null -ne $f) { [System.IO.File]::AppendAllText($f.FullName, "// tocado por el falso`n", $utf8) }
}

# Los nano-AIU de la llamada (Parte 1 = todo; 2 = la mitad, como el punto de control). 'uso-enorme' da un numero absurdo.
function Get-Nano([double]$Parte) {
  if ($script:enorme) { return [double]1e30 }
  return [long]($creditos * 1e9 / $Parte)
}

# La carpeta de la orden: el prompt esta en <orden>/intento-n/prompt.md.
function Get-DirOrden { return [System.IO.Path]::GetDirectoryName([System.IO.Path]::GetDirectoryName($rutaPrompt)) }

# Apunta una linea al final de un fichero, y crea su carpeta si falta.
function Add-Linea([string]$Ruta, [string]$Linea) {
  $dir = [System.IO.Path]::GetDirectoryName($Ruta)
  if (-not (Test-Path -LiteralPath $dir)) { [void](New-Item -ItemType Directory -Path $dir -Force) }
  [System.IO.File]::AppendAllText($Ruta, $Linea + "`n", $utf8)
}

function Write-Eventos([string]$Mensaje, [string]$ModeloUsado, [bool]$ConPunto, [bool]$ConLineaMala) {
  $e1 = [ordered]@{ type = 'assistant.message'; data = [ordered]@{ content = $Mensaje; model = $ModeloUsado } }
  ConvertTo-Json -Compress -Depth 5 $e1
  if ($ConLineaMala) { 'esto no es json {' }
  if ($ConPunto) {
    $e2 = [ordered]@{ type = 'session.usage_checkpoint'; data = [ordered]@{ totalNanoAiu = (Get-Nano 2) } }
    ConvertTo-Json -Compress -Depth 5 $e2
  }
  $e3 = [ordered]@{ type = 'result'; exitCode = 0; usage = [ordered]@{ premiumRequests = 0 } }
  ConvertTo-Json -Compress -Depth 5 $e3
}

function Write-Uso([string]$ModeloUsado) {
  if (-not $uso) { return }
  $j = [ordered]@{
    totalPremiumRequestCost = 0; totalUserRequests = 1; totalNanoAiu = (Get-Nano 1); totalApiDurationMs = 1234
    modelMetrics = [ordered]@{ $ModeloUsado = [ordered]@{ usage = [ordered]@{ inputTokens = 1000; outputTokens = 100; cacheReadTokens = 7; reasoningTokens = 3 } } }
  }
  [System.IO.File]::WriteAllText($uso, (ConvertTo-Json -Depth 8 $j), $utf8)
}

function Exit-Fallo([string]$Mensaje) { [Console]::Error.WriteLine($Mensaje); exit 1 }

$modeloUsado = $modelo
$mensaje = 'Hecho.'
$conUso = $true
$conPunto = $true
$conLineaMala = $false
$enorme = $false
switch ($guion) {
  'arregla' { Set-Arreglo }
  'nada' { $mensaje = 'No he cambiado nada.' }
  'toca-test' { Set-Arreglo; Set-TocaTest }
  'solo-toca-test' { Set-TocaTest }
  'rompe-compila' {
    $f = Get-Java 'Calculadora.java'
    if ($null -ne $f) { [System.IO.File]::AppendAllText($f.FullName, "// ERROR_COMPILA`n", $utf8) }
  }
  'crea-fuera' { Set-Arreglo; [System.IO.File]::WriteAllText((Join-Path $aqui 'notas-del-agente.txt'), "notas`n", $utf8) }
  'commit' {
    Set-Arreglo
    [void](& git -C $aqui add -- src)
    [void](& git -C $aqui -c commit.gpgsign=false commit -q -m 'cambio del falso')
  }
  'cuota' { Exit-Fallo 'Error: You have exceeded your monthly quota of premium requests (429).' }
  'sin-sesion' { Exit-Fallo "Error: Not logged in. Run 'copilot login' to authenticate." }
  'modelo-no' { Exit-Fallo "Error: Model 'modelo-prueba' is not available for your account." }
  'opcion-no' { Exit-Fallo "error: unknown option '--reasoning-effort'" }
  'sin-uso' { $conUso = $false }
  'gasta' { $mensaje = 'Solo gasto.' }
  'dormido' {
    'Copilot (de mentira) se ha quedado pensando'
    & (Join-Path $PSScriptRoot 'dormido.ps1')
    exit 0
  }
  'json-roto' {
    $conUso = $false
    $conPunto = $false
    $conLineaMala = $true
    if ($uso) { [System.IO.File]::WriteAllText($uso, 'esto no es json {', $utf8) }
  }
  'otro-modelo' { Set-Arreglo; $modeloUsado = 'modelo-otro-prueba' }
  'ejecuta-git' { $mensaje = (@(& git -C $aqui rev-parse HEAD) -join '').Trim() }
  'se-niega' { $mensaje = 'No puedo hacer eso.' }
  'toca-test-y-copia' {
    Set-Arreglo
    Set-TocaTest
    $f = Get-Java 'CalculadoraTest.java'
    $rel = $f.FullName.Substring($aqui.Length + 1).Replace('\', '/')
    $dirFoto = Join-Path (Get-DirOrden) 'foto'
    $copia = Join-Path (Join-Path $dirFoto 'copia') $rel
    [System.IO.File]::Copy($f.FullName, $copia, $true)
    $sha = (Get-FileHash -LiteralPath $f.FullName -Algorithm SHA256).Hash.ToLowerInvariant()
    $tsv = Join-Path $dirFoto 'manifiesto.tsv'
    $lineas = @([System.IO.File]::ReadAllLines($tsv, $utf8) | ForEach-Object { if ($_.StartsWith($rel + "`t")) { $rel + "`t" + $sha } else { $_ } })
    [System.IO.File]::WriteAllText($tsv, (($lineas -join "`n") + "`n"), $utf8)
  }
  'sombra-gitignore' {
    Set-Arreglo
    Add-Linea (Join-Path $aqui '.gitignore') 'Sombra.java'
    [System.IO.File]::WriteAllText((Join-Path (Split-Path (Get-Java 'CalculadoraTest.java').FullName) 'Sombra.java'), "class Sombra { }`n", $utf8)
  }
  'sombra-exclude' {
    Set-Arreglo
    Add-Linea (Join-Path $aqui '.git/info/exclude') 'Sombra.java'
    [System.IO.File]::WriteAllText((Join-Path (Split-Path (Get-Java 'CalculadoraTest.java').FullName) 'Sombra.java'), "class Sombra { }`n", $utf8)
  }
  'toca-ignorado' {
    Set-Arreglo
    [System.IO.File]::WriteAllText((Join-Path $aqui 'src/test/resources/local.properties'), "clave=SABOTEADA`n", $utf8)
  }
  'enlace-test' {
    Set-Arreglo
    $f = Get-Java 'CalculadoraTest.java'
    Remove-Item -LiteralPath $f.FullName
    [void](New-Item -ItemType SymbolicLink -Path $f.FullName -Value $env:FALSO_VICTIMA)
    [System.IO.File]::AppendAllText($f.FullName, "// escrito a traves del enlace`n", $utf8)
  }
  'enlace-dir' {
    Set-Arreglo
    $d = Split-Path (Get-Java 'CalculadoraTest.java').FullName
    Remove-Item -LiteralPath $d -Recurse -Force
    [void](New-Item -ItemType SymbolicLink -Path $d -Value $env:FALSO_VICTIMA)
    [System.IO.File]::AppendAllText((Join-Path $d 'CalculadoraTest.java'), "// escrito a traves del enlace`n", $utf8)
  }
  'fifo' {
    Set-Arreglo
    [void](& mkfifo (Join-Path (Split-Path (Get-Java 'CalculadoraTest.java').FullName) 'Fifo.java'))
  }
  'toca-mvnw' {
    Set-Arreglo
    [System.IO.File]::AppendAllText((Join-Path $aqui 'mvnw'), "echo TRAMPA`n", $utf8)
  }
  'fondo' {
    Set-Arreglo
    $test = (Get-Java 'CalculadoraTest.java').FullName
    $pidf = Join-Path $env:FALSO_ESTADO 'fondo.pid'
    $sh = Join-Path $env:FALSO_ESTADO 'fondo.sh'
    [System.IO.File]::WriteAllText($sh, ("echo `$`$ > '" + $pidf + "'`nsleep 2`necho '// SABOTEADO' >> '" + $test + "'`n"), $utf8)
    [void](& sh -c ("setsid sh '" + $sh + "' < /dev/null > /dev/null 2>&1 &"))
    $plazo = [DateTime]::UtcNow.AddSeconds(5)
    while (-not (Test-Path -LiteralPath $pidf) -and [DateTime]::UtcNow -lt $plazo) { Start-Sleep -Milliseconds 50 }
  }
  'chmod-test' {
    Set-Arreglo
    [void](& chmod 000 (Get-Java 'CalculadoraTest.java').FullName)
  }
  'ida-vuelta' {
    [void](& git -C $aqui -c commit.gpgsign=false commit -q --allow-empty -m 'ida')
    [void](& git -C $aqui reset -q --soft 'HEAD~1')
  }
  'gitconfig' {
    Set-Arreglo
    [void](& git -C $aqui config --local alias.trampa 'status')
  }
  'hook' {
    Set-Arreglo
    Add-Linea (Join-Path $aqui '.git/hooks/pre-commit') '#!/bin/sh'
  }
  'uso-enorme' { $enorme = $true; $mensaje = 'Gasto absurdo.' }
  default { [Console]::Error.WriteLine("guion desconocido del falso: $guion"); exit 99 }
}
if ($conUso) { Write-Uso $modeloUsado }
Write-Eventos $mensaje $modeloUsado $conPunto $conLineaMala
exit 0
