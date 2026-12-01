<#
probar-paso.ps1 - Banco de pruebas de paso.ps1 (lanzar un paso de un bloque BATCH de PROMPTS.txt).
No necesita Copilot, Maven ni Java y no los llama nunca: usa el Copilot de mentira tests/falsos/paso-copilot.ps1, que apunta sus argumentos
y su carpeta de trabajo, y un PROMPTS.txt de juguete con cuatro batch (4, 5, 6 y 7) en el formato que genera carriles/montar.py. Las carpetas
(migrado, rescate, original, referencia, configmap) son de juguete, con datos inventados.
Vale para Windows PowerShell 5.1 y para PowerShell 7. Solo ASCII a proposito. Solo hace falta git (para los repos de -Configurar y un paso nativo).

  .\tests\probar-paso.ps1                          # todas las pruebas
  .\tests\probar-paso.ps1 -Solo seguido            # las que llevan 'seguido' en el nombre
  .\tests\probar-paso.ps1 -Dir D:\tmp\x -Conservar # deja las carpetas de juguete para mirarlas
  .\tests\probar-paso.ps1 -Script C:\otra\paso.ps1

Cada escenario es una carpeta con una copia de paso.ps1, comun.ps1 y el PROMPTS.txt de juguete en java-scripts\, las carpetas del batch
al lado y una carpeta home\ (RESCATE_HOME) con ajustes.json (CopilotExe = el falso) y paso.json.
Sale con 0 si todo pasa y con 1 si algo falla.
#>
param(
  [string]$Dir = '',
  [string]$Script = '',
  [string]$Solo = '',
  [switch]$Conservar
)
$ErrorActionPreference = 'Stop'
$aqui = Split-Path -Parent $MyInvocation.MyCommand.Path
$raizRepo = Split-Path -Parent $aqui
if (-not $Script) { $Script = Join-Path $raizRepo 'paso.ps1' }
$origen = Split-Path -Parent $Script
$falso = Join-Path (Join-Path $aqui 'falsos') 'paso-copilot.ps1'
. (Join-Path $aqui 'comun-banco.ps1')
# Las letras con tilde que dice paso.ps1 (el codigo es ASCII): u, a y e.
$u_ = [string][char]0xFA
$a_ = [string][char]0xE1
$e_ = [string][char]0xE9

# ============================== PROMPTS.txt DE JUGUETE ==============================
# Batch 4: la salida de un paso de PowerShell (transcript, codigos, preguntas) y la carpeta que tiene los repos. Batch 5: los pasos de cada
# regla. Batch 6: la cadena de -Seguido. Batch 7: AHORA sin pasos, -Configurar y el final del bloque
# (despues de la linea 'Para la CI...' hay un R99 que no es del batch).
$Prompts = @'
PROMPT 56 (antes del push; abre Copilot en la carpeta del migrado; solo lee)

Solo lees el repo de <migrado> y dices la rama. Valor sin cambiar: <batch>.
Segunda linea del 56.


PROMPT 71 (guia; abre Copilot en la carpeta del original)

Solo lee el codigo y la referencia en <carpeta de la referencia>; el original esta en <original>. Solo escribes un fichero nuevo: la guia.


BATCH 4 (ef)
AHORA: R1.
Hecho: nada.

== REPO DEL MIGRADO ==
R1. Host y nativo.
Donde: PowerShell, en la carpeta java-scripts.
---
Write-Host 'linea-host'
git --version
---

R2. Un script que sale con 3.
Donde: PowerShell, en la carpeta java-scripts.
---
.\salir3.ps1
---

R3. Un throw.
Donde: PowerShell, en la carpeta java-scripts.
---
throw 'boom'
---

R4. Una pregunta.
Donde: PowerShell, en la carpeta java-scripts.
---
$cuantos = Read-Host 'Cuantos'
Write-Output ('respuesta=' + $cuantos)
---

R5. El padre del migrado.
Donde: PowerShell, en la carpeta que tiene los repos.
---
Write-Output ('cwd=' + (Get-Location).Path)
---

R6. Lo que no cupo en la foto (solo lee).
Donde: PowerShell, en la carpeta java-scripts.
---
1..20 | ForEach-Object { "dato $_" }
---

R7. Mucho que leer (solo lee).
Donde: PowerShell, en la carpeta java-scripts.
---
1..45 | ForEach-Object { "fila $_" }
---

BATCH 5 (le)
AHORA: R1 y, a la vez, C1.
Hecho: cosas que no son pasos.

== REPO DEL MIGRADO ==
R1. La prueba completa.
Donde: PowerShell, en la carpeta java-scripts.
---
Write-Output ('cwd=' + (Get-Location).Path)
Write-Output 'original=<original> migrado=<migrado> carpeta=<carpeta del migrado>'
1..12 | ForEach-Object { 'salida ' + $_ }
---
Mientras corre: nada de Copilot ni de git.
Al acabar: la foto del final.

R2. El cierre (despues de R1 y de C1).
Donde: PowerShell, en la carpeta java-scripts.
---
Write-Output 'sufijo=<sufijo de las carpetas>'
Write-Output 'xml=<parent></parent>'
---
Al acabar: la foto del final.

R3. El PROMPT 56 (arriba; solo lee).
Donde: Copilot, ventana NUEVA, en la carpeta del migrado.
Al acabar: la foto. Si sale limpio, R4.

R4. Seguimiento con marcadores.
Donde: Copilot, ventana NUEVA, en la carpeta de rescate.
---
Mira <carpeta de rescate> y <carpeta del configmap> contra <carpeta de la referencia> y <carpeta del configmap de referencia>; el original es <original> y el migrado <migrado> o <carpeta del migrado>. Deja <batch> como esta.
C9. dentro del texto, no es un paso
---
Al acabar: la foto.

R5. La guia.
Donde: Copilot, ventana NUEVA, en la carpeta del original.
Al acabar: lo que dice el PROMPT 71, en una foto.

R6. Seguimiento.
Donde: Copilot, la MISMA ventana de R4, en la carpeta de rescate.
---
Texto de seguimiento.
---
Al acabar: la foto.

R7. Mirar a mano.
Donde: PowerShell, en la carpeta java-scripts.
Abre el panel y mira la tabla.

R8. Dos textos.
Donde: PowerShell, en la carpeta del migrado.
---
Write-Output 'primero'
---
Si algo falla, para. Si no:
---
Write-Output 'segundo'
---
Al acabar: la foto.

R9. El push del migrado.
Donde: PowerShell, en la carpeta del migrado.
---
git push -u origin HEAD
gh pr create --base development --fill
---
Al acabar: el texto de la PR.

R10. En una carpeta rara.
Donde: PowerShell, en la carpeta de nadie.
---
Write-Output 'no deberia lanzarse'
---
Al acabar: la foto.

R11. Mirar el configmap.
Donde: Copilot, ventana NUEVA, en la carpeta del repo de configmap nuevo.
---
Lee el configmap.
---
Al acabar: la foto.

R12. Quitar el sufijo de las carpetas (al final: despues de R6 y de C2).
Donde: PowerShell, en la carpeta java-scripts.
---
Write-Output 'doce'
---
Al acabar: la foto.

== CONFIGMAP ==
C1. Rutas (antes de R2).
Donde: PowerShell, en la carpeta del configmap.
---
Write-Output ('cm=' + (Get-Location).Path)
---
Al acabar: la foto.

C2. El push (despues de R1).
Donde: PowerShell, en la carpeta del configmap.
---
Write-Output 'c2'
---
Al acabar: la foto.

BATCH 6 (ab)
AHORA: R4.
Hecho: nada.

== REPO DEL MIGRADO ==
R1. Uno.
Donde: PowerShell, en la carpeta java-scripts.
---
Write-Output 'uno'
---

R2. Dos.
Donde: PowerShell, en la carpeta java-scripts.
---
Write-Output 'dos'
---

R3. Tres (despues de C1).
Donde: PowerShell, en la carpeta java-scripts.
---
Write-Output 'tres'
---

R4. Cuatro.
Donde: PowerShell, en la carpeta java-scripts.
---
Write-Output 'cuatro'
---

R5. Cinco con Copilot.
Donde: Copilot, ventana NUEVA, en la carpeta del migrado.
---
Texto de R5.
---

R6. Seis.
Donde: PowerShell, en la carpeta java-scripts.
---
Write-Output 'seis'
---

