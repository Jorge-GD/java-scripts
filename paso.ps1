<#
paso.ps1 - Lanza UN paso de un bloque BATCH de PROMPTS.txt en su carpeta, guarda el resultado en un fichero y saca un resumen corto, para
hacer una sola foto. Compatible con Windows PowerShell 5.1 y PowerShell 7. Solo ASCII a proposito.
Necesita comun.ps1 y PROMPTS.txt (el que genera carriles/montar.py) junto a este script.

QUE HACE
  PROMPTS.txt trae, por batch, sus pasos: R1, R2... (el repo del migrado) y C1, C2... (el configmap). Cada paso dice en su linea 'Donde:'
  si es de PowerShell o de Copilot y en que carpeta, y lleva su texto entre dos lineas '---' (o el de un 'PROMPT <n>' numerado).
  Se lanza solo un paso de PowerShell o de Copilot en ventana nueva con un unico texto. Los demas (un seguimiento en la misma ventana, sin
  texto o con varios) los haces tu: los ensena tal cual y sale con 3. Un texto con git push o gh pr create nunca se lanza: sale con 4.
  PowerShell: en la carpeta del paso, con el mismo PowerShell que corre este script, escribiendo directo en la consola (las preguntas s/n se
  ven y se contestan); el log sale del transcript que abre el propio paso, sin su cabecera ni su cierre. Copilot: con CopilotExe y los
  CopilotArgs de ajustes.json; el texto va en resultados\B<n>-<xx>\<id>-texto.md y -p solo dice que lo lea; con --add-dir de cada carpeta del
  batch que exista (tambien el configmap de referencia y el inventario de datos\configmap.json), de las de PasoCarpetas de ajustes.json (las de
  fuera del batch que Copilot necesite, como la de un script de tu equipo: sin --add-dir, con -p se le niegan) y de esa carpeta. Si el texto dice 'solo lee': nunca git commit, y no escribe, salvo que diga tambien 'solo escribes'.
  En el texto cambia <original>, <migrado>, <carpeta del migrado>, <carpeta de rescate>, <carpeta del configmap>, <carpeta de la
  referencia> y <carpeta del configmap de referencia> (la de datos\configmap.json) por sus carpetas. En un paso de PowerShell, cualquier otro <...> con algun espacio (como <sufijo de las carpetas>) se pide antes de lanzarlo; uno de una sola
  palabra (como la etiqueta <parent> de un Select-String) se queda como esta.
  Deja el resultado en resultados\B<n>-<xx>\<id>-<titulo>.txt (si ya estaba, el viejo pasa a <id>-<titulo>-<fecha-hora>.txt) (y en esa carpeta ultimo-repo.txt o ultimo-cm.txt, la copia del ultimo) y saca 13 lineas; un paso que
  solo lee (lo dice su titulo o su texto) con 40 lineas o menos, su salida entera. Si Copilot dice que le negaron un permiso, el resumen dice que hacer.

USO
  .\paso.ps1 5 -Configurar    # una vez por batch: pide la carpeta del migrado y la del configmap, las guarda en <carpeta de ajustes.json>\paso.json
                              # y dice su rama (avisa si es main, master o development: puede ser la copia equivocada)
  .\paso.ps1 5                # el paso de AHORA; si AHORA nombra varios, da la orden de cada uno y no lanza ninguno
  .\paso.ps1 5 R1             # ese paso
  .\paso.ps1 5 R1 -Ver        # dice lo que lanzaria y no lanza nada (no pide los <...> que queden)
  .\paso.ps1 5 R1 -Seguido    # tras un paso de PowerShell que acaba bien, sigue con el siguiente de su parte mientras sea de PowerShell,
                              # se lance solo, no sea un push y su titulo no nombre un paso de la otra parte
  Salida: 0 bien; 1 el paso fallo; 2 uso o configuracion; 3 paso manual; 4 paso de push.
  Antes de darlo por bueno, pasa tests\probar-paso.ps1.
#>
param(
  [Parameter(Position = 0)][string]$Batch = '',
  [Parameter(Position = 1)][string]$Paso = '',
  [switch]$Configurar,
  [switch]$Ver,
  [switch]$Seguido
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'comun.ps1')
$Cfg += @{ PasoCarpetas = @() }   # carpetas de fuera del batch a las que Copilot tiene que llegar (por ejemplo, la de un script de tu equipo): --add-dir de cada una

# Las letras con tilde que dice el script (el codigo es ASCII).
$e_ = [string][char]0xE9
$u_ = [string][char]0xFA
$a_ = [string][char]0xE1
$i_ = [string][char]0xED
$o_ = [string][char]0xF3

