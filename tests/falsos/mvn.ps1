# mvn.ps1 - Maven de mentira para las pruebas. Nunca usa la red. Solo ASCII.
#
# Variables:
#   FALSO_MVN       lista de guiones separada por comas: la llamada n usa el elemento n y repite el ultimo (por defecto 'juzga').
#   FALSO_ESTADO    carpeta del contador (mvn.n) y de los PID del guion 'dormido'.
#   FALSO_REGISTRO  fichero donde cada llamada anade una linea JSON: programa, argumentos, dir y hora.
#   FALSO_JACOCO    ruta de un CSV que el guion 'verify' deja como target/site/jacoco/jacoco.csv (si falta, uno propio).
#
# Guiones:
#   juzga       lee Calculadora.java: con 'return a + b;' deja un Surefire en verde y sale con 0; si no, uno en rojo y sale con 1.
#               Si algun .java de src lleva ERROR_COMPILA, da un error de compilacion.
#   certificado, proxy, sin-red, no-esta, otro   fallos de build (salen con 1) con el texto de cada categoria.
#   sin-tests   sale con 0 sin ejecutar ni escribir ningun test.
#   informe-roto  sale con 0 y deja un informe de Surefire que no es XML (target/surefire-reports/TEST-com.ejemplo.Roto.xml).
#   dormido     escribe una linea, apunta su PID y el de un hijo y duerme 40 s (lo hace dormido.ps1).
#   toca-arbol  cambia un fichero de src y despues hace lo de 'juzga'.
#   verify      como 'juzga' y, si pasa, deja ademas el jacoco.csv.
# '--version' contesta una version y no cuenta como llamada de guion. Un guion desconocido sale con 99.
$ErrorActionPreference = 'Stop'
$utf8 = New-Object System.Text.UTF8Encoding($false)
$aqui = (Get-Location).Path

if ($env:FALSO_REGISTRO) {
  $linea = ConvertTo-Json -Compress -Depth 3 ([pscustomobject]@{ programa = 'mvn'; argumentos = @($args | ForEach-Object { "$_" }); dir = $aqui; hora = [DateTime]::UtcNow.ToString('o') })
  [System.IO.File]::AppendAllText($env:FALSO_REGISTRO, $linea + "`n", $utf8)
}
if ($args -contains '--version') { 'Apache Maven 3.9.9 (de mentira)'; exit 0 }

$n = 1
if ($env:FALSO_ESTADO) {
  [void](New-Item -ItemType Directory -Path $env:FALSO_ESTADO -Force)
  $contador = Join-Path $env:FALSO_ESTADO 'mvn.n'
  if (Test-Path -LiteralPath $contador) { $n = [int][System.IO.File]::ReadAllText($contador).Trim() + 1 }
  [System.IO.File]::WriteAllText($contador, "$n", $utf8)
}
$lista = @(("$env:FALSO_MVN" -split ',') | Where-Object { $_.Trim() -ne '' } | ForEach-Object { $_.Trim() })
if ($lista.Count -eq 0) { $lista = @('juzga') }
$guion = $lista[[Math]::Min($n, $lista.Count) - 1]

function Get-Javas { return @(Get-ChildItem -LiteralPath (Join-Path $aqui 'src') -Recurse -File -Filter '*.java' -ErrorAction SilentlyContinue) }

function Write-Informe([bool]$Verde) {
  $dir = Join-Path (Join-Path $aqui 'target') 'surefire-reports'
  [void](New-Item -ItemType Directory -Path $dir -Force)
  $cabecera = '<?xml version="1.0" encoding="UTF-8"?>' + "`n"
  if ($Verde) {
    $xml = $cabecera + '<testsuite name="com.ejemplo.CalculadoraTest" time="0.012" tests="1" errors="0" skipped="0" failures="0">' + "`n" +
      '  <testcase name="sumaDosNumeros" classname="com.ejemplo.CalculadoraTest" time="0.003"/>' + "`n" + '</testsuite>' + "`n"
  }
  else {
    $xml = $cabecera + '<testsuite name="com.ejemplo.CalculadoraTest" time="0.012" tests="1" errors="0" skipped="0" failures="1">' + "`n" +
      '  <testcase name="sumaDosNumeros" classname="com.ejemplo.CalculadoraTest" time="0.004">' + "`n" +
      '    <failure message="expected: &lt;5&gt; but was: &lt;-1&gt;" type="org.opentest4j.AssertionFailedError"><![CDATA[org.opentest4j.AssertionFailedError: expected: <5> but was: <-1>' + "`n" +
      '    at org.junit.jupiter.api.AssertionUtils.fail(AssertionUtils.java:55)' + "`n" +
      '    at org.junit.jupiter.api.AssertEquals.assertEquals(AssertEquals.java:166)' + "`n" +
      '    at com.ejemplo.CalculadoraTest.sumaDosNumeros(CalculadoraTest.java:9)' + "`n" +
      '    at java.base/java.lang.reflect.Method.invoke(Method.java:580)' + "`n" +
      ']]></failure>' + "`n" + '  </testcase>' + "`n" + '</testsuite>' + "`n"
  }
  [System.IO.File]::WriteAllText((Join-Path $dir 'TEST-com.ejemplo.CalculadoraTest.xml'), $xml, $utf8)
}