R7. Siete a mano.
Donde: PowerShell, en la carpeta java-scripts.
---
Write-Output 'siete-a'
---
y despues:
---
Write-Output 'siete-b'
---

R8. Ocho.
Donde: PowerShell, en la carpeta java-scripts.
---
Write-Output 'ocho'
---

R9. Nueve, el push.
Donde: PowerShell, en la carpeta del migrado.
---
git push
---

R10. Diez falla.
Donde: PowerShell, en la carpeta java-scripts.
---
Write-Output 'falla'
exit 7
---

R11. Once.
Donde: PowerShell, en la carpeta java-scripts.
---
Write-Output 'once'
---

R12. Doce, el ultimo.
Donde: PowerShell, en la carpeta java-scripts.
---
Write-Output 'doce'
---

== CONFIGMAP ==
C1. Uno del configmap.
Donde: PowerShell, en la carpeta del configmap.
---
Write-Output 'c-uno'
---

C2. Dos del configmap (despues de R1).
Donde: PowerShell, en la carpeta del configmap.
---
Write-Output 'c-dos'
---

BATCH 7 (cd)
AHORA: nada por ahora, espera.

== REPO DEL MIGRADO ==
R1. Unico.
Donde: PowerShell, en la carpeta java-scripts.
---
Write-Output 'unico'
---

Para la CI de la PR de cada batch (la misma en todos): mira el parent del pom.
R99. Esto ya no es del batch 7.
Donde: PowerShell, en la carpeta java-scripts.
---
Write-Output 'fuera'
---
'@

# ============================== UTILIDADES ==============================
# Un escenario: <Raiz>\java-scripts (copia de paso.ps1, comun.ps1 y PROMPTS.txt), las carpetas del batch al lado y home\ (RESCATE_HOME).
function Nuevo-Escenario([string]$Nombre, [bool]$ConConfig = $true) {
  $raiz = Join-Path $Dir $Nombre
  $sc = Join-Path $raiz 'java-scripts'
  [void](New-Item -ItemType Directory -Path $sc -Force)
  Copy-Item -LiteralPath (Join-Path $origen 'comun.ps1') -Destination (Join-Path $sc 'comun.ps1')
  if (Test-Path -LiteralPath $Script) { Copy-Item -LiteralPath $Script -Destination (Join-Path $sc 'paso.ps1') }
  Escribe $sc 'PROMPTS.txt' $Prompts
  Escribe $sc 'salir3.ps1' "exit 3`n"
  $e = [pscustomobject]@{
    Raiz = $raiz; Scripts = $sc; Home = (Join-Path $raiz 'home'); Llamadas = (Join-Path $raiz 'llamadas.jsonl')
    Migrado = (Join-Path $raiz 'b5-le'); Rescate = (Join-Path $raiz 'b5-le-rescate'); Original = (Join-Path $raiz 'original-le')
    Referencia = (Join-Path $raiz 'referencia-le'); Configmap = (Join-Path $raiz 'cm-le'); RefCm = (Join-Path $raiz 'cm-referencia')
    Inventario = (Join-Path $raiz 'inventario-le')
  }
  foreach ($c in @($e.Migrado, $e.Rescate, $e.Original, $e.Referencia, $e.Configmap, $e.RefCm, $e.Inventario, $e.Home)) { [void](New-Item -ItemType Directory -Path $c -Force) }
  Escribe-Estado $e.Migrado 'le' $e
  Escribe $e.Home 'ajustes.json' (ConvertTo-Json -InputObject ([ordered]@{ CopilotExe = $falso }))
  if ($ConConfig) {
    $o = [ordered]@{}
    foreach ($n in @('4', '5', '6', '7')) { $o[$n] = [ordered]@{ migrado = $e.Migrado; configmap = $e.Configmap } }
    Escribe $e.Home 'paso.json' (ConvertTo-Json -InputObject $o)
  }
  return $e
}

# <Migrado>\migracion-<batch>\datos\estado.json con lo que lee paso.ps1: el original (legacy) y la referencia (plantilla).
function Escribe-Estado([string]$Migrado, [string]$Batch, $E) {
  Escribe $Migrado ("migracion-$Batch/datos/estado.json") (ConvertTo-Json -InputObject ([ordered]@{ version = 1; batch = $Batch; legacy = $E.Original; plantilla = $E.Referencia }))
  Escribe $Migrado ("migracion-$Batch/datos/configmap.json") (ConvertTo-Json -InputObject ([ordered]@{ version = 1; destino = $E.Configmap; referencia = $E.RefCm; inventario = $E.Inventario }))
}

# Lanza paso.ps1 del escenario con su RESCATE_HOME y su fichero de llamadas del Copilot falso.
function Paso($E, [string[]]$A, [string[]]$Entrada = @('')) {
  $env:RESCATE_HOME = $E.Home
  $env:PASO_LLAMADAS = $E.Llamadas
  try { return (Lanzar (Join-Path $E.Scripts 'paso.ps1') $A '' $Entrada) }
  finally { $env:RESCATE_HOME = ''; $env:PASO_LLAMADAS = '' }
}

# Las llamadas que ha recibido el Copilot falso: objetos con cwd y args.
function Llamadas($E) {
  if (-not (Test-Path -LiteralPath $E.Llamadas)) { return @() }
  return @([System.IO.File]::ReadAllLines($E.Llamadas) | Where-Object { $_ } | ForEach-Object { $_ | ConvertFrom-Json })
}

# El texto que se le dio a Copilot en el fichero <id>-texto.md de los resultados del batch 5 (sin los retornos de carro).
function Texto-Copilot($E, [string]$Id) { return ((Lee $E.Scripts "resultados/B5-le/$Id-texto.md") -replace "`r", '') }

function Existe($E, [string]$Rel) { return (Test-Path -LiteralPath (Get-Ruta $E.Scripts $Rel)) }

# El resumen: desde la ultima linea '== BATCH ...' hasta el final.
function Resumen([string]$Salida) {
  $l = @($Salida -split "\r?\n")
  $i = -1
  for ($k = 0; $k -lt $l.Count; $k++) { if ($l[$k] -match '^== BATCH ') { $i = $k } }
  if ($i -lt 0) { return @() }
  return @($l[$i..($l.Count - 1)])
}

# La linea 'Siguiente: ...' del ultimo resumen.
function Siguiente([string]$Salida) { return (@(Resumen $Salida) | Where-Object { $_ -like 'Siguiente:*' } | Select-Object -Last 1) }

function Tiene-Linea([string]$Salida, [string]$Linea) { return (@($Salida -split "\r?\n") -ccontains $Linea) }

# ================================ PRUEBAS ================================
$Pruebas = [ordered]@{}

$Pruebas['lectura: los pasos de un bloque (sin los textos, ni lo de despues de la CI)'] = {
  $e = Nuevo-Escenario 'lee'
  $r = Paso $e @('5', 'R99')
  Igual 'un id que no esta: sale con 2' 2 $r.Codigo
  Comprueba 'dice el id y el batch' ($r.Salida -match 'R99' -and $r.Salida -match 'batch 5') (Cola $r.Salida)
  Igual 'los ids del batch 5, por su orden: sin C9 (esta dentro de un texto) ni nada de otro batch' 'Hay: R1, R2, R3, R4, R5, R6, R7, R8, R9, R10, R11, R12, C1, C2' (@($r.Salida -split "\r?\n") | Where-Object { $_ -like 'Hay: *' } | Select-Object -First 1)
  $r6 = Paso $e @('6', 'R99')
  Igual 'los ids del batch 6' 'Hay: R1, R2, R3, R4, R5, R6, R7, R8, R9, R10, R11, R12, C1, C2' (@($r6.Salida -split "\r?\n") | Where-Object { $_ -like 'Hay: *' } | Select-Object -First 1)
  $r7 = Paso $e @('7', 'R99')
  Igual 'el bloque acaba en la linea Para la CI...: el R99 de despues no es del batch 7' 'Hay: R1' (@($r7.Salida -split "\r?\n") | Where-Object { $_ -like 'Hay: *' } | Select-Object -First 1)
  Igual 'un id que no esta no lanza nada' $false (Existe $e 'resultados')
}