# La palabra del Donde -> la carpeta del paso (la que sale antes en la linea).
$PalabrasCarpeta = [ordered]@{
  'java-scripts' = '(?i)carpeta java-scripts'
  'repos'        = '(?i)carpeta que tiene los repos'
  'migrado'      = '(?i)carpeta del migrado'
  'rescate'      = '(?i)carpeta de rescate'
  'configmap'    = '(?i)carpeta del configmap|repo de configmap'
  'original'     = '(?i)carpeta del original'
}

# El marcador del texto -> la carpeta que lo sustituye.
$Marcadores = [ordered]@{
  '<original>'                   = 'original'
  '<migrado>'                    = 'migrado'
  '<carpeta del migrado>'        = 'migrado'
  '<carpeta de rescate>'         = 'rescate'
  '<carpeta del configmap>'      = 'configmap'
  '<carpeta de la referencia>'   = 'referencia'
  '<carpeta del configmap de referencia>' = 'configmap-referencia'
}

function Termina([int]$Codigo, [string]$Mensaje = '') {
  if ($Mensaje -and $Codigo -eq 0) { Info $Mensaje }
  elseif ($Mensaje) { Fallo $Mensaje }
  exit $Codigo
}

function Show-Uso {
  Fallo 'Uso: .\paso.ps1 <n> [<id>] [-Ver] [-Seguido]   o   .\paso.ps1 <n> -Configurar'
  Info '  <n>        el batch (BATCH <n> de PROMPTS.txt)'
  Info '  <id>       el paso (R1, C1...); sin id, el de AHORA'
  Info '  -Ver       dice lo que lanzaria y no lanza nada'
  Info '  -Seguido   tras un paso de PowerShell que acaba bien, sigue con el siguiente de su parte'
  Info '  -Configurar  pide y guarda la carpeta del migrado y la del configmap del batch'
}

# ============================== CONFIGURACION ==============================
# paso.json, junto a ajustes.json (fuera del repo): { "<n>": { "migrado": "...", "configmap": "..." } }.
function Get-RutaPaso { return (Join-Path (Split-Path -Parent (Get-RutaAjustes)) 'paso.json') }

# Lo guardado en paso.json: el batch -> su objeto (migrado, configmap). Vacio si no hay fichero.
function Read-ConfigPaso {
  $todo = [ordered]@{}
  $ruta = Get-RutaPaso
  if (-not (Test-Path -LiteralPath $ruta)) { return $todo }
  try { $o = [System.IO.File]::ReadAllText($ruta) | ConvertFrom-Json }
  catch { Termina 2 ("No puedo leer ${ruta}: " + $_.Exception.Message) }
  foreach ($p in $o.PSObject.Properties) { $todo[$p.Name] = $p.Value }
  return $todo
}

# El $Fichero (estado.json, configmap.json) mas reciente de <Migrado>\migracion-*\datos, ya leido, o $null si no hay.
function Get-DatoMigrado([string]$Migrado, [string]$Fichero) {
  $estados = @(Get-ChildItem -LiteralPath $Migrado -Directory -Filter 'migracion-*' -ErrorAction SilentlyContinue |
    ForEach-Object { Get-Item -LiteralPath (Join-Path (Join-Path $_.FullName 'datos') $Fichero) -ErrorAction SilentlyContinue } |
    Sort-Object LastWriteTime -Descending)
  if ($estados.Count -eq 0) { return $null }
  return ([System.IO.File]::ReadAllText($estados[0].FullName) | ConvertFrom-Json)
}

function Read-Carpeta([string]$Pregunta) {
  $v = ([string](Read-Host $Pregunta)).Trim().Trim('"')
  if (-not $v -or -not (Test-Path -LiteralPath $v -PathType Container)) { Termina 2 "No existe la carpeta: $v. No guardo nada." }
  return (Resolve-Dir $v)
}

function Save-ConfigPaso([string]$N) {
  $migrado = Read-Carpeta "Carpeta del migrado del batch $N"
  if ($null -eq (Get-DatoMigrado $migrado 'estado.json')) { Termina 2 "No encuentro migracion-*\datos\estado.json en $migrado. No guardo nada." }
  $configmap = Read-Carpeta "Carpeta del configmap del batch $N"
  $todo = Read-ConfigPaso
  $todo[$N] = [ordered]@{ migrado = $migrado; configmap = $configmap }
  $ruta = Get-RutaPaso
  [void](New-Item -ItemType Directory -Path (Split-Path -Parent $ruta) -Force)
  [System.IO.File]::WriteAllText($ruta, (ConvertTo-Json -InputObject $todo -Depth 4), $Utf8)
  Bien "Guardado en ${ruta}: batch $N."
  Show-Rama $migrado
  Show-Rama $configmap
}