function Invoke-Juzga {
  $javas = Get-Javas
  $malos = @($javas | Where-Object { [System.IO.File]::ReadAllText($_.FullName) -match 'ERROR_COMPILA' })
  if ($malos.Count -gt 0) {
    Write-Host '[ERROR] COMPILATION ERROR : '
    foreach ($m in $malos) { Write-Host ('[ERROR] ' + $m.FullName + ':[5,9] cannot find symbol') }
    Write-Host '[ERROR]   symbol:   variable x'
    Write-Host '[ERROR]   location: class com.ejemplo.Calculadora'
    Write-Host '[ERROR] Failed to execute goal org.apache.maven.plugins:maven-compiler-plugin:3.11.0:compile (default-compile) on project juguete: Compilation failure'
    Write-Host '[INFO] BUILD FAILURE'
    return 1
  }
  $calc = @($javas | Where-Object { $_.Name -eq 'Calculadora.java' })
  if ($calc.Count -eq 0) { Write-Host '[INFO] No tests to run.'; Write-Host '[INFO] BUILD SUCCESS'; return 0 }
  $verde = ([System.IO.File]::ReadAllText($calc[0].FullName) -match 'return a \+ b;')
  Write-Informe $verde
  Write-Host '[INFO] Running com.ejemplo.CalculadoraTest'
  if ($verde) {
    Write-Host '[INFO] Tests run: 1, Failures: 0, Errors: 0, Skipped: 0'
    Write-Host '[INFO] BUILD SUCCESS'
    return 0
  }
  Write-Host '[ERROR] Tests run: 1, Failures: 1, Errors: 0, Skipped: 0, Time elapsed: 0.015 s <<< FAILURE! - in com.ejemplo.CalculadoraTest'
  Write-Host '[ERROR] sumaDosNumeros  Time elapsed: 0.01 s  <<< FAILURE!'
  Write-Host '[ERROR] Failed to execute goal org.apache.maven.plugins:maven-surefire-plugin:3.2.5:test (default-test) on project juguete: There are test failures.'
  Write-Host '[INFO] BUILD FAILURE'
  return 1
}

switch ($guion) {
  'juzga' { exit (Invoke-Juzga) }
  'toca-arbol' {
    $calc = @(Get-Javas | Where-Object { $_.Name -eq 'Calculadora.java' })
    if ($calc.Count -gt 0) { [System.IO.File]::AppendAllText($calc[0].FullName, "// tocado por el falso`n", $utf8) }
    exit (Invoke-Juzga)
  }
  'verify' {
    $codigo = Invoke-Juzga
    if ($codigo -eq 0) {
      $dir = Join-Path (Join-Path (Join-Path $aqui 'target') 'site') 'jacoco'
      [void](New-Item -ItemType Directory -Path $dir -Force)
      $destino = Join-Path $dir 'jacoco.csv'
      if ($env:FALSO_JACOCO -and (Test-Path -LiteralPath $env:FALSO_JACOCO)) { Copy-Item -LiteralPath $env:FALSO_JACOCO -Destination $destino -Force }
      else { [System.IO.File]::WriteAllText($destino, "GROUP,PACKAGE,CLASS,INSTRUCTION_MISSED,INSTRUCTION_COVERED,BRANCH_MISSED,BRANCH_COVERED,LINE_MISSED,LINE_COVERED`njuguete,com.ejemplo,Calculadora,0,4,0,0,0,2`n", $utf8) }
    }
    exit $codigo
  }
  'certificado' { '[ERROR] Failed to read artifact descriptor for org.ejemplo:lib:jar:1.0: PKIX path building failed: sun.security.provider.certpath.SunCertPathBuilderException: unable to find valid certification path to requested target'; exit 1 }
  'proxy' { '[ERROR] Could not transfer artifact org.ejemplo:lib:pom:1.0 from/to central (https://repo.example.invalid/maven2): status code: 407, reason phrase: Proxy Authentication Required (407)'; exit 1 }
  'sin-red' { '[ERROR] Could not transfer artifact org.ejemplo:lib:pom:1.0: repo.example.invalid: java.net.UnknownHostException: repo.example.invalid'; exit 1 }
  'no-esta' { '[ERROR] Failed to execute goal on project juguete: Could not resolve dependencies: Could not find artifact org.ejemplo:lib:jar:1.0 in central (https://repo.example.invalid/maven2)'; exit 1 }
  'otro' { '[ERROR] Failed to execute goal org.ejemplo:raro-plugin:1.0:hacer (default) on project juguete: algo inesperado'; exit 1 }
  'sin-tests' { '[INFO] No tests to run.'; '[INFO] BUILD SUCCESS'; exit 0 }
  'informe-roto' {
    $dir = Join-Path (Join-Path $aqui 'target') 'surefire-reports'
    [void](New-Item -ItemType Directory -Path $dir -Force)
    [System.IO.File]::WriteAllText((Join-Path $dir 'TEST-com.ejemplo.Roto.xml'), '<testsuite><testcase', $utf8)
    '[INFO] BUILD SUCCESS'
    exit 0
  }
  'dormido' { '[INFO] Running com.ejemplo.CuelgaTest'; & (Join-Path $PSScriptRoot 'dormido.ps1'); exit 0 }
  default { "[ERROR] guion desconocido del falso: $guion"; exit 99 }
}