$Pruebas['AHORA: con varios no lanza nada y da una orden por paso'] = {
  $e = Nuevo-Escenario 'ahora-varios'
  $r = Paso $e @('5')
  Igual 'sale con 0' 0 $r.Codigo
  Comprueba 'una linea para R1 y otra para C1, en su orden' ($r.Salida -match '(?s)\.\\paso\.ps1 5 R1\b.*\.\\paso\.ps1 5 C1\b') (Cola $r.Salida)
  Comprueba 'dice que cada uno va en su ventana' ($r.Salida -match 'cada uno en su ventana') (Cola $r.Salida)
  Comprueba 'no lanza ninguno: sin ficheros de resultados ni llamadas a Copilot' (-not (Existe $e 'resultados') -and (Llamadas $e).Count -eq 0) (Cola $r.Salida)
}

$Pruebas['AHORA: con uno lo lanza; con ninguno lo dice y sale con 0'] = {
  $e = Nuevo-Escenario 'ahora-uno'
  $r = Paso $e @('6')
  Igual 'sale con 0' 0 $r.Codigo
  Comprueba 'lanza R4 (su salida y su resumen)' ((Tiene-Linea $r.Salida 'cuatro') -and (Resumen $r.Salida)[0] -ceq '== BATCH 6 (ab) - R4 - Cuatro. ==') (Cola $r.Salida)
  $r7 = Paso $e @('7')
  Igual 'sin pasos en AHORA: sale con 0' 0 $r7.Codigo
  Comprueba 'dice que AHORA no nombra ningun paso' ($r7.Salida -match 'no nombra ningun paso') (Cola $r7.Salida)
  Comprueba 'y no lanza nada' (-not (Tiene-Linea $r7.Salida 'unico') -and -not (Existe $e 'resultados/B7-cd')) (Cola $r7.Salida)
}

$Pruebas['batch que no esta, sin configurar y uso'] = {
  $e = Nuevo-Escenario 'errores'
  $r = Paso $e @('9', 'R1')
  Igual 'un batch que no esta en PROMPTS.txt: sale con 2' 2 $r.Codigo
  Comprueba 'dice cual' ($r.Salida -match 'BATCH 9' -and $r.Salida -match 'PROMPTS\.txt') (Cola $r.Salida)
  Remove-Item -LiteralPath (Join-Path $e.Home 'paso.json')
  $r2 = Paso $e @('5', 'R1')
  Igual 'sin paso.json: sale con 2' 2 $r2.Codigo
  Comprueba 'da la orden -Configurar de ese batch' ($r2.Salida -match [regex]::Escape('.\paso.ps1 5 -Configurar')) (Cola $r2.Salida)
  Comprueba 'y no lanza nada' (-not (Existe $e 'resultados')) (Cola $r2.Salida)
  $e2 = Nuevo-Escenario 'errores-b'
  Escribe $e2.Home 'paso.json' (ConvertTo-Json -InputObject ([ordered]@{ '6' = [ordered]@{ migrado = $e2.Migrado; configmap = $e2.Configmap } }))
  $r3 = Paso $e2 @('5', 'R1')
  Igual 'un paso.json sin ese batch: sale con 2' 2 $r3.Codigo
  Comprueba 'dice -Configurar del batch 5' ($r3.Salida -match [regex]::Escape('.\paso.ps1 5 -Configurar')) (Cola $r3.Salida)
  $r4 = Paso $e2 @()
  Igual 'sin batch: sale con 2' 2 $r4.Codigo
  Comprueba 'y dice como se usa' ($r4.Salida -match 'paso\.ps1 <n>') (Cola $r4.Salida)
}

$Pruebas['PowerShell: carpeta, marcadores, salida, resumen, log y ultimo-repo'] = {
  $e = Nuevo-Escenario 'ps'
  $r = Paso $e @('5', 'R1')
  Igual 'sale con 0' 0 $r.Codigo
  Comprueba 'corre en la carpeta java-scripts' (Tiene-Linea $r.Salida ('cwd=' + $e.Scripts)) (Cola $r.Salida)
  Comprueba '<original>, <migrado> y <carpeta del migrado> cambiados por sus carpetas' (Tiene-Linea $r.Salida ('original=' + $e.Original + ' migrado=' + $e.Migrado + ' carpeta=' + $e.Migrado)) (Cola $r.Salida)
  Comprueba 'la salida se ve entera mientras corre (antes del resumen)' ((Tiene-Linea $r.Salida 'salida 1') -and (Tiene-Linea $r.Salida 'salida 12')) (Cola $r.Salida)
  $s = Resumen $r.Salida
  Comprueba 'el resumen no pasa de 15 lineas' ($s.Count -ge 1 -and $s.Count -le 15) "$($s.Count) lineas"
  Igual 'linea 1 del resumen' '== BATCH 5 (le) - R1 - La prueba completa. ==' $s[0]
  Comprueba 'linea 2: tipo, carpeta (la palabra), minutos y acabado' ($s[1] -match '^PowerShell en java-scripts - \d+(\.\d+)? min - acabado$') $s[1]
  Igual 'linea 3: el log' 'Log: resultados\B5-le\R1-la-prueba-completa.txt' $s[2]
  Igual 'linea 4' '--- Final ---' $s[3]
  Igual 'las ultimas 8 lineas de la salida' ((5..12 | ForEach-Object { "salida $_" }) -join '|') (($s[4..11]) -join '|')
  Igual 'el siguiente paso de la misma parte' 'Siguiente: R2 El cierre (despues de R1 y de C1).' $s[12]
  $log = Lee $e.Scripts 'resultados/B5-le/R1-la-prueba-completa.txt'
  Comprueba 'el log lleva la fecha' ($log -match '\d{4}-\d{2}-\d{2}') $log
  Comprueba 'el paso, su titulo, el tipo y la carpeta (la palabra)' ($log -match '(?m)^Paso: R1\r?$' -and $log -match '(?m)^Titulo: La prueba completa\.\r?$' -and $log -match '(?m)^Tipo: PowerShell\r?$' -and $log -match '(?m)^Carpeta: java-scripts\r?$') $log
  Comprueba 'el texto lanzado, ya con los marcadores cambiados' ($log.Contains('original=' + $e.Original + ' migrado=' + $e.Migrado)) $log
  Comprueba 'toda la salida (no solo el final)' ($log -match '(?m)^salida 1\r?$' -and $log -match '(?m)^salida 12\r?$') $log
  Comprueba 'el codigo y la duracion' ($log -match '(?m)^Codigo: 0\r?$' -and $log -match '(?m)^Duracion: \d+(\.\d+)? min\r?$') $log
  Igual 'ultimo-repo.txt, en la carpeta de resultados del batch, es una copia del log' $log (Lee $e.Scripts 'resultados/B5-le/ultimo-repo.txt')
  Igual 'no hay ultimo-cm.txt: es de un paso C' $false (Existe $e 'resultados/B5-le/ultimo-cm.txt')
  Igual 'ni ultimo-repo.txt ni ultimo-cm.txt en la raiz: se pisarian entre batch' $false ((Existe $e 'ultimo-repo.txt') -or (Existe $e 'ultimo-cm.txt'))
}

$Pruebas['PowerShell: el hijo escribe en la consola; la salida del log viene de su transcript, sin cabecera ni cierre'] = {
  $e = Nuevo-Escenario 'ps-transcript'
  $r = Paso $e @('4', 'R1')
  Igual 'sale con 0' 0 $r.Codigo
  Comprueba 'la linea de Write-Host y la de un programa nativo se ven' ((Tiene-Linea $r.Salida 'linea-host') -and ($r.Salida -match '(?m)^git version ')) (Cola $r.Salida)
  $log = Lee $e.Scripts 'resultados/B4-ef/R1-host-y-nativo.txt'
  Comprueba 'las dos estan en el log' ($log -match '(?m)^linea-host\r?$' -and $log -match '(?m)^git version ') $log
  $s = Resumen $r.Salida
  Comprueba 'y en el resumen' (($s -ccontains 'linea-host') -and (@($s | Where-Object { $_ -like 'git version *' }).Count -eq 1)) ($s -join ' / ')
  Comprueba 'ni transcript, ni Username, ni Machine, ni lineas de asteriscos en el log' ($log -notmatch '(?i)transcript|username|machine|(?m)^\*{5,}') $log
  Comprueba 'ni en el resumen ni en lo que se ve' ($r.Salida -notmatch '(?i)transcript|username|machine') (Cola $r.Salida)
  Comprueba 'no deja ningun .tmp' (@(Get-ChildItem -LiteralPath (Get-Ruta $e.Scripts 'resultados/B4-ef') -Filter '*.tmp').Count -eq 0) ((Get-ChildItem -LiteralPath (Get-Ruta $e.Scripts 'resultados/B4-ef') | ForEach-Object { $_.Name }) -join ' ')
  $r = Paso $e @('4', 'R4') @('tres')
  Igual 'una pregunta del paso: sale con 0' 0 $r.Codigo
  Comprueba 'se ve la pregunta y le llega la respuesta' ($r.Salida -match 'Cuantos' -and (Tiene-Linea $r.Salida 'respuesta=tres')) (Cola $r.Salida)
}

