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
  'GHL-05 con codigo 0 mandan los bucket aunque un nombre diga no checks reported; un JSON de error con codigo 1 da 3; sin bucket es pendiente' = {
    $esc = Nuevo-Escenario
    $raro = Escribe-ChecksJson $esc 'raro.json' '[{"name":"no checks reported","state":"FAILURE","bucket":"fail","link":"","workflow":"ci"}]'
    $errorJson = Escribe-ChecksJson $esc 'error.json' '{"message":"HTTP 502: Bad Gateway"}'
    $sinBucket = Escribe-ChecksJson $esc 'sin-bucket.json' '[{"name":"build","state":"QUEUED","link":"","workflow":"ci"}]'
    $verdeYSin = Escribe-ChecksJson $esc 'verde-sin.json' '[{"name":"a","state":"SUCCESS","bucket":"pass"},{"name":"b","state":"QUEUED"}]'
    $rojoYSin = Escribe-ChecksJson $esc 'rojo-sin.json' '[{"name":"a","state":"FAILURE","bucket":"fail"},{"name":"b","state":"QUEUED"}]'
    $espera = Escribe-ChecksJson $esc 'espera.json' '[{"name":"a","state":"PENDING","bucket":"pending"}]'
    $rojo = Escribe-ChecksJson $esc 'rojo.json' '[{"name":"a","state":"FAILURE","bucket":"fail"}]'
    $objeto = Escribe-ChecksJson $esc 'objeto.json' '{"name":"a","bucket":"pass"}'
    $env:FALSO_GH = (@("checks-cod:0:$raro", "checks-cod:1:$errorJson", "checks-cod:0:$sinBucket", "checks-cod:0:$verdeYSin", "checks-cod:0:$rojoYSin", "checks-cod:8:$espera", "checks-cod:1:$rojo", "checks-cod:0:$objeto", 'sin-checks') -join ',')
    $r1 = Get-ChecksPr -Pr 7 -RepoGh 'dueno/repo'
    Igual 'codigo 0 con un fail cuyo nombre dice no checks reported: rojo' 'rojo' $r1.Estado
    Igual 'y trae el check' 1 @($r1.Checks).Count
    $e2 = Captura { Get-ChecksPr -Pr 7 -RepoGh 'dueno/repo' }
    Igual 'un JSON de error con codigo 1: 3' 3 (Get-CodigoKit $e2)
    $r3 = Get-ChecksPr -Pr 7 -RepoGh 'dueno/repo'
    Igual 'un check sin bucket: pendiente' 'pendiente' $r3.Estado
    Igual 'y sigue contando el check' 1 @($r3.Checks).Count
    $r4 = Get-ChecksPr -Pr 7 -RepoGh 'dueno/repo'
    Igual 'un pass y otro sin bucket: pendiente' 'pendiente' $r4.Estado
    $r5 = Get-ChecksPr -Pr 7 -RepoGh 'dueno/repo'
    Igual 'un fail y otro sin bucket: rojo' 'rojo' $r5.Estado
    $r6 = Get-ChecksPr -Pr 7 -RepoGh 'dueno/repo'
    Igual 'codigo 8 con un pending: pendiente' 'pendiente' $r6.Estado
    $r7 = Get-ChecksPr -Pr 7 -RepoGh 'dueno/repo'
    Igual 'codigo 1 con una lista que trae un fail: rojo' 'rojo' $r7.Estado
    $e8 = Captura { Get-ChecksPr -Pr 7 -RepoGh 'dueno/repo' }
    Igual 'un objeto suelto en vez de una lista: 3' 3 (Get-CodigoKit $e8)
    $r9 = Get-ChecksPr -Pr 7 -RepoGh 'dueno/repo'
    Igual 'codigo 1 con no checks reported: sin-checks' 'sin-checks' $r9.Estado
  }

  'GHL-06 la lista blanca es exacta: -R solo donde cabe, sin saltos de linea y con anclas \z' = {
    $esc = Nuevo-Escenario
    $nl = "`n"
    $malas = @(
      @('auth', 'status', '-R', 'dueno/repo'),
      @('--version', '-R', 'dueno/repo'),
      @('pr', 'view', '12', '--json', ('title' + $nl)),
      @('pr', 'view', ('12' + $nl), '--json', 'title'),
      @('pr', 'checks', '12', '--json', ('name,bucket' + $nl)),
      @('pr', 'checks', '12', '--json', 'name,bucket', '-R', ('dueno/repo' + $nl)),
      @('run', 'view', '5', ('--log-failed' + $nl)),
      @('run', 'view', '5', '--log-failed', '--job', ('7' + $nl)),
      @('repo', 'view', '--json', ('name' + $nl)),
      @('auth', ('status' + $nl)),
      @(('--version' + $nl)),
      @('pr', 'view', '12', '--json', 'title', "-R$nl"))
    foreach ($m in $malas) {
      $e = Captura { Invoke-Gh -Argumentos $m }
      $nombre = ((@($m) -join ' ') -replace "`n", '<LF>')
      if ($null -eq $e) { Comprueba ("'gh $nombre' da 9") $false 'no dio error'; continue }
      Igual ("codigo de 'gh $nombre'") 9 (Get-CodigoKit $e)
    }
    Igual 'ninguna llego al falso' 0 @(Get-LlamadasGh $esc).Count
    foreach ($ok in @('pr view 12 --json title -R dueno/repo', 'pr checks 12 --json name -R dueno/repo', 'run view 5 --log-failed -R dueno/repo', 'repo view --json name -R dueno/repo')) {
      $r = Invoke-Gh -Argumentos @($ok -split ' ')
      Igual ("'gh $ok' sigue valiendo") 0 $r.Codigo
    }
  }
}

Invoke-Banco $casos