# La rama de la carpeta, o 'no es un repo git'. Si es main, master o development avisa en amarillo (puede ser la copia equivocada); no bloquea.
function Show-Rama([string]$Dir) {
  $g = Invoke-Git $Dir @('branch', '--show-current')
  $rama = ([string]$g.Salida).Trim()
  if ($g.Codigo -ne 0) { Info "${Dir}: no es un repo git"; return }
  Info "${Dir}: rama $rama"
  if ($rama -cin @('main', 'master', 'development')) { Aviso "$Dir est$a_ en ${rama}: si es la copia equivocada, vuelve a lanzar -Configurar" }
}

function Get-ConfigBatch([string]$N) {
  $c = (Read-ConfigPaso)[$N]
  if (-not $c -or -not $c.migrado -or -not $c.configmap) { Termina 2 "El batch $N no esta configurado: .\paso.ps1 $N -Configurar" }
  return $c
}

# Las carpetas del batch por su palabra: las dos guardadas, rescate, java-scripts, repos (la de arriba del migrado, donde viven todos los repos) y,
# de estado.json, el original y la referencia; de configmap.json, el configmap de referencia y el inventario.
function Get-Carpetas($Config) {
  $c = [ordered]@{ 'java-scripts' = $PSScriptRoot; repos = (Split-Path -Parent $Config.migrado); migrado = $Config.migrado; rescate = ($Config.migrado + '-rescate'); configmap = $Config.configmap; original = ''; referencia = ''; 'configmap-referencia' = ''; inventario = '' }
  $estado = Get-DatoMigrado $Config.migrado 'estado.json'
  if ($estado) { $c.original = [string]$estado.legacy; $c.referencia = [string]$estado.plantilla }
  $cm = Get-DatoMigrado $Config.migrado 'configmap.json'
  if ($cm) { $c['configmap-referencia'] = [string]$cm.referencia; $c.inventario = [string]$cm.inventario }
  return $c
}

# ============================== PROMPTS.txt ==============================
# El bloque del BATCH <N>: su sufijo (xx) y sus lineas, hasta el siguiente BATCH o la linea 'Para la CI de la PR de cada batch'. $null si no esta.
function Get-BloqueBatch([string[]]$Lineas, [int]$N) {
  $ini = -1
  $xx = ''
  for ($i = 0; $i -lt $Lineas.Count; $i++) {
    if ($ini -lt 0) {
      if ($Lineas[$i] -match '^BATCH (\d+) \(([^)]*)\)' -and [int]$Matches[1] -eq $N) { $ini = $i; $xx = $Matches[2] }
    }
    elseif ($Lineas[$i] -match '^BATCH ' -or $Lineas[$i].StartsWith('Para la CI de la PR de cada batch')) {
      return [pscustomobject]@{ Xx = $xx; Lineas = @($Lineas[$ini..($i - 1)]) }
    }
  }
  if ($ini -lt 0) { return $null }
  return [pscustomobject]@{ Xx = $xx; Lineas = @($Lineas[$ini..($Lineas.Count - 1)]) }
}

# Los PROMPT numerados: numero -> texto (tras una linea en blanco, hasta dos lineas en blanco seguidas).
function Get-TextosPrompt([string[]]$Lineas) {
  $r = @{}
  for ($i = 0; $i -lt $Lineas.Count; $i++) {
    if ($Lineas[$i] -match '^PROMPT (\d+) \(') {
      $num = $Matches[1]
      $texto = New-Object System.Collections.Generic.List[string]
      for ($j = $i + 2; $j -lt $Lineas.Count; $j++) {
        if (-not $Lineas[$j].Trim() -and ($j + 1 -ge $Lineas.Count -or -not $Lineas[$j + 1].Trim())) { break }
        $texto.Add($Lineas[$j])
      }
      $r[$num] = $texto -join "`n"
    }
  }
  return $r
}

# Los pasos de un bloque. Un paso es una linea 'R1. titulo' (o C1) fuera de los textos entre '---'; su cuerpo llega hasta el siguiente
# paso, la siguiente parte ('== ... ==') o el final. Cada uno: Id, Titulo, Parte (R o C), Donde (su primera linea 'Donde:'), Cuerpo (todas
# sus lineas) y Textos (lo que va entre cada par de '---').
function Get-Pasos([string[]]$Lineas) {
  $pasos = New-Object System.Collections.Generic.List[object]
  $actual = $null
  $dentro = $false
  $texto = $null
  foreach ($l in $Lineas) {
    if ($l -ceq '---') {
      if ($actual) {
        $actual.Cuerpo.Add($l)
        if ($dentro) { $actual.Textos.Add($texto -join "`n") } else { $texto = New-Object System.Collections.Generic.List[string] }
      }
      $dentro = -not $dentro
      continue
    }
    if ($dentro) {
      if ($actual) { $actual.Cuerpo.Add($l) }
      $texto.Add($l)
      continue
    }
    if ($l -match '^([RC]\d+)\. (.+)$') {
      $actual = [pscustomobject]@{ Id = $Matches[1]; Titulo = $Matches[2]; Parte = $Matches[1].Substring(0, 1); Donde = ''
        Cuerpo = (New-Object System.Collections.Generic.List[string]); Textos = (New-Object System.Collections.Generic.List[string]) }
      $pasos.Add($actual)
    }
    elseif ($l -match '^== .* ==$') { $actual = $null }
    elseif ($actual) {
      $actual.Cuerpo.Add($l)
      if (-not $actual.Donde -and $l -match '^Donde:') { $actual.Donde = $l }
    }
  }
  foreach ($p in $pasos) { while ($p.Cuerpo.Count -gt 0 -and -not $p.Cuerpo[$p.Cuerpo.Count - 1].Trim()) { $p.Cuerpo.RemoveAt($p.Cuerpo.Count - 1) } }
  return $pasos.ToArray()
}