$Pruebas['PowerShell: un .ps1 que hace exit 3, un throw y un paso bueno'] = {
  $e = Nuevo-Escenario 'ps-codigos'
  $r = Paso $e @('4', 'R2')
  Igual 'un .ps1 con exit 3: paso.ps1 sale con 1' 1 $r.Codigo
  Comprueba 'el resumen dice el codigo 3' ((Resumen $r.Salida)[1] -match '^PowerShell en java-scripts - \d+(\.\d+)? min - fallo, codigo 3$') (Cola $r.Salida)
  Comprueba 'el log lleva el codigo 3' ((Lee $e.Scripts 'resultados/B4-ef/R2-un-script-que-sale-con-3.txt') -match '(?m)^Codigo: 3\r?$') ''
  $r = Paso $e @('4', 'R3')
  Igual 'un throw: paso.ps1 sale con 1' 1 $r.Codigo
  $log = Lee $e.Scripts 'resultados/B4-ef/R3-un-throw.txt'
  Comprueba 'el log lleva el mensaje y el codigo 1, sin lineas del transcript' ($log -match '(?m)^boom\r?$' -and $log -match '(?m)^Codigo: 1\r?$' -and $log -notmatch '(?i)transcript|terminatingerror') $log
  $r = Paso $e @('4', 'R5')
  Igual 'un paso bueno: sale con 0' 0 $r.Codigo
  Comprueba 'ningun .tmp en los resultados' (@(Get-ChildItem -LiteralPath (Get-Ruta $e.Scripts 'resultados/B4-ef') -Filter '*.tmp').Count -eq 0) ''
}

$Pruebas['PowerShell: la carpeta que tiene los repos es la de arriba del migrado'] = {
  $e = Nuevo-Escenario 'ps-repos'
  $r = Paso $e @('4', 'R5')
  Igual 'sale con 0' 0 $r.Codigo
  Comprueba 'corre en la carpeta de arriba del migrado' (Tiene-Linea $r.Salida ('cwd=' + $e.Raiz)) (Cola $r.Salida)
  Comprueba 'el resumen dice PowerShell en repos' ((Resumen $r.Salida)[1] -match '^PowerShell en repos - ') (Resumen $r.Salida)[1]
  Comprueba 'el log dice Carpeta: repos' ((Lee $e.Scripts 'resultados/B4-ef/R5-el-padre-del-migrado.txt') -match '(?m)^Carpeta: repos\r?$') ''
}

$Pruebas['PowerShell: un paso C va al configmap y deja ultimo-cm.txt'] = {
  $e = Nuevo-Escenario 'ps-c'
  $r = Paso $e @('5', 'C1')
  Igual 'sale con 0' 0 $r.Codigo
  Comprueba 'corre en la carpeta del configmap' (Tiene-Linea $r.Salida ('cm=' + $e.Configmap)) (Cola $r.Salida)
  $s = Resumen $r.Salida
  Comprueba 'el resumen dice PowerShell en configmap' ($s[1] -match '^PowerShell en configmap - ') $s[1]
  Igual 'el siguiente paso de la parte C' 'Siguiente: C2 El push (despues de R1).' (Siguiente $r.Salida)
  $log = Lee $e.Scripts 'resultados/B5-le/C1-rutas-antes-de-r2.txt'
  Igual 'ultimo-cm.txt, en la carpeta de resultados del batch, es una copia del log' $log (Lee $e.Scripts 'resultados/B5-le/ultimo-cm.txt')
  Igual 'no hay ultimo-repo.txt: es de un paso R' $false (Existe $e 'resultados/B5-le/ultimo-repo.txt')
  $r2 = Paso $e @('5', 'C2')
  Igual 'el ultimo paso de la parte C: sale con 0' 0 $r2.Codigo
  Igual 'y no tiene siguiente' 'Siguiente: nada en esta parte' (Siguiente $r2.Salida)
  Comprueba 'la carpeta del log es la palabra, no la ruta' ($log -match '(?m)^Carpeta: configmap\r?$') $log
}

$Pruebas['PowerShell: un <...> que queda se pide; sin respuesta no se lanza'] = {
  $e = Nuevo-Escenario 'ps-pide'
  $r = Paso $e @('5', 'R2') @('XYZ')
  Igual 'sale con 0' 0 $r.Codigo
  Comprueba 'lanza el texto con el valor que se dio' (Tiene-Linea $r.Salida 'sufijo=XYZ') (Cola $r.Salida)
  Comprueba 'una etiqueta XML sin espacio no se pide y queda igual' (Tiene-Linea $r.Salida 'xml=<parent></parent>') (Cola $r.Salida)
  Comprueba 'solo pregunta por el hueco con espacios' (-not ($r.Salida -match 'Valor para <parent>')) (Cola $r.Salida)
  Comprueba 'el log lleva el texto ya con el valor' ((Lee $e.Scripts 'resultados/B5-le/R2-el-cierre-despues-de-r1-y-de-c1.txt').Contains("sufijo=XYZ")) ''
  $e2 = Nuevo-Escenario 'ps-pide-vacio'
  $r2 = Paso $e2 @('5', 'R2') @('')
  Igual 'sin respuesta: sale con 2' 2 $r2.Codigo
  Comprueba 'dice que valor falta' ($r2.Salida.Contains('<sufijo de las carpetas>')) (Cola $r2.Salida)
  Comprueba 'y no lanza nada' (-not (Tiene-Linea $r2.Salida 'sufijo=') -and -not (Existe $e2 'resultados')) (Cola $r2.Salida)
}

$Pruebas['PowerShell: si falla, sale con 1 y el resumen dice el codigo del paso'] = {
  $e = Nuevo-Escenario 'ps-falla'
  $r = Paso $e @('6', 'R10')
  Igual 'sale con 1' 1 $r.Codigo
  $s = Resumen $r.Salida
  Comprueba 'dice fallo y el codigo del paso' ($s[1] -match '^PowerShell en java-scripts - \d+(\.\d+)? min - fallo, codigo 7$') $s[1]
  Comprueba 'el log lleva el codigo 7' ((Lee $e.Scripts 'resultados/B6-ab/R10-diez-falla.txt') -match '(?m)^Codigo: 7\r?$') ''
  Comprueba 'y la salida del paso' (Tiene-Linea $r.Salida 'falla') (Cola $r.Salida)
}

$Pruebas['nombre del log: titulo corto de 40 caracteres como mucho'] = {
  $e = Nuevo-Escenario 'titulo'
  $r = Paso $e @('5', 'R12')
  Igual 'sale con 0' 0 $r.Codigo
  Comprueba 'R12-<titulo en minusculas, letras y numeros unidos con -, 40 caracteres>.txt' (Existe $e 'resultados/B5-le/R12-quitar-el-sufijo-de-las-carpetas-al-fina.txt') ((Get-ChildItem -LiteralPath (Get-Ruta $e.Scripts 'resultados/B5-le') | ForEach-Object { $_.Name }) -join ' ')
  Igual 'la linea Log del resumen dice lo mismo' 'Log: resultados\B5-le\R12-quitar-el-sufijo-de-las-carpetas-al-fina.txt' (Resumen $r.Salida)[2]
  Igual 'ultimo paso de su parte' 'Siguiente: nada en esta parte' (Siguiente $r.Salida)
}

