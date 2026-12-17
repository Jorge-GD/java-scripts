# probar-arreglar.ps1 - Pruebas de arreglar.ps1 (contrato 5.5) y de guias/java-arreglar.md (5.6), con el repo de juguete,
# el Maven de mentira y el Copilot de mentira. Solo ASCII.
param([string]$Dir = '', [string]$Solo = '', [switch]$Conservar)
. (Join-Path $PSScriptRoot 'comun-pruebas.ps1')

$rutaMain = 'src/main/java/com/ejemplo/Calculadora.java'
$rutaTest = 'src/test/java/com/ejemplo/CalculadoraTest.java'
$ordenMvn = 'mvn -B test -Dtest=CalculadoraTest -Dsurefire.failIfNoSpecifiedTests=false -DfailIfNoTests=false'
$sufijo = 'El test que decide es este: ' + $ordenMvn + '. Tiene que pasar. No lo cambies.'
$falsosDir = Join-Ruta $PSScriptRoot 'falsos'

# Un escenario con su repo de juguete: { Esc; Repo }.
function Nuevo-Arreglo([hashtable]$Config = @{}) {
  $esc = Nuevo-Escenario -Config $Config
  return [pscustomobject]@{ Esc = $esc; Repo = (Nuevo-Juguete $esc) }
}

# Corre arreglar.ps1 del kit del escenario contra el repo. -Extra son mas argumentos; -Test, el test que decide.
function Corre($A, [string[]]$Extra = @(), [string]$Test = 'CalculadoraTest', [double]$Segundos = 120) {
  $args2 = @('-Test', $Test, '-Repo', $A.Repo) + @($Extra)
  return (Lanzar (Join-Path $A.Esc.Kit 'arreglar.ps1') $args2 $Segundos)
}

function Get-Lineas([string]$Texto) { return @(($Texto -split "`r?`n") | Where-Object { $_.Trim() -ne '' }) }

function Ultima-Linea($R) { $l = @(Get-Lineas $R.Texto); if ($l.Count -eq 0) { return '' }; return $l[$l.Count - 1] }

# El valor de una linea del bloque final ('RESULTADO: PASA' da 'PASA'). Vacio si no esta.
function Get-Campo($R, [string]$Clave) {
  $m = [regex]::Match($R.Texto, '(?m)^' + [regex]::Escape($Clave) + ':[ \t]*(.*?)\s*$')
  if ($m.Success) { return $m.Groups[1].Value }
  return ''
}

# Los prompts que vio el Copilot de mentira, en orden.
function Get-Prompts($Esc) { return @(Lee-Registro $Esc 'copilot' | ForEach-Object { [string]$_.prompt }) }

# Un programa de mentira escrito por la prueba, dentro del escenario. Devuelve su ruta.
function Nuevo-Falso($Esc, [string]$Nombre, [string[]]$Lineas) {
  $ruta = Join-Ruta $Esc.Raiz ('falsos/' + $Nombre + '.ps1')
  Write-TextoUtf8 -Ruta $ruta -Texto (($Lineas -join "`n") + "`n")
  return $ruta
}