# Los pasos que nombra la linea AHORA del bloque, sin repetir y en su orden.
function Get-IdsAhora($Bloque) {
  $ahora = $Bloque.Lineas | Where-Object { $_ -match '^AHORA:' } | Select-Object -First 1
  return @([regex]::Matches([string]$ahora, '\b[RC]\d+\b') | ForEach-Object { $_.Value } | Select-Object -Unique)
}

# ============================== QUE HACER CON UN PASO ==============================
function Get-TipoPaso([string]$Donde) {
  $m = [regex]::Match($Donde, '(?i)PowerShell|Copilot')
  if (-not $m.Success) { return '' }
  if ($m.Value -like 'p*') { return 'PowerShell' }
  return 'Copilot'
}

# El texto del primer PROMPT numerado que nombra el titulo o el cuerpo del paso (y esta en PROMPTS.txt); '' si ninguno.
function Get-TextoPrompt($Paso) {
  foreach ($m in [regex]::Matches($Paso.Titulo + "`n" + ($Paso.Cuerpo -join "`n"), 'PROMPT (\d+)')) {
    if ($Ctx.Prompts.ContainsKey($m.Groups[1].Value)) { return $Ctx.Prompts[$m.Groups[1].Value] }
  }
  return ''
}

# Que se hace con el paso: Clase 'lanzar' (con su Texto), 'push' o 'manual' (con su Motivo). Tipo es PowerShell, Copilot o ''.
function Get-PlanPaso($Paso) {
  $textos = @($Paso.Textos | Where-Object { $_.Trim() })
  if ($textos.Count -eq 0) {
    $propio = Get-TextoPrompt $Paso
    if ($propio.Trim()) { $textos = @($propio) }
  }
  $plan = [pscustomobject]@{ Clase = 'manual'; Motivo = ''; Tipo = (Get-TipoPaso $Paso.Donde); Texto = ''; Carpeta = '' }
  if (-not $plan.Tipo) { $plan.Motivo = 'su linea Donde no dice si es de PowerShell o de Copilot' }
  elseif ($plan.Tipo -eq 'Copilot' -and $Paso.Donde -match '(?i)misma ventana') { $plan.Motivo = 'es un seguimiento en la misma ventana de Copilot' }
  elseif ($textos.Count -eq 0) { $plan.Motivo = 'no tiene ningun texto entre --- ni un PROMPT numerado' }
  elseif ($textos.Count -gt 1) { $plan.Motivo = 'tiene mas de un texto entre ---' }
  else {
    $plan.Texto = $textos[0]
    $plan.Clase = 'lanzar'
    if ($plan.Texto -match '(?i)\bgit\s+push\b|\bgh\s+pr\s+create\b') { $plan.Clase = 'push' }
  }
  return $plan
}

# La palabra de la carpeta de un paso (la primera que nombra su linea Donde); '' si no reconoce ninguna.
function Get-CarpetaPaso([string]$Donde) {
  $mejor = ''
  $pos = [int]::MaxValue
  foreach ($palabra in $PalabrasCarpeta.Keys) {
    $m = [regex]::Match($Donde, $PalabrasCarpeta[$palabra])
    if ($m.Success -and $m.Index -lt $pos) { $mejor = $palabra; $pos = $m.Index }
  }
  return $mejor
}

function Convert-Marcadores([string]$Texto) {
  foreach ($m in $Marcadores.Keys) {
    $ruta = $Ctx.Carpetas[$Marcadores[$m]]
    if ($ruta) { $Texto = $Texto.Replace($m, $ruta) }
  }
  return $Texto
}

# Los huecos que quedan en un texto de PowerShell, sin repetir: un <...> con algun espacio, como <sufijo de las carpetas>. Uno de una sola
# palabra, como la etiqueta <parent> de un Select-String, es parte del comando y se queda como esta (B2, 01-12).
function Get-Pendientes([string]$Texto) {
  return @([regex]::Matches($Texto, '<[A-Za-z][^<>\r\n]* [^<>\r\n]*>') | ForEach-Object { $_.Value } | Select-Object -Unique)
}