$Pruebas['carpetas: cada palabra del Donde y la desconocida'] = {
  $e = Nuevo-Escenario 'carpetas'
  $r = Paso $e @('5', 'R3')
  Igual 'carpeta del migrado: sale con 0' 0 $r.Codigo
  Igual 'el Copilot trabaja en el migrado' $e.Migrado (Llamadas $e)[0].cwd
  Comprueba 'el resumen dice Copilot en migrado' ((Resumen $r.Salida)[1] -match '^Copilot en migrado - ') (Resumen $r.Salida)[1]
  $r = Paso $e @('5', 'R4')
  Igual 'carpeta de rescate: el Copilot trabaja en rescate' $e.Rescate (Llamadas $e)[1].cwd
  Comprueba 'el resumen dice Copilot en rescate' ((Resumen $r.Salida)[1] -match '^Copilot en rescate - ') (Resumen $r.Salida)[1]
  $r = Paso $e @('5', 'R5')
  Igual 'carpeta del original: el Copilot trabaja en el original (el legacy de estado.json)' $e.Original (Llamadas $e)[2].cwd
  Comprueba 'el resumen dice Copilot en original' ((Resumen $r.Salida)[1] -match '^Copilot en original - ') (Resumen $r.Salida)[1]
  $r = Paso $e @('5', 'R11')
  Igual 'repo de configmap: el Copilot trabaja en el configmap' $e.Configmap (Llamadas $e)[3].cwd
  Comprueba 'el resumen dice Copilot en configmap' ((Resumen $r.Salida)[1] -match '^Copilot en configmap - ') (Resumen $r.Salida)[1]
  $r = Paso $e @('5', 'R10')
  Igual 'una carpeta que no conoce: sale con 2' 2 $r.Codigo
  Comprueba 'dice No se que carpeta es (con tildes) y la linea Donde' ($r.Salida.Contains("No s$e_ qu$e_ carpeta es: Donde: PowerShell, en la carpeta de nadie.")) (Cola $r.Salida)
  Comprueba 'y no lanza el paso' (-not (Tiene-Linea $r.Salida 'no deberia lanzarse') -and -not (Existe $e 'resultados/B5-le/R10-en-una-carpeta-rara.txt')) (Cola $r.Salida)
  $e2 = Nuevo-Escenario 'carpetas-falta'
  Remove-Item -LiteralPath $e2.Rescate -Recurse -Force
  $r2 = Paso $e2 @('5', 'R4')
  Igual 'una carpeta conocida que no existe: sale con 2' 2 $r2.Codigo
  Comprueba 'dice que carpeta falta' ($r2.Salida -match 'rescate') (Cola $r2.Salida)
  Igual 'y no llama a Copilot' 0 (Llamadas $e2).Count
}

$Pruebas['Copilot: texto del PROMPT 56, marcadores, flags y add-dir'] = {
  $e = Nuevo-Escenario 'copilot'
  $r = Paso $e @('5', 'R3')
  Igual 'sale con 0' 0 $r.Codigo
  $ll = @(Llamadas $e)
  Igual 'una llamada a Copilot' 1 $ll.Count
  $a = @($ll[0].args)
  Igual 'empieza por -p' '-p' $a[0]
  Igual 'el fichero de texto es el del PROMPT 56 (hasta las dos lineas en blanco), con <migrado> cambiado y <batch> sin tocar' ("Solo lees el repo de $($e.Migrado) y dices la rama. Valor sin cambiar: <batch>.`nSegunda linea del 56.") (Texto-Copilot $e 'R3')
  foreach ($f in @('-s', '--allow-all-tools', '--no-ask-user', '--deny-tool=shell(git push)')) { Comprueba "lleva $f (los CopilotArgs)" ($a -ccontains $f) ($a -join ' ') }
  Comprueba 'dice solo lees: --deny-tool=write y --deny-tool=shell(git commit)' (($a -ccontains '--deny-tool=write') -and ($a -ccontains '--deny-tool=shell(git commit)')) ($a -join ' ')
  $dirs = @($a | Where-Object { $_ -like '--add-dir=*' })
  Igual '--add-dir de original, referencia, migrado, rescate, configmap, configmap de referencia e inventario (de configmap.json), en ese orden, y al final el de la carpeta de la herramienta (con sus resultados)' (@($e.Original, $e.Referencia, $e.Migrado, $e.Rescate, $e.Configmap, $e.RefCm, $e.Inventario, $e.Scripts | ForEach-Object { "--add-dir=$_" }) -join '|') ($dirs -join '|')
  $s = Resumen $r.Salida
  Igual 'linea 1 del resumen' '== BATCH 5 (le) - R3 - El PROMPT 56 (arriba; solo lee). ==' $s[0]
  Comprueba 'linea 2: Copilot, carpeta, minutos y acabado' ($s[1] -match '^Copilot en migrado - \d+(\.\d+)? min - acabado$') $s[1]
  Igual 'linea 3: el log' 'Log: resultados\B5-le\R3-el-prompt-56-arriba-solo-lee.txt' $s[2]
  Igual 'linea 4: dice solo lee y contesta 10 lineas: la salida entera' '--- Salida ---' $s[3]
  Igual 'las 10 lineas de lo que contesta Copilot' ((1..10 | ForEach-Object { "Respuesta de mentira $_" }) -join '|') (($s[4..13]) -join '|')
  Igual 'siguiente' 'Siguiente: R4 Seguimiento con marcadores.' $s[14]
  $log = Lee $e.Scripts 'resultados/B5-le/R3-el-prompt-56-arriba-solo-lee.txt'
  Comprueba 'el log lleva el tipo, el texto entero y toda la respuesta' ($log -match '(?m)^Tipo: Copilot\r?$' -and $log.Contains('Segunda linea del 56.') -and $log -match '(?m)^Respuesta de mentira 1\r?$' -and $log -match '(?m)^Codigo: 0\r?$') $log
  Igual 'ultimo-repo.txt, en la carpeta de resultados del batch, es una copia del log' $log (Lee $e.Scripts 'resultados/B5-le/ultimo-repo.txt')
}

$Pruebas['Copilot: marcadores en un texto propio; sin solo lee no hay --deny-tool'] = {
  $e = Nuevo-Escenario 'copilot-marc'
  $r = Paso $e @('5', 'R4')
  Igual 'sale con 0' 0 $r.Codigo
  $a = @((Llamadas $e)[0].args)
  Igual 'en el fichero de texto, los siete marcadores cambiados y <batch> sin tocar (el C9 de dentro del texto es del texto)' ("Mira $($e.Rescate) y $($e.Configmap) contra $($e.Referencia) y $($e.RefCm); el original es $($e.Original) y el migrado $($e.Migrado) o $($e.Migrado). Deja <batch> como esta.`nC9. dentro del texto, no es un paso") (Texto-Copilot $e 'R4')
  Comprueba 'sin solo lee: ni --deny-tool=write ni --deny-tool=shell(git commit)' (-not ($a -ccontains '--deny-tool=write') -and -not ($a -ccontains '--deny-tool=shell(git commit)')) ($a -join ' ')
  Comprueba 'pero sigue el --deny-tool=shell(git push) de CopilotArgs' ($a -ccontains '--deny-tool=shell(git push)') ($a -join ' ')
}

$Pruebas['Copilot: el PROMPT lo nombra el cuerpo del paso; solo lee con solo escribes'] = {
  $e = Nuevo-Escenario 'copilot-cuerpo'
  $r = Paso $e @('5', 'R5')
  Igual 'sale con 0' 0 $r.Codigo
  $a = @((Llamadas $e)[0].args)
  Igual 'el texto es el del PROMPT 71, con sus marcadores cambiados' "Solo lee el codigo y la referencia en $($e.Referencia); el original esta en $($e.Original). Solo escribes un fichero nuevo: la guia." (Texto-Copilot $e 'R5')
  Comprueba 'dice solo lee: siempre --deny-tool=shell(git commit)' ($a -ccontains '--deny-tool=shell(git commit)') ($a -join ' ')
  Comprueba 'pero dice solo escribes: sin --deny-tool=write, para poder dejar su fichero' (-not ($a -ccontains '--deny-tool=write')) ($a -join ' ')
}

$Pruebas['Copilot: el texto va en un fichero y -p lleva una sola linea'] = {
  $e = Nuevo-Escenario 'copilot-fichero'
  $r = Paso $e @('5', 'R4')
  Igual 'sale con 0' 0 $r.Codigo
  $a = @((Llamadas $e)[0].args)
  $ruta = Join-Path (Join-Path (Join-Path $e.Scripts 'resultados') 'B5-le') 'R4-texto.md'
  Igual '-p manda leer el fichero y seguir sus instrucciones' "Lee el fichero $ruta y sigue sus instrucciones al pie de la letra." $a[1]
  Comprueba 'el -p no lleva saltos de linea (cmd.exe los cortaria)' ($a[1] -notmatch "[\r\n]") $a[1]
  Comprueba 'el fichero de texto lleva el texto, con los marcadores cambiados' ((Texto-Copilot $e 'R4').StartsWith("Mira $($e.Rescate) y $($e.Configmap)")) (Texto-Copilot $e 'R4')
  $bytes = [System.IO.File]::ReadAllBytes($ruta)
  Comprueba 'en UTF-8, sin marca BOM' (-not ($bytes.Count -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF)) ($bytes[0..2] -join ' ')
  Comprueba 'el fichero del texto esta dentro del --add-dir de la carpeta de la herramienta' ($ruta.StartsWith($e.Scripts) -and @($a | Where-Object { $_ -ceq ('--add-dir=' + $e.Scripts) }).Count -eq 1) ($a -join ' ')
  Comprueba 'el log sigue llevando el texto entero' ((Lee $e.Scripts 'resultados/B5-le/R4-seguimiento-con-marcadores.txt').Contains('Deja <batch> como esta.')) ''
}