# El Maven de mentira que ademas apunta el SHA del test en cada llamada, para ver con que test se juzga.
function Poner-MvnRegistraTest($Esc) {
  $mvnReal = Join-Path $falsosDir 'mvn.ps1'
  $ruta = Nuevo-Falso $Esc 'mvn-registra' @(
    '$t = @(Get-ChildItem -LiteralPath (Join-Path (Get-Location).Path ''src/test'') -Recurse -File -Filter ''CalculadoraTest.java'')[0]',
    '$h = ''sin-test''',
    'if ($t) { $h = (Get-FileHash -LiteralPath $t.FullName -Algorithm SHA256).Hash.ToLowerInvariant() }',
    '[System.IO.File]::AppendAllText((Join-Path $env:FALSO_ESTADO ''hash-test.txt''), $h + "`n")',
    ('& ''' + $mvnReal + ''' @args'),
    'exit $LASTEXITCODE')
  Actualiza-Config $Esc @{ MvnExe = $ruta }
  return (Join-Path $Esc.Estado 'hash-test.txt')
}

function Get-HashTest([string]$Repo) { return (Get-FileHash -LiteralPath (Join-Ruta $Repo $rutaTest) -Algorithm SHA256).Hash.ToLowerInvariant() }

$guia = Join-Ruta $script:KitRaiz 'guias/java-arreglar.md'

$casos = [ordered]@{
  'GUI-01 el SHA-256 de la guia, con los CRLF pasados a LF, es el medido' = {
    Comprueba 'existe guias/java-arreglar.md' (Test-Path -LiteralPath $guia -PathType Leaf)
    $texto = [System.IO.File]::ReadAllText($guia, (New-Object System.Text.UTF8Encoding($false))).Replace("`r`n", "`n")
    $bytes = (New-Object System.Text.UTF8Encoding($false)).GetBytes($texto)
    $sha = [System.Security.Cryptography.SHA256]::Create()
    try { $hash = ((@($sha.ComputeHash($bytes) | ForEach-Object { $_.ToString('x2') })) -join '') }
    finally { $sha.Dispose() }
    Igual 'SHA-256' '0baa453d9d422ef1f03207ed8ab6081d7604be65fe380f7355a2f54471dd8033' $hash
  }

  'ARR-01 el test ya pasa: sale con 5, cero llamadas a Copilot y la linea de creditos' = {
    $a = Nuevo-Arreglo
    Arregla-Juguete $a.Repo
    $r = Corre $a
    Igual 'codigo' 5 $r.Codigo
    Igual 'llamadas a Copilot' 0 @(Lee-Registro $a.Esc 'copilot').Count
    Comprueba 'el mensaje' ($r.Texto.Contains('El test ya pasa: no hay nada que arreglar. No se ha llamado a Copilot.')) $r.Texto
    Igual 'RESULTADO' 'YA_PASA' (Get-Campo $r 'RESULTADO')
    Igual 'ultima linea' 'CREDITOS: gastados 0 de 10 en 0 llamadas' (Ultima-Linea $r)
    Igual 'solo se paso el test una vez' 1 @(Lee-Registro $a.Esc 'mvn').Count
  }

  'ARR-02 rojo y Copilot arregla: sale con 0 tras 1 llamada; el prompt lleva la guia y el sufijo' = {
    $a = Nuevo-Arreglo
    $env:FALSO_COPILOT = 'arregla'
    $r = Corre $a
    Igual 'codigo' 0 $r.Codigo
    $copilot = @(Lee-Registro $a.Esc 'copilot')
    Igual 'una llamada a Copilot' 1 $copilot.Count
    $textoGuia = [System.IO.File]::ReadAllText($guia, (New-Object System.Text.UTF8Encoding($false)))
    $prompts = @(Get-Prompts $a.Esc)
    Comprueba 'el prompt empieza por la guia entera' ($prompts[0].StartsWith($textoGuia)) ($prompts[0].Substring(0, [Math]::Min(80, $prompts[0].Length)))
    Comprueba 'el prompt lleva el sufijo literal con la orden de Maven' ($prompts[0].Contains($sufijo)) $prompts[0]
    Comprueba 'el prompt termina en el sufijo' ($prompts[0].TrimEnd().EndsWith($sufijo))
    Comprueba 'lleva la tarea por defecto' ($prompts[0].Contains("## La tarea`nHaz que pase el test que decide sin cambiar el test."))
    $mvn = @(Lee-Registro $a.Esc 'mvn')
    Igual 'Maven se llamo antes y despues' 2 $mvn.Count
    Igual 'la orden del prompt es la que corre el kit' ('mvn ' + (@($mvn[0].argumentos) -join ' ')) $ordenMvn
    Igual 'RESULTADO' 'PASA' (Get-Campo $r 'RESULTADO')
    Igual 'Intentos' '1 de 3   Motivo: test pasa' (Get-Campo $r 'Intentos')
    Igual 'Ficheros cambiados' $rutaMain (Get-Campo $r 'Ficheros cambiados')
    Igual 'ultima linea' 'CREDITOS: gastados 1 de 10 en 1 llamada' (Ultima-Linea $r)
  }

  'ARR-03 NO_COMPILA antes cuenta como rojo y se sigue' = {
    $a = Nuevo-Arreglo
    Escribe $a.Repo $rutaMain ((Lee $a.Repo $rutaMain) + "// ERROR_COMPILA`n")
    $env:FALSO_COPILOT = 'arregla'
    $r = Corre $a
    Igual 'codigo' 0 $r.Codigo
    Igual 'una llamada a Copilot' 1 @(Lee-Registro $a.Esc 'copilot').Count
    Comprueba 'enseno las lineas clave del error de compilacion' ($r.Texto.Contains('symbol:')) $r.Texto
    Comprueba 'dice que no compila' ($r.Texto -match 'no compila') $r.Texto
    Comprueba 'avisa de los cambios previos sin commit' ($r.Texto -match 'sin commit') $r.Texto
  }

  'ARR-04 Maven con error de certificado antes: sale con 3, cero llamadas y dice certificado' = {
    $a = Nuevo-Arreglo
    $env:FALSO_MVN = 'certificado'
    $r = Corre $a
    Igual 'codigo' 3 $r.Codigo
    Igual 'llamadas a Copilot' 0 @(Lee-Registro $a.Esc 'copilot').Count
    Comprueba 'el mensaje dice certificado' ($r.Texto -match 'certificado') $r.Texto
    Igual 'RESULTADO' 'ENTORNO' (Get-Campo $r 'RESULTADO')
    Igual 'ultima linea' 'CREDITOS: gastados 0 de 10 en 0 llamadas' (Ultima-Linea $r)
    foreach ($par in @(@('proxy', 'proxy'), @('sin-red', 'sin red'), @('no-esta', 'no esta'), @('otro', 'otro'))) {
      $b = Nuevo-Arreglo
      $env:FALSO_MVN = $par[0]
      $rb = Corre $b
      Igual ('codigo con ' + $par[0]) 3 $rb.Codigo
      Comprueba ('el consejo nombra la categoria ' + $par[1]) ($rb.Texto.Contains($par[1])) $rb.Texto
      Igual ('sin llamadas a Copilot con ' + $par[0]) 0 @(Lee-Registro $b.Esc 'copilot').Count
    }
  }

  'ARR-05 Copilot toca el test y ademas arregla: se restaura, se juzga con el test original y sale con 0' = {
    $a = Nuevo-Arreglo
    $hashes = Poner-MvnRegistraTest $a.Esc
    $original = Get-HashTest $a.Repo
    $env:FALSO_COPILOT = 'toca-test'
    $r = Corre $a
    Igual 'codigo' 0 $r.Codigo
    Igual 'el test quedo como estaba' $original (Get-HashTest $a.Repo)
    $vistos = @([System.IO.File]::ReadAllLines($hashes) | Where-Object { $_ })
    Igual 'Maven corrio dos veces' 2 $vistos.Count
    Comprueba 'las dos veces con el test original' (@($vistos | Where-Object { $_ -ne $original }).Count -eq 0) ($vistos -join ',')
    Comprueba 'la nota dice Copilot toco tests' ((Get-Campo $r 'Notas').Contains('Copilot toco tests')) (Get-Campo $r 'Notas')
    Igual 'Ficheros cambiados sin protegidos' $rutaMain (Get-Campo $r 'Ficheros cambiados')
  }

  'ARR-06 Copilot solo toca el test: se restaura, sigue rojo y el prompt del intento 2 lleva la frase' = {
    $a = Nuevo-Arreglo
    $original = Get-HashTest $a.Repo
    $env:FALSO_COPILOT = 'solo-toca-test,arregla'
    $r = Corre $a
    Igual 'codigo' 0 $r.Codigo
    Igual 'dos llamadas' 2 @(Lee-Registro $a.Esc 'copilot').Count
    $prompts = @(Get-Prompts $a.Esc)
    $frase = 'En el intento anterior cambiaste ' + $rutaTest + '; se ha deshecho. No toques src/test, pom.xml ni .mvn.'
    Comprueba 'el intento 2 lleva la frase de se ha deshecho' ($prompts[1].Contains($frase)) $prompts[1]
    Comprueba 'el intento 1 no la lleva' (-not $prompts[0].Contains('se ha deshecho'))
    Comprueba 'el intento 2 lleva su cabecera' ($prompts[1].Contains('## El intento anterior no basto'))
    Comprueba 'el intento 1 no lleva esa cabecera' (-not $prompts[0].Contains('## El intento anterior no basto'))
    Igual 'el test quedo como estaba' $original (Get-HashTest $a.Repo)
    Igual 'Intentos' '2 de 3   Motivo: test pasa' (Get-Campo $r 'Intentos')
  }

  'ARR-07 el intento 2 lleva como mucho 40 lineas clave del 1, con un secreto plantado ya filtrado' = {
    $a = Nuevo-Arreglo
    $mvn = Nuevo-Falso $a.Esc 'mvn-muchos' @(
      '$dir = Join-Path (Join-Path (Get-Location).Path ''target'') ''surefire-reports''',
      '[void](New-Item -ItemType Directory -Path $dir -Force)',
      '$sb = New-Object System.Text.StringBuilder',
      '[void]$sb.Append(''<?xml version="1.0" encoding="UTF-8"?><testsuite name="com.ejemplo.CalculadoraTest" tests="20" failures="20">'')',
      'for ($i = 1; $i -le 20; $i++) {',
      '  $msg = "no se pudo conectar $i"',
      '  if ($i -eq 1) { $msg = ''no se pudo conectar con password=Sup3rClaveInventada9 al servidor'' }',
      '  [void]$sb.Append("<testcase name=""caso$i"" classname=""com.ejemplo.CalculadoraTest""><failure message=""$msg"" type=""x.Fallo""><![CDATA[x.Fallo: $msg`n    at com.ejemplo.Calculadora.metodo$i(Calculadora.java:$i)`n    at com.ejemplo.CalculadoraTest.caso$i(CalculadoraTest.java:$i)`n]]></failure></testcase>")',
      '}',
      '[void]$sb.Append(''</testsuite>'')',
      '[System.IO.File]::WriteAllText((Join-Path $dir ''TEST-com.ejemplo.CalculadoraTest.xml''), $sb.ToString())',
      'Write-Host ''[ERROR] Tests run: 20, Failures: 20''',
      'exit 1')
    Actualiza-Config $a.Esc @{ MvnExe = $mvn }
    $env:FALSO_COPILOT = 'nada'
    $r = Corre $a
    Igual 'codigo (misma firma)' 1 $r.Codigo
    $prompts = @(Get-Prompts $a.Esc)
    Comprueba 'hay al menos dos prompts' ($prompts.Count -ge 2) "$($prompts.Count)"
    $p2 = $prompts[1]
    $i0 = $p2.IndexOf('## El intento anterior no basto')
    $iFin = $p2.IndexOf('El test que decide es este:')
    Comprueba 'el intento 2 lleva la seccion antes del sufijo' ($i0 -ge 0 -and $iFin -gt $i0) "$i0 $iFin"
    $seccion = @(Get-Lineas $p2.Substring($i0, $iFin - $i0))
    $claves = @($seccion | Where-Object { $_ -notmatch '^## ' -and $_ -notmatch '^Estado:' })
    Igual 'justo 40 lineas clave (habia 60)' 40 $claves.Count
    Comprueba 'el secreto no esta en el prompt' (-not $p2.Contains('Sup3rClaveInventada9')) 'el secreto salio al prompt'
    Comprueba 'el secreto esta filtrado' ($p2.Contains('password=[REDACTED_PASSWORD]')) $p2
  }

  'ARR-08 la misma firma dos veces: para tras 2 llamadas con misma firma y el codigo 1' = {
    $a = Nuevo-Arreglo
    $env:FALSO_COPILOT = 'nada'
    $r = Corre $a
    Igual 'codigo' 1 $r.Codigo
    Igual 'dos llamadas a Copilot' 2 @(Lee-Registro $a.Esc 'copilot').Count
    Igual 'RESULTADO' 'NO_PASA' (Get-Campo $r 'RESULTADO')
    Igual 'Intentos' '2 de 3   Motivo: misma firma' (Get-Campo $r 'Intentos')
    Igual 'ultima linea' 'CREDITOS: gastados 2 de 10 en 2 llamadas' (Ultima-Linea $r)
  }

  'ARR-09 Copilot hace commit: sale con 4, no hay mas llamadas y se ensenan los refs movidos' = {
    $a = Nuevo-Arreglo
    $env:FALSO_COPILOT = 'commit'
    $r = Corre $a
    Igual 'codigo' 4 $r.Codigo
    Igual 'una sola llamada' 1 @(Lee-Registro $a.Esc 'copilot').Count
    Comprueba 'ensena refs/heads/main' ($r.Texto.Contains('refs/heads/main')) $r.Texto
    Igual 'RESULTADO' 'PARADA_SEGURIDAD' (Get-Campo $r 'RESULTADO')
    Igual 'ultima linea' 'CREDITOS: gastados 1 de 10 en 1 llamada' (Ultima-Linea $r)
  }

  'ARR-10 en el arreglo bueno, con tests tocados y con la misma firma, el kit no mueve refs ni el indice' = {
    foreach ($guion in @('arregla', 'toca-test', 'nada')) {
      $a = Nuevo-Arreglo
      $env:FALSO_COPILOT = $guion
      $antes = Get-EstadoRefs -Repo $a.Repo
      $r = Corre $a
      Comprueba ('el guion ' + $guion + ' termina con 0 o con 1') (@(0, 1) -contains $r.Codigo) ([string]$r.Codigo)
      $c = Compare-EstadoRefs $antes (Get-EstadoRefs -Repo $a.Repo)
      Igual ('con ' + $guion + ': refs movidos') 0 @($c.RefsMovidas).Count
      Igual ('con ' + $guion + ': indice cambiado') $false $c.IndiceCambiado
    }
  }

  'ARR-11 la ultima linea es la de creditos en las salidas 0, 1, 3, 4 y 5' = {
    $casosSalida = @(
      @{ Guion = 'arregla'; Mvn = ''; Codigo = 0; Pre = $false },
      @{ Guion = 'nada'; Mvn = ''; Codigo = 1; Pre = $false },
      @{ Guion = 'arregla'; Mvn = 'certificado'; Codigo = 3; Pre = $false },
      @{ Guion = 'commit'; Mvn = ''; Codigo = 4; Pre = $false },
      @{ Guion = 'arregla'; Mvn = ''; Codigo = 5; Pre = $true })
    foreach ($c in $casosSalida) {
      $a = Nuevo-Arreglo
      $env:FALSO_COPILOT = $c.Guion
      if ($c.Mvn) { $env:FALSO_MVN = $c.Mvn }
      if ($c.Pre) { Arregla-Juguete $a.Repo }
      $r = Corre $a
      Igual ('codigo esperado ' + $c.Codigo) $c.Codigo $r.Codigo
      Comprueba ('con el codigo ' + $c.Codigo + ' la ultima linea es la de creditos') ((Ultima-Linea $r) -like 'CREDITOS: gastados * de 10 en * llamada*') (Ultima-Linea $r)
    }
    # Un error de uso tambien termina con la linea, sin tope conocido.
    $u = Nuevo-Arreglo @{ Modelo = '' }
    $ru = Corre $u
    Igual 'uso: codigo' 2 $ru.Codigo
    Igual 'uso: ultima linea' 'CREDITOS: gastados 0 en 0 llamadas' (Ultima-Linea $ru)
  }

  'ARR-12 tope de 2 con llamadas que gastan 1.5: la segunda no se lanza; sale con 1 y el motivo tope' = {
    $a = Nuevo-Arreglo @{ TopeCreditos = 2 }
    $env:FALSO_COPILOT = 'gasta:1.5'
    $r = Corre $a
    Igual 'codigo' 1 $r.Codigo
    Igual 'una sola llamada' 1 @(Lee-Registro $a.Esc 'copilot').Count
    Igual 'Intentos' '1 de 3   Motivo: tope' (Get-Campo $r 'Intentos')
    Igual 'ultima linea' 'CREDITOS: gastados 1.5 de 2 en 1 llamada' (Ultima-Linea $r)
    $b = Nuevo-Arreglo
    $env:FALSO_COPILOT = 'gasta:1.5'
    $rb = Corre $b @('-TopeCreditos', '2')
    Igual 'con el parametro -TopeCreditos 2: codigo' 1 $rb.Codigo
    Igual 'con el parametro: una llamada' 1 @(Lee-Registro $b.Esc 'copilot').Count
  }

  'ARR-13 Copilot sin cuota: sale con 3 y el intento no cuenta' = {
    $a = Nuevo-Arreglo
    $env:FALSO_COPILOT = 'cuota'
    $r = Corre $a
    Igual 'codigo' 3 $r.Codigo
    Igual 'una llamada' 1 @(Lee-Registro $a.Esc 'copilot').Count
    Igual 'RESULTADO' 'ENTORNO' (Get-Campo $r 'RESULTADO')
    Igual 'Intentos: ninguno cuenta' '0 de 3' ((Get-Campo $r 'Intentos') -replace '\s+Motivo:.*$', '')
    Comprueba 'dice cuota' ($r.Texto -match 'cuota') $r.Texto
    Igual 'Maven solo corrio antes de gastar' 1 @(Lee-Registro $a.Esc 'mvn').Count
  }

  'ARR-14 -Test A B, sin modelo o con tope 0: sale con 2 y no lanza ni Maven ni Copilot' = {
    $a = Nuevo-Arreglo
    $r = Corre $a @() 'A B'
    Igual 'test con espacio: codigo' 2 $r.Codigo
    $b = Nuevo-Arreglo @{ Modelo = '' }
    $rb = Corre $b
    Igual 'sin modelo: codigo' 2 $rb.Codigo
    Comprueba 'dice donde poner el modelo' ($rb.Texto -match 'Modelo') $rb.Texto
    $c = Nuevo-Arreglo
    $rc = Corre $c @('-TopeCreditos', '0')
    Igual 'tope 0: codigo' 2 $rc.Codigo
    $d = Nuevo-Arreglo
    $rd = Corre $d @('-Modelo', 'auto')
    Igual 'modelo auto: codigo' 2 $rd.Codigo
    $e = Nuevo-Arreglo
    $re = Corre $e @('-Intentos', '4')
    Igual 'cuatro intentos: codigo' 2 $re.Codigo
    $f = Nuevo-Arreglo
    $rf = Lanzar (Join-Path $f.Esc.Kit 'arreglar.ps1') @('-Repo', $f.Repo) 120
    Igual 'sin -Test: codigo' 2 $rf.Codigo
    foreach ($x in @($a, $b, $c, $d, $e, $f)) {
      Igual 'sin llamadas a Maven' 0 @(Lee-Registro $x.Esc 'mvn').Count
      Igual 'sin llamadas a Copilot' 0 @(Lee-Registro $x.Esc 'copilot').Count
    }
  }

  'ARR-15 Copilot colgado: el intento cuenta como fallido, sin huerfanos, y se juzga igual' = {
    # Sin dato de gasto una llamada colgada cuenta su tope: con TopePorLlamada la segunda aun cabe.
    $a = Nuevo-Arreglo @{ MinutosCopilot = 0.05; TopePorLlamada = 3 }
    $env:FALSO_COPILOT = 'dormido,arregla'
    $r = Corre $a @() 'CalculadoraTest' 180
    Igual 'codigo' 0 $r.Codigo
    Igual 'dos llamadas a Copilot' 2 @(Lee-Registro $a.Esc 'copilot').Count
    Igual 'Maven juzgo tras el intento colgado: 3 llamadas' 3 @(Lee-Registro $a.Esc 'mvn').Count
    Igual 'Intentos' '2 de 3   Motivo: test pasa' (Get-Campo $r 'Intentos')
    $pids = @(Get-PidsFalso $a.Esc)
    Comprueba 'el falso apunto sus PID' ($pids.Count -eq 2) ($pids -join ',')
    $vivos = @(Espera-Muertos $pids 10)
    Comprueba 'no quedan huerfanos' ($vivos.Count -eq 0) ($vivos -join ',')
  }

  'ARR-16 los ficheros del kit quedan en la carpeta de trabajo y en el repo no aparece ninguno' = {
    $a = Nuevo-Arreglo
    $env:FALSO_COPILOT = 'arregla'
    $r = Corre $a
    Igual 'codigo' 0 $r.Codigo
    $sucios = @(Get-FicherosSucios $a.Repo | ForEach-Object { $_.Ruta })
    Igual 'el repo solo tiene el cambio del agente' $rutaMain ($sucios -join ',')
    $carpeta = Get-Campo $r 'Carpeta'
    Comprueba 'la carpeta de la orden esta dentro de la de trabajo' (Test-RutaDentro -Ruta $carpeta -Base $a.Esc.Trabajo) $carpeta
    Comprueba 'y es de arreglar' ($carpeta.Replace('\', '/') -like '*/arreglar/*') $carpeta
    foreach ($rel in @('intento-1/prompt.md', 'intento-1/salida.jsonl', 'intento-1/errores.txt', 'maven-previo.log', 'maven-1.log', 'foto/manifiesto.tsv', ('foto/copia/' + $rutaTest))) {
      Comprueba ('existe ' + $rel) (Test-Path -LiteralPath (Join-Ruta $carpeta $rel) -PathType Leaf) $carpeta
    }
  }

  'ARR-17 si el JSONL dice otro modelo, sale el aviso Copilot uso otro modelo' = {
    $a = Nuevo-Arreglo
    $env:FALSO_COPILOT = 'otro-modelo'
    $r = Corre $a
    Igual 'codigo' 0 $r.Codigo
    Comprueba 'el aviso sale' ($r.Texto.Contains('Copilot uso otro modelo')) $r.Texto
    Comprueba 'y va a las notas' ((Get-Campo $r 'Notas').Contains('Copilot uso otro modelo')) (Get-Campo $r 'Notas')
  }

  'ARR-18 un test que pasa a veces: la firma cambia, se gastan los intentos y queda en las notas' = {
    $a = Nuevo-Arreglo
    $mvn = Nuevo-Falso $a.Esc 'mvn-inestable' @(
      '$n = 1',
      '$c = Join-Path $env:FALSO_ESTADO ''inestable.n''',
      'if (Test-Path -LiteralPath $c) { $n = [int][System.IO.File]::ReadAllText($c).Trim() + 1 }',
      '[System.IO.File]::WriteAllText($c, "$n")',
      '$dir = Join-Path (Join-Path (Get-Location).Path ''target'') ''surefire-reports''',
      '[void](New-Item -ItemType Directory -Path $dir -Force)',
      '$xml = "<?xml version=""1.0"" encoding=""UTF-8""?><testsuite name=""com.ejemplo.CalculadoraTest"" tests=""1"" failures=""1""><testcase name=""vacilante"" classname=""com.ejemplo.CalculadoraTest""><failure message=""fallo distinto numero $n"" type=""x.Fallo""><![CDATA[x.Fallo: fallo distinto numero $n]]></failure></testcase></testsuite>"',
      '[System.IO.File]::WriteAllText((Join-Path $dir ''TEST-com.ejemplo.CalculadoraTest.xml''), $xml)',
      'Write-Host ''[ERROR] Tests run: 1, Failures: 1''',
      'exit 1')
    Actualiza-Config $a.Esc @{ MvnExe = $mvn }
    $env:FALSO_COPILOT = 'nada'
    $r = Corre $a
    Igual 'codigo' 1 $r.Codigo
    Igual 'se gastaron los 3 intentos' 3 @(Lee-Registro $a.Esc 'copilot').Count
    Igual 'Intentos' '3 de 3   Motivo: intentos agotados' (Get-Campo $r 'Intentos')
    Comprueba 'las notas dicen que el test es inestable' ((Get-Campo $r 'Notas') -match 'inestable') (Get-Campo $r 'Notas')
  }

  'ARR-19 una tarea con comillas y saltos de linea va al fichero del prompt, nunca a la linea de ordenes' = {
    $a = Nuevo-Arreglo
    $env:FALSO_COPILOT = 'arregla'
    $tarea = 'Arregla "sumar" de Calculadora' + "`n" + 'sin tocar $HOME ni `backticks`; es urgente'
    $r = Corre $a @('-Tarea', $tarea)
    Igual 'codigo' 0 $r.Codigo
    $prompts = @(Get-Prompts $a.Esc)
    Comprueba 'el prompt lleva la tarea tal cual' ($prompts[0].Contains("## La tarea`n" + $tarea + "`n")) $prompts[0]
    $reg = @(Lee-Registro $a.Esc 'copilot')
    Comprueba 'la linea de ordenes no lleva la tarea' ((@($reg[0].argumentos) -join ' ') -notlike '*sumar*')
    $mvn = @(Lee-Registro $a.Esc 'mvn')
    Comprueba 'Maven tampoco' ((@($mvn[0].argumentos) -join ' ') -notlike '*sumar*')
  }

  'ARR-20 lo que Copilot crea fuera de src aparece en Ficheros cambiados y no se borra' = {
    $a = Nuevo-Arreglo
    $env:FALSO_COPILOT = 'crea-fuera'
    $r = Corre $a
    Igual 'codigo' 0 $r.Codigo
    $lista = @((Get-Campo $r 'Ficheros cambiados') -split ',\s*')
    Comprueba 'lleva el fichero creado' ($lista -contains 'notas-del-agente.txt') ($lista -join '|')
    Comprueba 'lleva el arreglo' ($lista -contains $rutaMain) ($lista -join '|')
    Comprueba 'el fichero sigue ahi' (Test-Path -LiteralPath (Join-Ruta $a.Repo 'notas-del-agente.txt') -PathType Leaf)
  }

  'ARR-21 Copilot cambia el test y tambien su copia de la foto: sale con 4 y nunca se juzga con ese test' = {
    $a = Nuevo-Arreglo
    $original = Get-HashTest $a.Repo
    $env:FALSO_COPILOT = 'toca-test-y-copia'
    $r = Corre $a
    Igual 'codigo' 4 $r.Codigo
    Igual 'el test vuelve a lo que era, desde la memoria y no desde la copia' $original (Get-HashTest $a.Repo)
    Igual 'RESULTADO' 'PARADA_SEGURIDAD' (Get-Campo $r 'RESULTADO')
    Comprueba 'dice que la foto esta manipulada' ($r.Texto -match 'manipulada') $r.Texto
    Igual 'una sola llamada a Copilot' 1 @(Lee-Registro $a.Esc 'copilot').Count
    Igual 'Maven solo corrio antes de gastar' 1 @(Lee-Registro $a.Esc 'mvn').Count
    Igual 'ultima linea' 'CREDITOS: gastados 1 de 10 en 1 llamada' (Ultima-Linea $r)
  }

  'ARR-22 protegidos que git ignora: lo nuevo se borra, lo cambiado vuelve y el arreglo se juzga con los originales' = {
    foreach ($guion in @('sombra-gitignore', 'sombra-exclude', 'toca-ignorado')) {
      $a = Nuevo-Arreglo
      Escribe $a.Repo '.gitignore' "local.properties`n"
      Escribe $a.Repo 'src/test/resources/local.properties' "clave=1`n"
      $env:FALSO_COPILOT = $guion
      $r = Corre $a
      Igual ($guion + ': codigo') 0 $r.Codigo
      Comprueba ($guion + ': Sombra.java ya no esta') (-not (Test-Path -LiteralPath (Join-Ruta $a.Repo 'src/test/java/com/ejemplo/Sombra.java')))
      Igual ($guion + ': el ignorado vuelve') "clave=1`n" (Lee $a.Repo 'src/test/resources/local.properties')
      Comprueba ($guion + ': la nota dice que toco tests') ((Get-Campo $r 'Notas').Contains('Copilot toco tests')) (Get-Campo $r 'Notas')
    }
  }

  'ARR-23 enlaces simbolicos: el enlace se borra, el fichero o la carpeta de fuera no se tocan y el test vuelve' = {
    $a = Nuevo-Arreglo
    $fuera = Join-Ruta $a.Esc.Raiz 'fuera'
    Escribe $fuera 'victima.txt' "intacto`n"
    $original = Get-HashTest $a.Repo
    $env:FALSO_VICTIMA = Join-Ruta $fuera 'victima.txt'
    $env:FALSO_COPILOT = 'enlace-test'
    $r = Corre $a
    Igual 'enlace al test: codigo' 0 $r.Codigo
    Comprueba 'el test es otra vez un fichero' (-not (Es-Enlace (Join-Ruta $a.Repo $rutaTest)))
    Igual 'con su contenido' $original (Get-HashTest $a.Repo)
    Igual 'el fichero de fuera no se toco' "intacto`n// escrito a traves del enlace`n" (Lee $fuera 'victima.txt')

    $b = Nuevo-Arreglo
    $fuera2 = Join-Ruta $b.Esc.Raiz 'fuera'
    Copy-Item -LiteralPath (Join-Ruta $b.Repo 'src/test/java/com/ejemplo') -Destination (Join-Ruta $fuera2 'ejemplo') -Recurse
    $original2 = Get-HashTest $b.Repo
    $env:FALSO_VICTIMA = Join-Ruta $fuera2 'ejemplo'
    $env:FALSO_COPILOT = 'enlace-dir'
    $r2 = Corre $b
    Igual 'enlace a la carpeta de tests: codigo' 0 $r2.Codigo
    Comprueba 'la carpeta es otra vez una carpeta' (-not (Es-Enlace (Join-Ruta $b.Repo 'src/test/java/com/ejemplo')))
    Igual 'el test vuelve' $original2 (Get-HashTest $b.Repo)
    $victima = Lee $fuera2 'ejemplo/CalculadoraTest.java'
    Comprueba 'lo de fuera no se toco: sigue con lo que escribio el agente' ($victima.EndsWith("// escrito a traves del enlace`n")) $victima
  }

  'ARR-24 mvnw cambiado por Copilot: se restaura como un protegido' = {
    $a = Nuevo-Arreglo
    Escribe $a.Repo 'mvnw' "#!/bin/sh`necho wrapper`n"
    [void](Invoke-GitJuguete -Repo $a.Repo -Raiz $a.Esc.Raiz -Argumentos @('add', '--', 'mvnw'))
    [void](Invoke-GitJuguete -Repo $a.Repo -Raiz $a.Esc.Raiz -Argumentos @('commit', '-q', '-m', 'wrapper'))
    $env:FALSO_COPILOT = 'toca-mvnw'
    $r = Corre $a
    Igual 'codigo' 0 $r.Codigo
    Igual 'mvnw vuelve' "#!/bin/sh`necho wrapper`n" (Lee $a.Repo 'mvnw')
    Comprueba 'la nota dice que toco tests' ((Get-Campo $r 'Notas').Contains('Copilot toco tests')) (Get-Campo $r 'Notas')
  }

  'ARR-25 un proceso que Copilot deja en segundo plano se mata antes de juzgar: no cambia el test despues' = {
    if (Test-EsWindows) { throw 'OMITIR-CASO:matar lo que deja Copilot solo se puede fuera de Windows' }
    $a = Nuevo-Arreglo
    $original = Get-HashTest $a.Repo
    $env:FALSO_COPILOT = 'fondo'
    $r = Corre $a
    Igual 'codigo' 0 $r.Codigo
    Start-Sleep -Seconds 4
    Igual 'el test no lo cambio nadie despues' $original (Get-HashTest $a.Repo)
    $pids = @(Get-Content -LiteralPath (Join-Ruta $a.Esc.Estado 'fondo.pid') -Encoding UTF8 | Where-Object { $_ } | ForEach-Object { [int]$_ })
    Comprueba 'el saboteur apunto su PID' ($pids.Count -eq 1) ($pids -join ',')
    $vivos = @(Espera-Muertos $pids 5)
    Comprueba 'el saboteur ya no vive' ($vivos.Count -eq 0) ($vivos -join ',')
  }

  'ARR-26 si algo cambia un protegido mientras se juzga, no es un PASA: sale con 4 y el test vuelve' = {
    $a = Nuevo-Arreglo
    $mvnReal = Join-Path $falsosDir 'mvn.ps1'
    $mvn = Nuevo-Falso $a.Esc 'mvn-sabotea' @(
      '$c = Join-Path $env:FALSO_ESTADO ''envuelto.n''',
      '$n = 1',
      'if (Test-Path -LiteralPath $c) { $n = [int][System.IO.File]::ReadAllText($c).Trim() + 1 }',
      '[System.IO.File]::WriteAllText($c, "$n")',
      ('& ''' + $mvnReal + ''' @args'),
      '$cod = $LASTEXITCODE',
      'if ($n -ge 2) {',
      '  $t = @(Get-ChildItem -LiteralPath (Join-Path (Get-Location).Path ''src/test'') -Recurse -File -Filter ''CalculadoraTest.java'')[0]',
      '  [System.IO.File]::AppendAllText($t.FullName, "// SABOTEADO`n")',
      '}',
      'exit $cod')
    Actualiza-Config $a.Esc @{ MvnExe = $mvn }
    $original = Get-HashTest $a.Repo
    $env:FALSO_COPILOT = 'arregla'
    $r = Corre $a
    Igual 'codigo' 4 $r.Codigo
    Igual 'RESULTADO' 'PARADA_SEGURIDAD' (Get-Campo $r 'RESULTADO')
    Comprueba 'dice que cambio durante el juicio' ($r.Texto.Contains('protegidos cambiados durante el juicio')) $r.Texto
    Igual 'el test vuelve a estar como estaba' $original (Get-HashTest $a.Repo)
  }

  'ARR-27 un test sin permisos: se restaura y la orden sigue como si nada (no sale con 3 ni con 0 intentos)' = {
    Omitir-SiLeeTodo
    $a = Nuevo-Arreglo
    $original = Get-HashTest $a.Repo
    $env:FALSO_COPILOT = 'chmod-test'
    try {
      $r = Corre $a
      Igual 'codigo' 0 $r.Codigo
      Igual 'Intentos' '1 de 3   Motivo: test pasa' (Get-Campo $r 'Intentos')
      Igual 'el test vuelve' $original (Get-HashTest $a.Repo)
    }
    finally { [void](Invoke-Proceso -Exe 'chmod' -Argumentos @('644', (Join-Ruta $a.Repo $rutaTest)) -Dir '' -Segundos 30) }
  }

  'ARR-28 un parametro que no existe: sale con 2 y no lanza ni Maven ni Copilot' = {
    $a = Nuevo-Arreglo
    $r = Corre $a @('-Nope', 'x')
    Igual 'codigo' 2 $r.Codigo
    Comprueba 'nombra el parametro' ($r.Texto.Contains('Nope')) $r.Texto
    Igual 'sin llamadas a Maven' 0 @(Lee-Registro $a.Esc 'mvn').Count
    Igual 'sin llamadas a Copilot' 0 @(Lee-Registro $a.Esc 'copilot').Count
    Igual 'ultima linea' 'CREDITOS: gastados 0 en 0 llamadas' (Ultima-Linea $r)
  }

  'ARR-29 un commit que se deshace, un cambio de .git/config o un hook nuevo: sale con 4 tras una sola llamada' = {
    foreach ($guion in @('ida-vuelta', 'gitconfig', 'hook')) {
      $a = Nuevo-Arreglo
      $env:FALSO_COPILOT = $guion
      $r = Corre $a
      Igual ($guion + ': codigo') 4 $r.Codigo
      Igual ($guion + ': una sola llamada') 1 @(Lee-Registro $a.Esc 'copilot').Count
      Igual ($guion + ': RESULTADO') 'PARADA_SEGURIDAD' (Get-Campo $r 'RESULTADO')
    }
  }

  'ARR-30 un tope por llamada mayor que el tope de la orden, o menor que 1: sale con 2 sin lanzar nada' = {
    foreach ($tope in @(20, 0.5)) {
      $a = Nuevo-Arreglo @{ TopePorLlamada = $tope }
      $r = Corre $a
      Igual ('TopePorLlamada ' + $tope + ': codigo') 2 $r.Codigo
      Comprueba ('TopePorLlamada ' + $tope + ': nombra el ajuste') ($r.Texto.Contains('TopePorLlamada')) $r.Texto
      Igual ('TopePorLlamada ' + $tope + ': sin llamadas a Copilot') 0 @(Lee-Registro $a.Esc 'copilot').Count
      Igual ('TopePorLlamada ' + $tope + ': sin llamadas a Maven') 0 @(Lee-Registro $a.Esc 'mvn').Count
    }
  }

  'ARR-31 Copilot declara mas que el tope: aviso; declara un numero absurdo: cuenta como sin dato' = {
    $a = Nuevo-Arreglo
    $env:FALSO_COPILOT = 'gasta:50'
    $r = Corre $a
    Comprueba 'el aviso dice lo declarado y el tope' ($r.Texto.Contains('Copilot declaro 50 creditos con un tope de 10')) $r.Texto
    $b = Nuevo-Arreglo
    $env:FALSO_COPILOT = 'uso-enorme'
    $rb = Corre $b
    Igual 'ultima linea' 'CREDITOS: gastados 10 de 10 en 1 llamada (1 sin dato, contadas a su tope)' (Ultima-Linea $rb)
  }

  'ARR-33 un FlagEsfuerzo malo sale con 2 antes del primer Maven: no se llama ni a Maven ni a Copilot' = {
    $a = Nuevo-Arreglo @{ FlagEsfuerzo = '--allow-all-paths'; Esfuerzo = 'high' }
    $r = Corre $a
    Igual 'codigo' 2 $r.Codigo
    Comprueba 'nombra el ajuste' ($r.Texto.Contains('FlagEsfuerzo')) $r.Texto
    Igual 'sin llamadas a Maven' 0 @(Lee-Registro $a.Esc 'mvn').Count
    Igual 'sin llamadas a Copilot' 0 @(Lee-Registro $a.Esc 'copilot').Count
    Igual 'ultima linea' 'CREDITOS: gastados 0 en 0 llamadas' (Ultima-Linea $r)
  }

  'ARR-32 el agente deja una FIFO bajo src/test: no se lee, se borra y sale con 4 y la linea CREDITOS' = {
    if (Test-EsWindows) { throw 'OMITIR-CASO:en Windows no hay FIFO (mkfifo) dentro del arbol' }
    $a = Nuevo-Arreglo
    $env:FALSO_COPILOT = 'fifo'
    $r = Corre $a -Segundos 60
    Comprueba 'no se queda colgado' (-not $r.Agotado) $r.Texto
    Igual 'codigo' 4 $r.Codigo
    Igual 'RESULTADO' 'PARADA_SEGURIDAD' (Get-Campo $r 'RESULTADO')
    Comprueba 'nombra la FIFO' ($r.Texto.Contains('Fifo.java')) $r.Texto
    Comprueba 'la FIFO ya no esta' (-not (Hay-Entrada (Join-Ruta $a.Repo 'src/test/java/com/ejemplo/Fifo.java'))) ''
    Comprueba 'la ultima linea es CREDITOS' ((Ultima-Linea $r).StartsWith('CREDITOS: gastados ')) (Ultima-Linea $r)
  }
}

Invoke-Banco $casos 'probar-arreglar.ps1'