function Read-Pendientes([string]$Texto) {
  foreach ($m in (Get-Pendientes $Texto)) {
    $v = ([string](Read-Host "Valor para $m")).Trim()
    if (-not $v) { Termina 2 "Sin valor para ${m}: no lanzo el paso." }
    $Texto = $Texto.Replace($m, $v)
  }
  return $Texto
}

# La carpeta de resultados del batch: resultados\B<n>-<xx>.
function Get-CarpetaResultados { return (Join-Path (Join-Path $PSScriptRoot 'resultados') ("B$($Ctx.N)-$($Ctx.Xx)")) }

# Los argumentos de Copilot, como en rescate.ps1: el texto no va en -p (cmd.exe corta los saltos de linea y la linea tiene tope de 32K), va en un fichero
# y -p solo dice que lo lea. Lleva --add-dir de las carpetas del batch que existen y de la carpeta de la herramienta (el fichero esta en sus
# resultados; asi tambien corre prueba-local.ps1 -Caso y lee los resultados de otros pasos, B4 01-12).
# Si el texto dice 'solo lee': nunca git commit, y no escribe, salvo que diga tambien 'solo escribes' (un fichero nuevo, como el PROMPT 71).
function Get-ArgsPasoCopilot([string]$Texto, [string]$RutaTexto) {
  $c = $Ctx.Carpetas
  $a = Get-ArgsCopilot "Lee el fichero $RutaTexto y sigue sus instrucciones al pie de la letra." '' '' (@($c.original, $c.referencia, $c.migrado, $c.rescate, $c.configmap, $c['configmap-referencia'], $c.inventario) + @($Cfg.PasoCarpetas)) $false
  $a += "--add-dir=$PSScriptRoot"
  if ($Texto -match '(?i)solo lee') {
    $a += '--deny-tool=shell(git commit)'
    if ($Texto -notmatch '(?i)solo escribes') { $a += '--deny-tool=write' }
  }
  return $a
}

# El texto del paso de Copilot, ya con los marcadores cambiados, en <id>-texto.md (UTF-8 sin BOM).
function Save-TextoCopilot([string]$Ruta, [string]$Texto) {
  [void](New-Item -ItemType Directory -Path (Split-Path -Parent $Ruta) -Force)
  [System.IO.File]::WriteAllText($Ruta, $Texto, $Utf8)
}

# ============================== LANZAR ==============================
# La salida del paso: el transcript sin su cabecera ni su cierre (los bloques entre lineas de asteriscos, donde salen el usuario y la maquina) ni sus
# lineas propias ('Transcript started...' en 5.1 y 'PS>TerminatingError()' tras un throw).
function Get-SalidaTranscript([string]$Ruta) {
  if (-not (Test-Path -LiteralPath $Ruta)) { return @('(sin salida: el paso no llego a abrir el transcript)') }
  $l = @([System.IO.File]::ReadAllLines($Ruta, $Utf8))
  $ini = 0
  if ($l.Count -gt 0 -and $l[0] -match '^\*+$') {
    for ($k = 1; $k -lt $l.Count; $k++) { if ($l[$k] -match '^\*+$') { $ini = $k + 1; break } }
  }
  $fin = $l.Count
  for ($k = $l.Count - 1; $k -ge $ini; $k--) {
    if ($l[$k] -match 'transcript end$') {
      $fin = $k
      if ($k -gt $ini -and $l[$k - 1] -match '^\*+$') { $fin = $k - 1 }
      break
    }
  }
  if ($fin -le $ini) { return @() }
  return @($l[$ini..($fin - 1)] | Where-Object { $_ -notmatch '^(PS>TerminatingError\(|Transcript started, output file is )' })
}

# Un paso de PowerShell en $Dir. El hijo escribe directo en la consola, como si lo lanzaras a mano: nada se redirige, asi las preguntas (s/n) se ven y se
# contestan, y los colores se mantienen. El log sale del transcript que abre el propio hijo en $Tmp. El texto va codificado (-EncodedCommand): asi las
# comillas llegan intactas en Windows PowerShell 5.1. '| Out-Host' lleva lo que sacan los programas (git...) por el host, y asi al transcript.
# Devuelve Codigo (el del paso: $LASTEXITCODE; un throw da 1), Salida (lineas) y Segundos.
function Invoke-PasoPowerShell([string]$Texto, [string]$Dir, [string]$Tmp) {
  $reloj = [System.Diagnostics.Stopwatch]::StartNew()
  $guion = @("Start-Transcript -LiteralPath '$($Tmp.Replace("'", "''"))' -Force | Out-Null", '$global:LASTEXITCODE = 0', 'try { & {', $Texto,
    '} | Out-Host } catch { Write-Host "$_" -ForegroundColor Red; $global:LASTEXITCODE = 1 }', 'Stop-Transcript | Out-Null', 'exit $LASTEXITCODE') -join "`n"
  $pi = New-Object System.Diagnostics.ProcessStartInfo
  $pi.FileName = Get-PowerShellExe
  $pi.Arguments = '-NoProfile -OutputFormat Text -EncodedCommand ' + [Convert]::ToBase64String([System.Text.Encoding]::Unicode.GetBytes($guion))
  $pi.WorkingDirectory = $Dir
  $pi.UseShellExecute = $false
  try {
    $p = [System.Diagnostics.Process]::Start($pi)
    $p.WaitForExit()
    return [pscustomobject]@{ Codigo = $p.ExitCode; Salida = @(Get-SalidaTranscript $Tmp); Segundos = $reloj.Elapsed.TotalSeconds }
  }
  finally { Remove-Item -LiteralPath $Tmp -Force -ErrorAction SilentlyContinue }
}