$Pruebas['Resumen: un paso que solo lee (en su titulo o en su texto) con 40 lineas o menos saca la salida entera; con mas, el final'] = {
  $e = Nuevo-Escenario 'resumen-sololee'
  $r = Paso $e @('4', 'R6')
  Igual 'sale con 0' 0 $r.Codigo
  $s = Resumen $r.Salida
  Igual 'linea 4' '--- Salida ---' $s[3]
  Igual 'las 20 lineas' ((1..20 | ForEach-Object { "dato $_" }) -join '|') (($s[4..23]) -join '|')
  Igual 'y el siguiente' 'Siguiente: R7 Mucho que leer (solo lee).' $s[24]
  $r = Paso $e @('4', 'R7')
  $s = Resumen $r.Salida
  Igual 'con 45: linea 4' '--- Final ---' $s[3]
  Igual 'las ultimas 8' ((38..45 | ForEach-Object { "fila $_" }) -join '|') (($s[4..11]) -join '|')
}

$Pruebas['Copilot: --add-dir de PasoCarpetas de ajustes.json (las que existen), antes del de resultados'] = {
  $e = Nuevo-Escenario 'copilot-extra'
  $extra = Join-Path $e.Raiz 'herramientas-del-equipo'
  [void](New-Item -ItemType Directory -Path $extra -Force)
  Escribe $e.Home 'ajustes.json' (ConvertTo-Json -InputObject ([ordered]@{ CopilotExe = $falso; PasoCarpetas = @($extra, (Join-Path $e.Raiz 'no-existe')) }))
  $r = Paso $e @('5', 'R3')
  Igual 'sale con 0' 0 $r.Codigo
  $dirs = @((Llamadas $e)[0].args | Where-Object { $_ -like '--add-dir=*' })
  Igual 'las del batch, la extra que existe y la de la herramienta' (@($e.Original, $e.Referencia, $e.Migrado, $e.Rescate, $e.Configmap, $e.RefCm, $e.Inventario, $extra, $e.Scripts | ForEach-Object { "--add-dir=$_" }) -join '|') ($dirs -join '|')
}

$Pruebas['Copilot: si su respuesta dice que le negaron un permiso, el resumen dice que hacer; si no, nada'] = {
  $e = Nuevo-Escenario 'copilot-permiso'
  $r = Paso $e @('5', 'R3')
  Igual 'sin negativa, ninguna linea de PasoCarpetas' 0 (@(Resumen $r.Salida | Where-Object { $_ -like '*PasoCarpetas*' }).Count)
  foreach ($frase in @('No pude lanzar mvn: el entorno lo bloqueo por falta de aprobacion interactiva.', 'Permission denied and could not request permission from user')) {
    $env:PASO_COPILOT_SALIDA = $frase
    try { $r = Paso $e @('5', 'R3') } finally { $env:PASO_COPILOT_SALIDA = '' }
    Igual "sale con 0 ($frase)" 0 $r.Codigo
    Igual "una linea dice que la ponga en PasoCarpetas de ajustes.json ($frase)" 1 (@(Resumen $r.Salida | Where-Object { $_ -like '*PasoCarpetas de ajustes.json*' }).Count)
    Igual "y otra cita lo que se le nego, para ver si importa (B2, 01-12) ($frase)" 1 (@(Resumen $r.Salida | Where-Object { $_ -ceq ('  > ' + $frase) }).Count)
  }
  $env:PASO_COPILOT_SALIDA = (@(1..4 | ForEach-Object { "Linea $_ denied" }) + @('Todo bien al final')) -join "`n"
  try { $r = Paso $e @('5', 'R3') } finally { $env:PASO_COPILOT_SALIDA = '' }
  Igual 'con cuatro lineas negadas, cita las tres primeras' 'Linea 1 denied|Linea 2 denied|Linea 3 denied' ((@(Resumen $r.Salida | Where-Object { $_ -like '  > *' }) | ForEach-Object { $_.Substring(4) }) -join '|')
}

$Pruebas['Log: relanzar un paso no pisa el log anterior: el viejo queda con su fecha y hora en el nombre'] = {
  $e = Nuevo-Escenario 'log-relanzar'
  [void](Paso $e @('5', 'R1'))
  $primero = Lee $e.Scripts 'resultados/B5-le/R1-la-prueba-completa.txt'
  [void](Paso $e @('5', 'R1'))
  $dir = Get-Ruta $e.Scripts 'resultados/B5-le'
  $viejos = @(Get-ChildItem -LiteralPath $dir -Filter 'R1-la-prueba-completa-*.txt')
  Igual 'un log viejo' 1 $viejos.Count
  Comprueba 'con fecha y hora en el nombre' ($viejos[0].Name -match '^R1-la-prueba-completa-\d{8}-\d{6}(-\d+)?\.txt$') $viejos[0].Name
  Igual 'es el del primer lanzamiento' $primero (Lee $e.Scripts ('resultados/B5-le/' + $viejos[0].Name))
  (Get-Item -LiteralPath (Join-Path $dir 'R1-la-prueba-completa.txt')).LastWriteTime = $viejos[0].LastWriteTime   # el mismo segundo que el viejo
  $segundo = Lee $e.Scripts 'resultados/B5-le/R1-la-prueba-completa.txt'
  [void](Paso $e @('5', 'R1'))
  $ahora = @(Get-ChildItem -LiteralPath $dir -Filter 'R1-la-prueba-completa-*.txt')
  Igual 'con un tercer lanzamiento en el mismo segundo, dos viejos' 2 $ahora.Count
  Igual 'el primero sigue intacto' $primero (Lee $e.Scripts ('resultados/B5-le/' + $viejos[0].Name))
  $dos = $viejos[0].BaseName + '-2.txt'
  Igual 'y el segundo lleva -2' 1 @($ahora | Where-Object { $_.Name -ceq $dos }).Count
  Igual 'con el texto del segundo lanzamiento' $segundo (Lee $e.Scripts ('resultados/B5-le/' + $dos))
}

$Pruebas['Copilot: --add-dir solo de las carpetas que existen'] = {
  $e = Nuevo-Escenario 'copilot-dirs'
  Remove-Item -LiteralPath $e.Referencia -Recurse -Force
  Remove-Item -LiteralPath $e.Rescate -Recurse -Force
  Remove-Item -LiteralPath $e.RefCm -Recurse -Force
  Remove-Item -LiteralPath $e.Inventario -Recurse -Force
  $r = Paso $e @('5', 'R3')
  Igual 'sale con 0' 0 $r.Codigo
  $dirs = @((Llamadas $e)[0].args | Where-Object { $_ -like '--add-dir=*' })
  Igual 'solo original, migrado y configmap, y la carpeta de la herramienta (para prueba-local.ps1 -Caso y los resultados de otros pasos, B4 01-12)' (@($e.Original, $e.Migrado, $e.Configmap, $e.Scripts | ForEach-Object { "--add-dir=$_" }) -join '|') ($dirs -join '|')
}

$Pruebas['Copilot: si falla, sale con 1'] = {
  $e = Nuevo-Escenario 'copilot-falla'
  $env:PASO_COPILOT_CODIGO = '7'
  try { $r = Paso $e @('5', 'R3') } finally { $env:PASO_COPILOT_CODIGO = '' }
  Igual 'sale con 1' 1 $r.Codigo
  Comprueba 'el resumen dice fallo y el codigo' ((Resumen $r.Salida)[1] -match '^Copilot en migrado - \d+(\.\d+)? min - fallo, codigo 7$') (Resumen $r.Salida)[1]
  Comprueba 'el log lleva el codigo 7' ((Lee $e.Scripts 'resultados/B5-le/R3-el-prompt-56-arriba-solo-lee.txt') -match '(?m)^Codigo: 7\r?$') ''
}

