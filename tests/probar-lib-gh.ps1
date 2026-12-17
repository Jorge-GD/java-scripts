# probar-lib-gh.ps1 - Pruebas de lib/gh.ps1 (contrato 5.9): gh solo en lectura, por una lista blanca. Solo ASCII.
param([string]$Dir = '', [string]$Solo = '', [switch]$Conservar)
. (Join-Path $PSScriptRoot 'comun-pruebas.ps1')

# ============================== AYUDAS DE ESTE BANCO ==============================
function Captura([scriptblock]$Bloque) {
  try { [void](Invoke-Command -ScriptBlock $Bloque); return $null }
  catch { return $_ }
}

# Los argumentos de cada llamada que llego al falso, cada una como un texto.
function Get-LlamadasGh($Esc) { return @(Lee-Registro $Esc 'gh' | ForEach-Object { @($_.argumentos) -join ' ' }) }

function Escribe-ChecksJson($Esc, [string]$Nombre, [string]$Json) {
  Escribe $Esc.Raiz $Nombre $Json
  return (Join-Ruta $Esc.Raiz $Nombre)
}

$casos = [ordered]@{
  'GHL-01 las 6 ordenes permitidas llegan al falso con sus argumentos' = {
    $esc = Nuevo-Escenario
    $ordenes = @(
      '--version',
      'auth status',
      'pr view 12 --json title,state -R dueno/repo',
      'pr checks 12 --json name,bucket,link -R dueno/repo',
      'run view 345 --log-failed -R dueno/repo',
      'run view 345 --log-failed --job 678 -R dueno/repo',
      'repo view --json name,defaultBranchRef -R dueno/repo',
      'pr view 12 --json title',
      'pr checks 12 --json name,bucket',
      'run view 345 --log-failed',
      'repo view --json name')
    foreach ($o in $ordenes) {
      $r = Invoke-Gh -Argumentos @($o -split ' ')
      Igual ("codigo de gh $o") 0 $r.Codigo
    }
    $llamadas = @(Get-LlamadasGh $esc)
    Igual 'todas llegaron al falso' $ordenes.Count $llamadas.Count
    for ($i = 0; $i -lt $ordenes.Count; $i++) { Igual ('argumentos ' + ($i + 1)) $ordenes[$i] $llamadas[$i] }
    $sesion = Invoke-Gh -Argumentos @('auth', 'status')
    Comprueba 'devuelve la salida del falso' ($sesion.Salida -match 'Logged in') $sesion.Salida
    Comprueba 'Texto lleva la salida' ($sesion.Texto -match 'Logged in') $sesion.Texto
  }

  'GHL-02 pr create, merge, api, --web y run rerun: codigo 9 y 0 llamadas al falso' = {
    $esc = Nuevo-Escenario
    $malas = @(
      @('pr', 'create', '--title', 'x'),
      @('pr', 'merge', '1'),
      @('pr', 'edit', '1', '--title', 'x'),
      @('pr', 'comment', '1', '--body', 'x'),
      @('api', 'repos/dueno/repo'),
      @('pr', 'checks', '1', '--web'),
      @('pr', 'view', '1', '--json', 'title', '--web'),
      @('pr', 'view', '1', '--json', 'title', '--jq', '.title'),
      @('pr', 'view', 'abc', '--json', 'title'),
      @('pr', 'view', '1'),
      @('pr', 'checks', '1', '--json', 'name', '-R', 'dueno'),
      @('pr', 'checks', '1', '--json', 'name', '-R', 'dueno/repo', '-R', 'otro/repo'),
      @('run', 'rerun', '5'),
      @('run', 'view', '5'),
      @('run', 'view', '5', '--log-failed', '--web'),
      @('run', 'view', '5', '--log-failed', '--job', 'x'),
      @('repo', 'view', 'dueno/repo'),
      @('repo', 'delete', 'dueno/repo'),
      @('auth', 'status', '--show-token'),
      @('auth', 'login'),
      @('--version', '--help'),
      @('issue', 'list'),
      @())
    foreach ($m in $malas) {
      $e = Captura { Invoke-Gh -Argumentos $m }
      $nombre = (@($m) -join ' ')
      if ($null -eq $e) { Comprueba ("'gh $nombre' da 9") $false 'no dio error'; continue }
      Igual ("codigo de 'gh $nombre'") 9 (Get-CodigoKit $e)
    }
    Igual 'ninguna llego al falso' 0 @(Get-LlamadasGh $esc).Count
  }

  'GHL-03 un bucket en fail da rojo con codigo 0; no checks reported da sin-checks' = {
    $esc = Nuevo-Escenario
    $rojo = Escribe-ChecksJson $esc 'rojo.json' '[{"name":"build","state":"FAILURE","bucket":"fail","link":"https://example.invalid/actions/runs/11/job/22","workflow":"ci"},{"name":"tests","state":"SUCCESS","bucket":"pass","link":"","workflow":"ci"}]'
    $verde = Escribe-ChecksJson $esc 'verde.json' '[{"name":"build","state":"SUCCESS","bucket":"pass","link":"","workflow":"ci"},{"name":"lint","state":"SKIPPED","bucket":"skipping","link":"","workflow":"ci"}]'
    $espera = Escribe-ChecksJson $esc 'espera.json' '[{"name":"build","state":"PENDING","bucket":"pending","link":"","workflow":"ci"},{"name":"tests","state":"SUCCESS","bucket":"pass","link":"","workflow":"ci"}]'
    $mezcla = Escribe-ChecksJson $esc 'mezcla.json' '[{"name":"build","state":"PENDING","bucket":"pending","link":"","workflow":"ci"},{"name":"tests","state":"FAILURE","bucket":"fail","link":"","workflow":"ci"}]'
    $cancel = Escribe-ChecksJson $esc 'cancel.json' '[{"name":"build","state":"CANCELLED","bucket":"cancel","link":"","workflow":"ci"}]'
    $vacio = Escribe-ChecksJson $esc 'vacio.json' '[]'
    $uno = Escribe-ChecksJson $esc 'uno.json' '[{"name":"build","state":"SUCCESS","bucket":"pass","link":"","workflow":"ci"}]'
    $env:FALSO_GH = (@("checks:$rojo", "checks:$verde", "checks:$espera", "checks:$mezcla", "checks:$cancel", 'sin-checks', "checks:$vacio", "checks:$uno") -join ',')
    $r1 = Get-ChecksPr -Pr 7 -RepoGh 'dueno/repo'
    Igual 'un fail: rojo' 'rojo' $r1.Estado
    Igual 'trae los 2 checks' 2 @($r1.Checks).Count
    Igual 'con su nombre y su bucket' 'build/fail' (($r1.Checks | Select-Object -First 1 | ForEach-Object { $_.name + '/' + $_.bucket }))
    $r2 = Get-ChecksPr -Pr 7 -RepoGh 'dueno/repo'
    Igual 'pass y skipping: verde' 'verde' $r2.Estado
    $r3 = Get-ChecksPr -Pr 7 -RepoGh 'dueno/repo'
    Igual 'un pending: pendiente' 'pendiente' $r3.Estado
    $r4 = Get-ChecksPr -Pr 7 -RepoGh 'dueno/repo'
    Igual 'pending y fail: rojo' 'rojo' $r4.Estado
    $r5 = Get-ChecksPr -Pr 7 -RepoGh 'dueno/repo'
    Igual 'un cancel: rojo' 'rojo' $r5.Estado
    $r6 = Get-ChecksPr -Pr 7 -RepoGh 'dueno/repo'
    Igual 'codigo 1 con no checks reported: sin-checks' 'sin-checks' $r6.Estado
    Igual 'sin-checks no trae checks' 0 @($r6.Checks).Count
    $r7 = Get-ChecksPr -Pr 7 -RepoGh 'dueno/repo'
    Igual 'una lista vacia: sin-checks' 'sin-checks' $r7.Estado
    $r8 = Get-ChecksPr -Pr 7
    Igual 'un solo check verde' 'verde' $r8.Estado
    $llamadas = @(Get-LlamadasGh $esc)
    Igual 'pide los campos con -R' 'pr checks 7 --json name,state,bucket,link,workflow -R dueno/repo' $llamadas[0]
    Igual 'sin RepoGh no pone -R' 'pr checks 7 --json name,state,bucket,link,workflow' $llamadas[7]
    $e = Captura { Get-ChecksPr -Pr 'x1' -RepoGh 'dueno/repo' }
    Igual 'una PR que no es un numero da 2' 2 (Get-CodigoKit $e)
    $e2 = Captura { Get-ChecksPr -Pr 7 -RepoGh 'dueno' }
    Igual 'un RepoGh que no es dueno/repo da 2' 2 (Get-CodigoKit $e2)
  }

  'GHL-04 gh sin sesion en pr checks da el codigo 3 con el texto de gh' = {
    $esc = Nuevo-Escenario
    $env:FALSO_GH = 'sin-sesion'
    $e = Captura { Get-ChecksPr -Pr 7 -RepoGh 'dueno/repo' }
    Igual 'sin sesion: 3' 3 (Get-CodigoKit $e)
    Comprueba 'el mensaje lleva lo que dijo gh' ($e.Exception.Message -match 'not logged') $e.Exception.Message
    $sin = Invoke-Gh -Argumentos @('auth', 'status')
    Igual 'Invoke-Gh no lanza con codigo 1: lo devuelve' 1 $sin.Codigo
    Comprueba 'y deja el error aparte' ($sin.Errores -match 'not logged') $sin.Errores
  }
}

Invoke-Banco $casos