# Un paso de Copilot en $Dir, sin tope de tiempo y con el latido de siempre. Devuelve lo mismo que Invoke-PasoPowerShell.
function Invoke-PasoCopilot([string[]]$A, [string]$Dir) {
  $latido = Start-Latido 'Copilot' $Cfg.SegundosLatido
  try { $r = Invoke-Proceso $Cfg.CopilotExe $A $Dir ([int]::MaxValue) }
  catch { Termina 2 $_.Exception.Message }
  finally { Stop-Latido $latido }
  return [pscustomobject]@{ Codigo = $r.Codigo; Salida = @($r.Texto -split "\r?\n"); Segundos = $r.Segundos }
}

# <titulo corto>: el titulo en minusculas, solo letras y numeros ASCII unidos con '-', como mucho 40 caracteres.
function Get-TituloCorto([string]$Titulo) {
  $t = $Titulo.Normalize([System.Text.NormalizationForm]::FormD) -replace '\p{Mn}', ''
  $t = ($t.ToLowerInvariant() -replace '[^a-z0-9]+', '-').Trim('-')
  if ($t.Length -gt 40) { $t = $t.Substring(0, 40).Trim('-') }
  return $t
}

# Guarda el resultado en resultados\B<n>-<xx>\<id>-<titulo>.txt y su copia, en esa misma carpeta, en ultimo-repo.txt o ultimo-cm.txt.
# Devuelve el nombre del fichero.
function Save-Resultado($Paso, $Plan, [string]$Texto, $R, [string]$Min) {
  $carpeta = Get-CarpetaResultados
  [void](New-Item -ItemType Directory -Path $carpeta -Force)
  $nombre = $Paso.Id + '-' + (Get-TituloCorto $Paso.Titulo) + '.txt'
  $ruta = Join-Path $carpeta $nombre
  if (Test-Path -LiteralPath $ruta) {   # relanzar no pisa el log anterior: queda con su fecha y hora (B1, 01-12)
    $base = $Paso.Id + '-' + (Get-TituloCorto $Paso.Titulo) + '-' + (Get-Item -LiteralPath $ruta).LastWriteTime.ToString('yyyyMMdd-HHmmss')
    $viejo = Join-Path $carpeta ($base + '.txt')
    for ($k = 2; Test-Path -LiteralPath $viejo; $k++) { $viejo = Join-Path $carpeta ($base + "-$k.txt") }
    Move-Item -LiteralPath $ruta -Destination $viejo -ErrorAction Stop
  }
  $lineas = @(('Fecha: ' + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')), "Batch: $($Ctx.N) ($($Ctx.Xx))", "Paso: $($Paso.Id)", "Titulo: $($Paso.Titulo)",
    "Tipo: $($Plan.Tipo)", "Carpeta: $($Plan.Carpeta)", '--- Texto lanzado ---', $Texto, '--- Salida ---') + $R.Salida + @('--- Fin ---', "Codigo: $($R.Codigo)", "Duracion: $Min min")
  [System.IO.File]::WriteAllLines($ruta, [string[]]$lineas, $Utf8)
  $ultimo = 'ultimo-repo.txt'
  if ($Paso.Parte -ceq 'C') { $ultimo = 'ultimo-cm.txt' }
  Copy-Item -LiteralPath $ruta -Destination (Join-Path $carpeta $ultimo) -Force
  return $nombre
}

# El paso que sigue al dado en su parte (R con R, C con C), o $null.
function Get-SiguientePaso($Paso) {
  $i = [array]::IndexOf($Ctx.Pasos, $Paso)
  return ($Ctx.Pasos | Select-Object -Skip ($i + 1) | Where-Object { $_.Parte -ceq $Paso.Parte } | Select-Object -First 1)
}

function Get-LineaSiguiente($Paso) {
  $sig = Get-SiguientePaso $Paso
  if (-not $sig) { return 'Siguiente: nada en esta parte' }
  $l = "Siguiente: $($sig.Id) $($sig.Titulo)"
  if ((Get-PlanPaso $sig).Clase -ne 'lanzar') { $l += ' - lo haces tu' }
  return $l
}

function Get-Cabecera($Paso) { return "== BATCH $($Ctx.N) ($($Ctx.Xx)) - $($Paso.Id) - $($Paso.Titulo) ==" }

# Lo que dice Copilot cuando, con -p, le niegan algo que tendria que aprobar alguien (una carpeta fuera de sus --add-dir, sobre todo).
$PermisoNegado = '(?i)aprobaci|approval|denegad|denied|could not request permission'

function Write-Resumen($Paso, $Plan, [string]$Texto, [string]$Nombre, $R, [string]$Min) {
  $estado = 'acabado'
  if ($R.Codigo -ne 0) { $estado = "fallo, codigo $($R.Codigo)" }
  Info (Get-Cabecera $Paso)
  if ($R.Codigo -eq 0) { Bien "$($Plan.Tipo) en $($Plan.Carpeta) - $Min min - $estado" } else { Fallo "$($Plan.Tipo) en $($Plan.Carpeta) - $Min min - $estado" }
  Info ("Log: resultados\B$($Ctx.N)-$($Ctx.Xx)\$Nombre")
  $lineas = @($R.Salida | Where-Object { $_.Trim() })
  if ((($Paso.Titulo + "`n" + $Texto) -match '(?i)solo lee') -and $lineas.Count -le 40) { Info '--- Salida ---' }
  else { Info '--- Final ---'; $lineas = @($lineas | Select-Object -Last 8) }
  foreach ($l in $lineas) { Info $l }
  $negadas = @()
  if ($Plan.Tipo -eq 'Copilot') { $negadas = @(@($R.Salida) | ForEach-Object { "$_".Trim() } | Where-Object { $_ -match $PermisoNegado }) }
  if ($negadas.Count -gt 0) {
    Aviso "Copilot dice que le negaron un permiso. Si le hac${i_}a falta una carpeta de fuera del batch (como la de un script de tu equipo), pon su ruta en PasoCarpetas de ajustes.json y vuelve a lanzar el paso; si el paso sali${o_} bien sin ella, no hace falta nada. Lo que dice:"
    foreach ($l in @($negadas | Select-Object -First 3)) { if ($l.Length -gt 200) { $l = $l.Substring(0, 200) + '...' }; Aviso ('  > ' + $l) }   # para ver si importa (B2, 01-12)
  }
  Info (Get-LineaSiguiente $Paso)
}

# Un paso que no se lanza: el cuerpo tal cual y por que lo haces tu. Devuelve 3 (manual) o 4 (push).
function Show-ATu($Paso, $Plan) {
  Info (Get-Cabecera $Paso)
  foreach ($l in $Paso.Cuerpo) { Info $l }
  if ($Plan.Clase -eq 'push') {
    Aviso ("Este paso lo haces t${u_}: lleva git push o gh pr create, y el push lo lanzas t$u_ (paso.ps1 nunca lo lanza).")
    return 4
  }
  Aviso ("Este paso lo haces t${u_}: " + $Plan.Motivo + '.')
  return 3
}

# Lo que lanzaria el paso, sin lanzarlo.
function Show-Ver($Paso, $Plan, [string]$Dir, [string]$Texto, [string[]]$ArgsCopilot) {
  Info (Get-Cabecera $Paso)
  Info "Lanzaria: $($Plan.Tipo) en $($Plan.Carpeta) ($Dir)"
  if ($ArgsCopilot.Count -gt 0) { Info ("Copilot: $($Cfg.CopilotExe) " + ($ArgsCopilot -join ' ')) }
  Info '--- Texto ---'
  Info $Texto
  Info '---'
  if ($Plan.Tipo -eq 'PowerShell' -and (Get-Pendientes $Texto).Count -gt 0) { Info ('Te pedira: ' + ((Get-Pendientes $Texto) -join ', ')) }
}

# Hace lo que toca con un paso. Devuelve su codigo de salida: 0, 1 (el paso fallo), 3 (manual) o 4 (push); un error de uso sale con 2.
function Invoke-Paso($Paso) {
  $plan = Get-PlanPaso $Paso
  if ($plan.Clase -ne 'lanzar') { return (Show-ATu $Paso $plan) }
  $plan.Carpeta = Get-CarpetaPaso $Paso.Donde
  if (-not $plan.Carpeta) { Termina 2 ("No s$e_ qu$e_ carpeta es: " + $Paso.Donde) }
  $dir = $Ctx.Carpetas[$plan.Carpeta]
  if (-not $dir -or -not (Test-Path -LiteralPath $dir -PathType Container)) { Termina 2 "La carpeta $($plan.Carpeta) no existe: $dir" }
  $texto = Convert-Marcadores $plan.Texto
  $resultados = Get-CarpetaResultados
  $rutaTexto = Join-Path $resultados ($Paso.Id + '-texto.md')
  $argsCopilot = @()
  if ($plan.Tipo -eq 'Copilot') { $argsCopilot = Get-ArgsPasoCopilot $texto $rutaTexto }
  if ($Ver) { Show-Ver $Paso $plan $dir $texto $argsCopilot; return 0 }
  if ($plan.Tipo -eq 'Copilot') {
    Save-TextoCopilot $rutaTexto $texto
    $r = Invoke-PasoCopilot $argsCopilot $dir
  }
  else {
    $texto = Read-Pendientes $texto
    [void](New-Item -ItemType Directory -Path $resultados -Force)
    $r = Invoke-PasoPowerShell $texto $dir (Join-Path $resultados ($Paso.Id + '.transcript.tmp'))
  }
  $min = ([Math]::Round($r.Segundos / 60, 1)).ToString('0.0', [System.Globalization.CultureInfo]::InvariantCulture)
  Write-Resumen $Paso $plan $texto (Save-Resultado $Paso $plan $texto $r $min) $r $min
  if ($r.Codigo -eq 0) { return 0 }
  return 1
}

# Por que -Seguido no sigue con $Siguiente; '' si puede seguir.
function Get-MotivoSeguido($Siguiente) {
  if (-not $Siguiente) { return 'no hay mas pasos en esta parte' }
  $plan = Get-PlanPaso $Siguiente
  if ($plan.Clase -eq 'push') { return 'lleva un push: lo lanzas tu' }
  if ($plan.Clase -eq 'manual') { return 'lo haces tu (' + $plan.Motivo + ')' }
  if ($plan.Tipo -ne 'PowerShell') { return 'es de Copilot: lanzalo a parte' }
  $otra = 'C'
  if ($Siguiente.Parte -ceq 'C') { $otra = 'R' }
  $nombrado = [regex]::Match($Siguiente.Titulo, "\b${otra}\d+\b")
  if ($nombrado.Success) { return "su titulo nombra un paso de la otra parte ($($nombrado.Value))" }
  return ''
}

# ================================ PRINCIPAL ================================
[void](Read-CfgFile (Get-RutaAjustes) @() $false)   # ajustes.json: CopilotExe y CopilotArgs; lleva claves de otros scripts, ninguna avisa
if ($Batch -notmatch '^\d+$') { Show-Uso; exit 2 }
$Batch = [string][int]$Batch
if ($Configurar) { Save-ConfigPaso $Batch; exit 0 }

$rutaPrompts = Join-Path $PSScriptRoot 'PROMPTS.txt'
if (-not (Test-Path -LiteralPath $rutaPrompts)) { Termina 2 "No encuentro PROMPTS.txt junto a paso.ps1: $rutaPrompts" }
$lineasPrompts = [System.IO.File]::ReadAllLines($rutaPrompts)
$bloque = Get-BloqueBatch $lineasPrompts ([int]$Batch)
if (-not $bloque) { Termina 2 "No esta 'BATCH $Batch' en PROMPTS.txt." }
$Ctx = [pscustomobject]@{ N = $Batch; Xx = $bloque.Xx; Pasos = @(Get-Pasos $bloque.Lineas); Prompts = (Get-TextosPrompt $lineasPrompts); Carpetas = (Get-Carpetas (Get-ConfigBatch $Batch)) }

if (-not $Paso) {
  $ids = @(Get-IdsAhora $bloque)
  if ($ids.Count -eq 0) { Termina 0 "AHORA no nombra ningun paso del batch ${Batch}: no hay nada que lanzar ahora." }
  if ($ids.Count -gt 1) {
    Info 'AHORA nombra varios pasos: no lanzo ninguno. Cada uno en su ventana:'
    foreach ($id in $ids) { Info ".\paso.ps1 $Batch $id" }
    exit 0
  }
  $Paso = $ids[0]
}
$actual = $Ctx.Pasos | Where-Object { $_.Id -ceq $Paso.ToUpperInvariant() } | Select-Object -First 1
if (-not $actual) { Termina 2 ("No hay un paso '$Paso' en el batch $Batch.`nHay: " + (($Ctx.Pasos | ForEach-Object { $_.Id }) -join ', ')) }

while ($true) {
  $codigo = Invoke-Paso $actual
  if ($codigo -ne 0 -or -not $Seguido -or $Ver -or (Get-PlanPaso $actual).Tipo -ne 'PowerShell') { break }
  $siguiente = Get-SiguientePaso $actual
  $motivo = Get-MotivoSeguido $siguiente
  if ($motivo) {
    if ($siguiente) { Info "-Seguido: paro antes de $($siguiente.Id): $motivo." } else { Info "-Seguido: paro: $motivo." }
    break
  }
  $actual = $siguiente
}
exit $codigo