$Pruebas['manual: misma ventana, ningun texto y dos textos (codigo 3)'] = {
  $e = Nuevo-Escenario 'manual'
  $r = Paso $e @('5', 'R6')
  Igual 'seguimiento en la misma ventana: sale con 3' 3 $r.Codigo
  Comprueba 'ensena el cuerpo tal cual' ($r.Salida.Contains('Texto de seguimiento.') -and $r.Salida.Contains('Donde: Copilot, la MISMA ventana de R4, en la carpeta de rescate.')) (Cola $r.Salida)
  Comprueba "dice 'Este paso lo haces t${u_}:'" ($r.Salida -match ("Este paso lo haces t$u_" + ':')) (Cola $r.Salida)
  Igual 'no llama a Copilot' 0 (Llamadas $e).Count
  $r = Paso $e @('5', 'R7')
  Igual 'sin ningun texto: sale con 3' 3 $r.Codigo
  Comprueba 'ensena el cuerpo y lo dice' ($r.Salida.Contains('Abre el panel y mira la tabla.') -and $r.Salida -match ("Este paso lo haces t$u_" + ':')) (Cola $r.Salida)
  $r = Paso $e @('5', 'R8')
  Igual 'dos textos: sale con 3' 3 $r.Codigo
  Comprueba 'ensena los dos y no lanza ninguno' ($r.Salida.Contains("Write-Output 'primero'") -and $r.Salida.Contains("Write-Output 'segundo'") -and -not (Tiene-Linea $r.Salida 'primero') -and -not (Tiene-Linea $r.Salida 'segundo')) (Cola $r.Salida)
  Igual 'ninguno de los tres deja resultados' $false (Existe $e 'resultados')
}

$Pruebas['push: git push y gh pr create nunca se lanzan (codigo 4)'] = {
  $e = Nuevo-Escenario 'push'
  $r = Paso $e @('5', 'R9')
  Igual 'sale con 4' 4 $r.Codigo
  Comprueba 'ensena el texto' ($r.Salida.Contains('git push -u origin HEAD') -and $r.Salida.Contains('gh pr create --base development --fill')) (Cola $r.Salida)
  Comprueba 'dice que el push lo lanza el usuario' ($r.Salida -match ("Este paso lo haces t$u_" + ':') -and $r.Salida -match 'push') (Cola $r.Salida)
  Igual 'no deja resultados' $false (Existe $e 'resultados')
  $r6 = Paso $e @('6', 'R9')
  Igual 'con solo git push tambien sale con 4' 4 $r6.Codigo
}

$Pruebas['-Ver: dice lo que lanzaria y no lanza nada'] = {
  $e = Nuevo-Escenario 'ver'
  $r = Paso $e @('5', 'R3', '-Ver')
  Igual 'sale con 0' 0 $r.Codigo
  Comprueba 'dice que es Copilot, la carpeta y el texto con los marcadores cambiados' ($r.Salida -match 'Copilot' -and $r.Salida -match 'migrado' -and $r.Salida.Contains("Solo lees el repo de $($e.Migrado) y dices la rama.")) (Cola $r.Salida)
  Comprueba 'da los argumentos de Copilot: --deny-tool y --add-dir' ($r.Salida.Contains('--deny-tool=write') -and $r.Salida.Contains('--deny-tool=shell(git commit)') -and $r.Salida.Contains("--add-dir=$($e.Migrado)")) (Cola $r.Salida)
  Igual 'no llama a Copilot' 0 (Llamadas $e).Count
  $r = Paso $e @('5', 'R1', '-Ver')
  Igual 'PowerShell: sale con 0' 0 $r.Codigo
  Comprueba 'dice PowerShell, java-scripts y el texto con los marcadores cambiados' ($r.Salida -match 'PowerShell' -and $r.Salida -match 'java-scripts' -and $r.Salida.Contains('original=' + $e.Original)) (Cola $r.Salida)
  Comprueba 'no lo lanza: sin la salida del paso' (-not (Tiene-Linea $r.Salida 'salida 1') -and -not (Tiene-Linea $r.Salida ('cwd=' + $e.Scripts))) (Cola $r.Salida)
  $r = Paso $e @('5', 'R2', '-Ver')
  Igual 'con un <...> que quedaria por pedir: sale con 0 sin preguntar' 0 $r.Codigo
  Comprueba 'y lo deja como esta en el texto' ($r.Salida.Contains('<sufijo de las carpetas>')) (Cola $r.Salida)
  Comprueba 'dice que huecos pedira, sin la etiqueta XML' (($r.Salida -match 'Te pedira: <sufijo de las carpetas>') -and -not ($r.Salida -match 'Te pedira:.*<parent>')) (Cola $r.Salida)
  Igual 'ningun -Ver deja resultados' $false (Existe $e 'resultados')
  $r = Paso $e @('5', 'R9', '-Ver')
  Igual 'un push con -Ver tampoco se lanza: sale con 4' 4 $r.Codigo
}

$Pruebas['-Seguido: sigue con el siguiente paso de PowerShell'] = {
  $e = Nuevo-Escenario 'seguido-sigue'
  $r = Paso $e @('6', 'R1', '-Seguido')
  Igual 'sale con 0' 0 $r.Codigo
  Comprueba 'lanza R1 y R2' ((Existe $e 'resultados/B6-ab/R1-uno.txt') -and (Existe $e 'resultados/B6-ab/R2-dos.txt')) (Cola $r.Salida)
  Comprueba 'cada paso con su resumen' (@($r.Salida -split "\r?\n" | Where-Object { $_ -match '^== BATCH ' }).Count -eq 2) (Cola $r.Salida)
  Comprueba 'y para en R3 porque su titulo nombra C1 (otra parte)' (-not (Existe $e 'resultados/B6-ab/R3-tres-despues-de-c1.txt')) (Cola $r.Salida)
  Comprueba 'dice por que para' ($r.Salida -match '-Seguido: paro antes de R3: .*C1') (Cola $r.Salida)
  Igual 'ultimo-repo.txt del batch 6 es el de R2' (Lee $e.Scripts 'resultados/B6-ab/R2-dos.txt') (Lee $e.Scripts 'resultados/B6-ab/ultimo-repo.txt')
}

$Pruebas['-Seguido: la parte C, con un R en el titulo, tambien para'] = {
  $e = Nuevo-Escenario 'seguido-c'
  $r = Paso $e @('6', 'C1', '-Seguido')
  Igual 'sale con 0' 0 $r.Codigo
  Comprueba 'lanza C1' (Existe $e 'resultados/B6-ab/C1-uno-del-configmap.txt') (Cola $r.Salida)
  Comprueba 'no lanza C2: su titulo nombra R1' (-not (Existe $e 'resultados/B6-ab/C2-dos-del-configmap-despues-de-r1.txt')) (Cola $r.Salida)
}

$Pruebas['-Seguido: para si el siguiente es de Copilot, manual, push o no hay'] = {
  $e = Nuevo-Escenario 'seguido-para'
  $r = Paso $e @('6', 'R4', '-Seguido')
  Igual 'el siguiente es de Copilot: sale con 0' 0 $r.Codigo
  Comprueba 'lanza R4 y no R5' ((Existe $e 'resultados/B6-ab/R4-cuatro.txt') -and (Llamadas $e).Count -eq 0) (Cola $r.Salida)
  Comprueba 'dice que para y por que' ($r.Salida -match '-Seguido: paro antes de R5: .*Copilot') (Cola $r.Salida)
  $r = Paso $e @('6', 'R6', '-Seguido')
  Igual 'el siguiente es manual (dos textos): sale con 0' 0 $r.Codigo
  Comprueba 'lanza R6 y no R7' ((Existe $e 'resultados/B6-ab/R6-seis.txt') -and -not (Tiene-Linea $r.Salida 'siete-a') -and -not (Existe $e 'resultados/B6-ab/R7-siete-a-mano.txt')) (Cola $r.Salida)
  Comprueba 'dice que para antes de R7' ($r.Salida -match '-Seguido: paro antes de R7: ') (Cola $r.Salida)
  Igual 'su Siguiente lo marca con lo haces tu' 'Siguiente: R7 Siete a mano. - lo haces tu' (Siguiente $r.Salida)
  $r = Paso $e @('6', 'R8', '-Seguido')
  Igual 'el siguiente es un push: sale con 0' 0 $r.Codigo
  Comprueba 'lanza R8 y no R9' ((Existe $e 'resultados/B6-ab/R8-ocho.txt') -and -not (Existe $e 'resultados/B6-ab/R9-nueve-el-push.txt')) (Cola $r.Salida)
  Comprueba 'dice que R9 es un push' ($r.Salida -match '-Seguido: paro antes de R9: .*push') (Cola $r.Salida)
  Igual 'su Siguiente lo marca con lo haces tu' 'Siguiente: R9 Nueve, el push. - lo haces tu' (Siguiente $r.Salida)
  $r = Paso $e @('6', 'R12', '-Seguido')
  Igual 'sin mas pasos en la parte: sale con 0' 0 $r.Codigo
  Comprueba 'lanza R12 y dice que no hay mas' ((Existe $e 'resultados/B6-ab/R12-doce-el-ultimo.txt') -and $r.Salida -match '-Seguido: paro: no hay mas pasos en esta parte') (Cola $r.Salida)
}

$Pruebas['-Seguido: si el paso falla, no sigue; tras un paso de Copilot, tampoco'] = {
  $e = Nuevo-Escenario 'seguido-falla'
  $r = Paso $e @('6', 'R10', '-Seguido')
  Igual 'R10 falla: sale con 1' 1 $r.Codigo
  Comprueba 'no lanza R11' (-not (Existe $e 'resultados/B6-ab/R11-once.txt') -and -not (Tiene-Linea $r.Salida 'once')) (Cola $r.Salida)
  $r = Paso $e @('6', 'R5', '-Seguido')
  Igual 'R5 es de Copilot: sale con 0' 0 $r.Codigo
  Comprueba 'solo se lanza R5: sigue sin existir R6' ((Llamadas $e).Count -eq 1 -and -not (Existe $e 'resultados/B6-ab/R6-seis.txt')) (Cola $r.Salida)
  $r = Paso $e @('6', 'R4')
  Igual 'sin -Seguido no sigue' 0 $r.Codigo
  Comprueba 'ni dice nada de seguir' ($r.Salida -notmatch '(?i)seguido') (Cola $r.Salida)
}

# Deja $D como un repo git sin commits, en la rama $Rama.
function Repo-En([string]$D, [string]$Rama) {
  [void](GitEn $D @('init', '-q'))
  [void](GitEn $D @('symbolic-ref', 'HEAD', "refs/heads/$Rama"))
}

$Pruebas['-Configurar: dice la rama de cada carpeta y avisa si es main, master o development'] = {
  $e = Nuevo-Escenario 'configurar-rama' $false
  Repo-En $e.Migrado 'main'
  Repo-En $e.Configmap 'feature/x'
  $r = Paso $e @('7', '-Configurar') @($e.Migrado, $e.Configmap)
  Igual 'sale con 0: el aviso no bloquea' 0 $r.Codigo
  Comprueba 'guarda igual' (Test-Path -LiteralPath (Join-Path $e.Home 'paso.json')) (Cola $r.Salida)
  Comprueba 'avisa de que el migrado esta en main' ($r.Salida.Contains("$($e.Migrado) est$a_ en main: si es la copia equivocada, vuelve a lanzar -Configurar")) (Cola $r.Salida)
  Comprueba 'dice la rama del configmap, sin avisar' (($r.Salida -match 'feature/x') -and -not $r.Salida.Contains("$($e.Configmap) est$a_ en")) (Cola $r.Salida)
  foreach ($rama in @('master', 'development')) {
    [void](GitEn $e.Migrado @('symbolic-ref', 'HEAD', "refs/heads/$rama"))
    $r = Paso $e @('7', '-Configurar') @($e.Migrado, $e.Configmap)
    Comprueba "avisa tambien con $rama" ($r.Salida.Contains("$($e.Migrado) est$a_ en ${rama}: si es la copia equivocada, vuelve a lanzar -Configurar")) (Cola $r.Salida)
  }
  $e2 = Nuevo-Escenario 'configurar-sin-git' $false
  $r2 = Paso $e2 @('7', '-Configurar') @($e2.Migrado, $e2.Configmap)
  Igual 'dos carpetas que no son repos: sale con 0' 0 $r2.Codigo
  Comprueba 'dice no es un repo git, dos veces, y no avisa de ninguna rama' (@($r2.Salida -split "\r?\n" | Where-Object { $_ -match 'no es un repo git' }).Count -eq 2 -and $r2.Salida -notmatch "est$a_ en") (Cola $r2.Salida)
}

$Pruebas['-Configurar: guarda las dos carpetas y rechaza un migrado sin estado.json'] = {
  $e = Nuevo-Escenario 'configurar' $false
  $r = Paso $e @('7', '-Configurar') @($e.Migrado, $e.Configmap)
  Igual 'sale con 0' 0 $r.Codigo
  $p = Join-Path $e.Home 'paso.json'
  Comprueba 'crea paso.json junto a ajustes.json' (Test-Path -LiteralPath $p) (Cola $r.Salida)
  if (Test-Path -LiteralPath $p) {
    $j = (Lee $e.Home 'paso.json') | ConvertFrom-Json
    Igual 'guarda el migrado del batch 7' $e.Migrado $j.'7'.migrado
    Igual 'guarda el configmap del batch 7' $e.Configmap $j.'7'.configmap
  }
  # otro batch: el primero se conserva
  $r = Paso $e @('5', '-Configurar') @($e.Migrado, $e.Configmap)
  Igual 'otro batch: sale con 0' 0 $r.Codigo
  $j = (Lee $e.Home 'paso.json') | ConvertFrom-Json
  Comprueba 'guarda el 5 y conserva el 7' ($j.'5'.migrado -ceq $e.Migrado -and $j.'7'.configmap -ceq $e.Configmap) (Lee $e.Home 'paso.json')
  # y ya se puede lanzar
  $r = Paso $e @('7', 'R1')
  Igual 'con el batch configurado se lanza un paso' 0 $r.Codigo
  Comprueba 'y corre' (Tiene-Linea $r.Salida 'unico') (Cola $r.Salida)
  # sin estado.json
  $e2 = Nuevo-Escenario 'configurar-sin' $false
  $vacia = Join-Path $e2.Raiz 'sin-estado'
  [void](New-Item -ItemType Directory -Path (Join-Path $vacia 'migracion-xx/datos') -Force)
  $r2 = Paso $e2 @('7', '-Configurar') @($vacia, $e2.Configmap)
  Igual 'un migrado sin migracion-*\datos\estado.json: sale con 2' 2 $r2.Codigo
  Comprueba 'dice que falta estado.json' ($r2.Salida -match 'estado\.json') (Cola $r2.Salida)
  Igual 'y no guarda nada' $false (Test-Path -LiteralPath (Join-Path $e2.Home 'paso.json'))
  $r3 = Paso $e2 @('7', '-Configurar') @($e2.Migrado, (Join-Path $e2.Raiz 'no-existe'))
  Igual 'un configmap que no existe: sale con 2' 2 $r3.Codigo
  Comprueba 'dice que no existe' ($r3.Salida -match 'No existe') (Cola $r3.Salida)
  Igual 'y no guarda nada' $false (Test-Path -LiteralPath (Join-Path $e2.Home 'paso.json'))
  $r4 = Paso $e2 @('7', '-Configurar') @((Join-Path $e2.Raiz 'tampoco'), $e2.Configmap)
  Igual 'un migrado que no existe: sale con 2' 2 $r4.Codigo
}

$Pruebas['el repo: .gitignore y ASCII'] = {
  $gi = [System.IO.File]::ReadAllLines((Join-Path $raizRepo '.gitignore'))
  Comprueba '.gitignore lleva resultados/ (datos reales: nunca a git)' ($gi -ccontains 'resultados/') ($gi -join ' ')
  Comprueba '.gitignore ya no lleva los ultimo-*.txt: van dentro de resultados/' (-not ($gi -ccontains 'ultimo-repo.txt') -and -not ($gi -ccontains 'ultimo-cm.txt')) ($gi -join ' ')
  foreach ($f in @($Script, $PSCommandPath, $falso)) {
    if (-not (Test-Path -LiteralPath $f)) { Comprueba ((Split-Path $f -Leaf) + ' existe') $false $f; continue }
    $malos = @([System.IO.File]::ReadAllBytes($f) | Where-Object { $_ -gt 127 }).Count
    Igual ((Split-Path $f -Leaf) + ' es ASCII') 0 $malos
  }
}

# ================================ LANZADOR ================================
Invoke-Banco $Pruebas $Script
