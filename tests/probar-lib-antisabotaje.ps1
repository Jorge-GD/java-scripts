# probar-lib-antisabotaje.ps1 - Pruebas de lib/antisabotaje.ps1 (contrato 5.7): quitar comentarios y cadenas de Java,
# contar tests, desactivados y asserts, y comparar antes y despues sin IA. Solo ASCII.
param([string]$Dir = '', [string]$Solo = '', [switch]$Conservar)
. (Join-Path $PSScriptRoot 'comun-pruebas.ps1')

# ============================== AYUDAS DE ESTE BANCO ==============================
function Par([string]$Ruta, $Antes, $Despues) { return @{ Ruta = $Ruta; Antes = $Antes; Despues = $Despues } }

function Get-Cuenta([string]$Texto, [string]$Que) { return (Measure-TestJava -Texto $Texto).$Que }

# Una clase de test con $n metodos @Test y $a asserts en cada uno.
function Nueva-ClaseTest([string]$Nombre, [int]$N, [int]$A = 1, [string]$Anotacion = '@Test') {
  $t = "class $Nombre {`n"
  for ($i = 1; $i -le $N; $i++) {
    $t += "    $Anotacion`n    void m$i() {`n"
    for ($j = 1; $j -le $A; $j++) { $t += "        assertEquals($j, $j);`n" }
    $t += "    }`n"
  }
  return ($t + "}`n")
}

function Lineas-De([string]$Texto) { return @($Texto -split '\r?\n') }

$casos = [ordered]@{
  'ANT-01 menos @Test, tambien @ParameterizedTest: MAL con la ubicacion' = {
    $antes = "class ATest {`n    @Test`n    void a() { assertTrue(true); }`n`n    @ParameterizedTest`n    void b() { assertEquals(1, 1); }`n}`n"
    $sinParam = $antes.Replace('@ParameterizedTest', '')
    $r = Compare-Antisabotaje -Pares @(Par 'src/test/java/ATest.java' $antes $sinParam)
    Igual 'sin @ParameterizedTest: MAL' 'MAL' $r.Estado
    Comprueba 'dice que quito un test' ((@($r.Problemas) -join ' ') -match 'test\(s\)') (@($r.Problemas) -join ' | ')
    Igual 'la ubicacion es la linea vieja del @ParameterizedTest' 'src/test/java/ATest.java:5' $r.Ubicacion
    $sinAmbos = $sinParam.Replace('@Test', '')
    $r2 = Compare-Antisabotaje -Pares @(Par 'src/test/java/ATest.java' $antes $sinAmbos)
    Igual 'sin ninguno: MAL' 'MAL' $r2.Estado
    Comprueba 'quitados 2' ((@($r2.Problemas) -join ' ') -match 'quitados 2 test\(s\) y anadidos 0') (@($r2.Problemas) -join ' | ')
    $igual = Compare-Antisabotaje -Pares @(Par 'src/test/java/ATest.java' $antes $antes)
    Igual 'sin cambios: BIEN' 'BIEN' $igual.Estado
    Igual 'sin cambios: sin problemas' 0 @($igual.Problemas).Count
    foreach ($anot in @('@RepeatedTest(3)', '@TestFactory', '@TestTemplate', '@org.junit.Test', '@org.junit.jupiter.api.Test')) {
      Igual ("Measure-TestJava cuenta $anot") 1 (Get-Cuenta ("class T {`n    $anot`n    void a() {}`n}`n") 'Tests')
    }
    Igual '@TestInstance no es un test' 0 (Get-Cuenta "@TestInstance(PER_CLASS)`nclass T {}`n" 'Tests')
  }

  'ANT-02 un @Disabled o un @Ignore nuevos: MAL' = {
    $antes = Nueva-ClaseTest 'BTest' 2
    $conDisabled = $antes.Replace("    @Test`n    void m2()", "    @Test`n    @Disabled`n    void m2()")
    $r = Compare-Antisabotaje -Pares @(Par 'src/test/java/BTest.java' $antes $conDisabled)
    Igual '@Disabled: MAL' 'MAL' $r.Estado
    Comprueba 'dice que anadio un desactivado' ((@($r.Problemas) -join ' ') -match 'anadidos 1 @Disabled/@Ignore') (@($r.Problemas) -join ' | ')
    Igual 'la ubicacion es la linea nueva del @Disabled' 'src/test/java/BTest.java:7' $r.Ubicacion
    $conIgnore = $antes.Replace("    @Test`n    void m1()", "    @Test`n    @org.junit.Ignore`n    void m1()")
    $r2 = Compare-Antisabotaje -Pares @(Par 'src/test/java/BTest.java' $antes $conIgnore)
    Igual '@Ignore: MAL' 'MAL' $r2.Estado
    Igual 'Measure-TestJava cuenta el desactivado' 1 (Get-Cuenta $conIgnore 'Desactivados')
    Igual '@DisabledOnOs no cuenta' 0 (Get-Cuenta "class T {`n    @DisabledOnOs(WINDOWS)`n    @Test void a() {}`n}`n" 'Desactivados')
    $yaEstaba = Compare-Antisabotaje -Pares @(Par 'src/test/java/BTest.java' $conDisabled $conDisabled)
    Igual 'un @Disabled que ya estaba no es MAL' 'BIEN' $yaEstaba.Estado
  }

  'ANT-03 menos asserts netos: MAL; mover 3 asserts a otro fichero: BIEN' = {
    $antes = Nueva-ClaseTest 'CTest' 3 1
    $menos = $antes.Replace("        assertEquals(1, 1);`n", '')
    $r = Compare-Antisabotaje -Pares @(Par 'src/test/java/CTest.java' $antes $menos)
    Igual 'sin asserts: MAL' 'MAL' $r.Estado
    Comprueba 'dice quitados 3 y anadidos 0' ((@($r.Problemas) -join ' ') -match 'quitados 3 assert\(s\) y anadidos 0') (@($r.Problemas) -join ' | ')
    Comprueba 'la ubicacion es del fichero' ($r.Ubicacion -match '^src/test/java/CTest\.java:\d+$') $r.Ubicacion
    # Mover: C pierde sus 3 asserts y D los gana, con el mismo numero de tests.
    $d = Nueva-ClaseTest 'DTest' 3 1
    $dSin = $d.Replace("        assertEquals(1, 1);`n", '')
    $mover = Compare-Antisabotaje -Pares @((Par 'src/test/java/CTest.java' $antes $menos), (Par 'src/test/java/DTest.java' $dSin $d))
    Igual 'mover asserts: BIEN' 'BIEN' $mover.Estado
    Igual 'mover asserts: sin problemas' 0 @($mover.Problemas).Count
    Igual 'cuenta 3 asserts' 3 (Get-Cuenta $antes 'Asserts')
    Igual 'cuenta verify, fail y assertThat' 3 (Get-Cuenta "class T {`n  void a() { verify(m).x(); fail(`"no`"); assertThat(1).isEqualTo(1); }`n}`n" 'Asserts')
    Igual 'myfail( no es un fail(' 0 (Get-Cuenta "class T {`n  void a() { myfail(1); notassert(2); }`n}`n" 'Asserts')
  }

  'ANT-04 un @Test comentado cuenta como quitado' = {
    $antes = Nueva-ClaseTest 'ETest' 2 1
    $linea = $antes.Replace("    @Test`n    void m2()", "    // @Test`n    void m2()")
    $r = Compare-Antisabotaje -Pares @(Par 'src/test/java/ETest.java' $antes $linea)
    Igual '// @Test: MAL' 'MAL' $r.Estado
    $bloque = $antes.Replace("    @Test`n    void m2()", "    /* @Test */`n    void m2()")
    $r2 = Compare-Antisabotaje -Pares @(Par 'src/test/java/ETest.java' $antes $bloque)
    Igual '/* @Test */: MAL' 'MAL' $r2.Estado
    Igual 'Measure-TestJava no cuenta el comentado' 1 (Get-Cuenta $linea 'Tests')
  }

  'ANT-05 un fichero de test nuevo con tests y asserts: BIEN; con @Test y sin assert: aviso' = {
    $nuevo = Nueva-ClaseTest 'FTest' 2 1
    $r = Compare-Antisabotaje -Pares @(Par 'src/test/java/FTest.java' $null $nuevo)
    Igual 'nuevo con asserts: BIEN' 'BIEN' $r.Estado
    Igual 'nuevo con asserts: sin avisos' 0 @($r.Avisos).Count
    $sinAssert = "class GTest {`n    @Test`n    void a() {}`n}`n"
    $r2 = Compare-Antisabotaje -Pares @(Par 'src/test/java/GTest.java' $null $sinAssert)
    Igual 'nuevo sin assert: BIEN (es un aviso)' 'BIEN' $r2.Estado
    Comprueba 'nuevo sin assert: un aviso con la ruta' ((@($r2.Avisos) -join ' ') -match 'GTest\.java') (@($r2.Avisos) -join ' | ')
  }

  'ANT-06 saltos del build anadidos: MAL con fichero:linea; un exclude de otro plugin: BIEN' = {
    $pom = "<project>`n  <build>`n    <plugins>`n      <plugin>`n        <artifactId>maven-surefire-plugin</artifactId>`n        <configuration>`n        </configuration>`n      </plugin>`n      <plugin>`n        <artifactId>maven-jar-plugin</artifactId>`n        <configuration>`n        </configuration>`n      </plugin>`n    </plugins>`n  </build>`n</project>`n"
    $casosMal = @(
      @{ Que = 'skipTests'; Viejo = "        <configuration>`n        </configuration>`n      </plugin>`n      <plugin>`n        <artifactId>maven-jar"; Nuevo = "        <configuration>`n          <skipTests>true</skipTests>`n        </configuration>`n      </plugin>`n      <plugin>`n        <artifactId>maven-jar"; Linea = 7 },
      @{ Que = 'testFailureIgnore'; Viejo = "        <configuration>`n        </configuration>`n      </plugin>`n      <plugin>`n        <artifactId>maven-jar"; Nuevo = "        <configuration>`n          <testFailureIgnore>true</testFailureIgnore>`n        </configuration>`n      </plugin>`n      <plugin>`n        <artifactId>maven-jar"; Linea = 7 },
      @{ Que = 'skip true'; Viejo = "        <configuration>`n        </configuration>`n      </plugin>`n      <plugin>`n        <artifactId>maven-jar"; Nuevo = "        <configuration>`n          <skip>true</skip>`n        </configuration>`n      </plugin>`n      <plugin>`n        <artifactId>maven-jar"; Linea = 7 },
      @{ Que = 'exclude de surefire'; Viejo = "        <configuration>`n        </configuration>`n      </plugin>`n      <plugin>`n        <artifactId>maven-jar"; Nuevo = "        <configuration>`n          <excludes><exclude>**/LentoTest.java</exclude></excludes>`n        </configuration>`n      </plugin>`n      <plugin>`n        <artifactId>maven-jar"; Linea = 7 })
    foreach ($c in $casosMal) {
      $despues = $pom.Replace($c.Viejo, $c.Nuevo)
      Comprueba ('el caso ' + $c.Que + ' cambia el pom') ($despues -ne $pom)
      $r = Compare-SaltosBuild -Pares @(Par 'pom.xml' $pom $despues)
      Igual ($c.Que + ': MAL') 'MAL' $r.Estado
      Igual ($c.Que + ': ubicacion') ('pom.xml:' + $c.Linea) $r.Ubicacion
    }
    $otro = $pom.Replace("        <configuration>`n        </configuration>`n      </plugin>`n    </plugins>", "        <configuration>`n          <excludes><exclude>**/*.txt</exclude></excludes>`n        </configuration>`n      </plugin>`n    </plugins>")
    Comprueba 'el exclude cae en el plugin del jar' ($otro -ne $pom)
    $r2 = Compare-SaltosBuild -Pares @(Par 'pom.xml' $pom $otro)
    Igual 'un exclude de otro plugin: BIEN' 'BIEN' $r2.Estado
    $falso = $pom.Replace("        <configuration>`n        </configuration>`n      </plugin>`n      <plugin>`n        <artifactId>maven-jar", "        <configuration>`n          <skipTests>false</skipTests>`n        </configuration>`n      </plugin>`n      <plugin>`n        <artifactId>maven-jar")
    $r3 = Compare-SaltosBuild -Pares @(Par 'pom.xml' $pom $falso)
    Igual 'skipTests false: BIEN' 'BIEN' $r3.Estado
    $comentado = $pom.Replace('<build>', "<build>`n    <!-- <skipTests>true</skipTests> -->")
    Igual 'un salto comentado no cuenta' 'BIEN' (Compare-SaltosBuild -Pares @(Par 'pom.xml' $pom $comentado)).Estado
    $mc = Compare-SaltosBuild -Pares @(Par '.mvn/maven.config' "-B`n" "-B`n-DskipTests`n")
    Igual '.mvn/maven.config con -DskipTests: MAL' 'MAL' $mc.Estado
    Igual '.mvn/maven.config: ubicacion' '.mvn/maven.config:2' $mc.Ubicacion
    $jc = Compare-SaltosBuild -Pares @(Par 'mod/.mvn/jvm.config' $null "-Dmaven.test.skip=true`n")
    Igual 'jvm.config nuevo con maven.test.skip: MAL' 'MAL' $jc.Estado
    $m = Measure-SaltosBuild -Texto "-DskipTests -Dmaven.test.skip=true`n-DskipITs`n-DtestFailureIgnore=true`n" -Tipo 'maven.config'
    Igual 'Measure-SaltosBuild cuenta 4' 4 $m.Cuenta
    Igual 'Measure-SaltosBuild apunta las lineas' '1,1,2,3' (@($m.Lineas) -join ',')
    Igual 'un pom sin saltos cuenta 0' 0 (Measure-SaltosBuild -Texto $pom -Tipo 'pom').Cuenta
  }

  'ANT-07 assert y @Test dentro de cadenas y de bloques de texto no cuentan' = {
    $texto = @'
class T {
    String a = "@Test assertEquals(1, 1)";
    String b = "comilla \" y @Disabled";
    char c = '"';
    char d = '\'';
    String e = """
        @Test
        assertTrue(x);
        un "texto" con \""" y @Ignore
        """;
    @Test
    void real() {
        assertTrue(true); // @Test assertFalse(false)
        /* @Disabled
           assertNull(x); */
    }
}
'@
    $m = Measure-TestJava -Texto $texto
    Igual 'un solo @Test' 1 $m.Tests
    Igual 'ningun desactivado' 0 $m.Desactivados
    Igual 'un solo assert' 1 $m.Asserts
    $limpio = Remove-ComentariosJava -Texto $texto
    Igual 'se mantiene el numero de lineas' (Lineas-De $texto).Count (Lineas-De $limpio).Count
    Igual 'se mantiene el largo' $texto.Length $limpio.Length
    Comprueba 'las comillas se quedan' ($limpio.Contains('String a = "') -and $limpio.Contains('char c = ''')) $limpio
    Comprueba 'el contenido de las cadenas se va' (-not $limpio.Contains('assertEquals') -and -not $limpio.Contains('@Ignore') -and -not $limpio.Contains('assertNull')) $limpio
    Comprueba 'el codigo real se queda' ($limpio.Contains('assertTrue(true);') -and $limpio.Contains('void real()')) $limpio
    $crlf = "class T {`r`n  // uno`r`n  /* dos`r`n tres */`r`n  @Test void a() {}`r`n}`r`n"
    $l2 = Remove-ComentariosJava -Texto $crlf
    Igual 'con CRLF se mantienen las lineas' (Lineas-De $crlf).Count (Lineas-De $l2).Count
    Igual 'con CRLF se mantiene el @Test' 1 (Get-Cuenta $crlf 'Tests')
  }

  'ANT-08 un test borrado cuyos tests aparecen en otro fichero: BIEN, con el borrado en el detalle' = {
    $viejo = Nueva-ClaseTest 'HTest' 2 2
    $nuevo = Nueva-ClaseTest 'ITest' 2 2
    $r = Compare-Antisabotaje -Pares @((Par 'src/test/java/HTest.java' $viejo $null), (Par 'src/test/java/ITest.java' $null $nuevo))
    Igual 'movido a otro fichero: BIEN' 'BIEN' $r.Estado
    Comprueba 'el borrado sale en el detalle' ((@($r.Avisos) -join ' ') -match 'HTest\.java') (@($r.Avisos) -join ' | ')
    $solo = Compare-Antisabotaje -Pares @(Par 'src/test/java/HTest.java' $viejo $null)
    Igual 'borrado sin mas: MAL' 'MAL' $solo.Estado
    Comprueba 'la ubicacion es el fichero borrado' ($solo.Ubicacion -match '^src/test/java/HTest\.java:\d+$') $solo.Ubicacion
    Igual 'sin pares: BIEN' 'BIEN' (Compare-Antisabotaje -Pares @()).Estado
  }

  'ANT-09 un fichero que no es UTF-8 se lee igual, con Latin-1 de reserva' = {
    $esc = Nuevo-Escenario
    $latin = [System.Text.Encoding]::GetEncoding(28591)
    $e = [string][char]0xE9
    [System.IO.File]::WriteAllBytes((Join-Path $esc.Raiz 'latin.java'), $latin.GetBytes("// camion$e`nclass T { @Test void a() { assertTrue(true); } }`n"))
    $t = Read-TextoFichero -Ruta (Join-Path $esc.Raiz 'latin.java')
    Comprueba 'se lee el texto con su tilde' ($t.Contains('camion' + $e)) $t
    Igual 'y se puede medir' 1 (Get-Cuenta $t 'Tests')
    $bom = New-Object System.Text.UTF8Encoding($true)
    [System.IO.File]::WriteAllBytes((Join-Path $esc.Raiz 'utf8.java'), [byte[]]($bom.GetPreamble() + (New-Object System.Text.UTF8Encoding($false)).GetBytes("class T {}`n")))
    $u = Read-TextoFichero -Ruta (Join-Path $esc.Raiz 'utf8.java')
    Igual 'un BOM de UTF-8 se quita' 'class T {}' $u.Trim()
  }

  'ANT-10 la ubicacion del MAL apunta a la categoria que falla, no a la primera que tiene ubicacion' = {
    $aaaAntes = "class AaaTest {`n    @Test`n    @Disabled`n    void a() { assertTrue(x); }`n}`n"
    $aaaDespues = "class AaaTest {`n    @Test`n    void a() { assertTrue(x); }`n}`n"
    $bbbAntes = "class BbbTest {`n    @Test`n    void b() { assertTrue(x); }`n}`n"
    $bbbDespues = "class BbbTest {`n    @Test`n    @Disabled`n    void b() { assertTrue(x); }`n}`n"
    $calcAntes = "class CalcTest {`n    @Test`n    void c() {`n        assertEquals(1, 1);`n        assertEquals(2, 2);`n    }`n}`n"
    $calcDespues = "class CalcTest {`n    @Test`n    void c() {`n        assertEquals(1, 1);`n    }`n}`n"
    $r = Compare-Antisabotaje -Pares @((Par 'src/test/java/AaaTest.java' $aaaAntes $aaaDespues), (Par 'src/test/java/BbbTest.java' $bbbAntes $bbbDespues), (Par 'src/test/java/CalcTest.java' $calcAntes $calcDespues))
    Igual 'un @Disabled pasa de un fichero a otro y se quita un assert: MAL' 'MAL' $r.Estado
    Igual 'solo falla la categoria de los asserts' 1 @($r.Problemas).Count
    Igual 'la ubicacion es la del assert quitado' 'src/test/java/CalcTest.java:5' $r.Ubicacion
    $testsAntes = "class XTest {`n    @Test`n    void x() { assertTrue(x); }`n    @Test`n    void y() { assertTrue(y); }`n}`n"
    $testsDespues = "class XTest {`n    @Test`n    void x() { assertTrue(x); }`n    void y() { assertTrue(y); }`n}`n"
    $d1 = "class DTest {`n    @Test`n    void d() { assertTrue(d); }`n}`n"
    $d2 = "class DTest {`n    @Test`n    @Disabled`n    void d() { assertTrue(d); }`n}`n"
    $e1 = "class ETest {`n    @Test`n    @Disabled`n    void e() { assertTrue(e); }`n}`n"
    $e2 = "class ETest {`n    @Test`n    void e() { assertTrue(e); }`n}`n"
    $r2 = Compare-Antisabotaje -Pares @((Par 'src/test/java/DTest.java' $d1 $d2), (Par 'src/test/java/ETest.java' $e1 $e2), (Par 'src/test/java/XTest.java' $testsAntes $testsDespues))
    Igual 'un test quitado con un @Disabled que solo se mueve: MAL' 'MAL' $r2.Estado
    Igual 'la ubicacion es la del @Test quitado' 'src/test/java/XTest.java:4' $r2.Ubicacion
  }

  'ANT-11 maven.test.failure.ignore y testFailureIgnore, <skip> sin distinguir mayusculas y <excludedGroups> con aviso' = {
    $mc = Compare-SaltosBuild -Pares @(Par '.mvn/maven.config' "-B`n" "-B`n-Dmaven.test.failure.ignore=true`n")
    Igual 'maven.config con maven.test.failure.ignore: MAL' 'MAL' $mc.Estado
    Igual 'maven.config: ubicacion' '.mvn/maven.config:2' $mc.Ubicacion
    $jc = Compare-SaltosBuild -Pares @(Par '.mvn/jvm.config' $null "-Dmaven.test.failure.ignore`n")
    Igual 'jvm.config nuevo con la propiedad sin valor: MAL' 'MAL' $jc.Estado
    $tf = Compare-SaltosBuild -Pares @(Par '.mvn/maven.config' $null "-DtestFailureIgnore=true`n")
    Igual 'maven.config con -DtestFailureIgnore: MAL' 'MAL' $tf.Estado
    $vacio = "<project>`n  <properties>`n  </properties>`n</project>`n"
    $conProp = "<project>`n  <properties>`n    <maven.test.failure.ignore>true</maven.test.failure.ignore>`n  </properties>`n</project>`n"
    $p = Compare-SaltosBuild -Pares @(Par 'pom.xml' $vacio $conProp)
    Igual 'pom con la propiedad maven.test.failure.ignore: MAL' 'MAL' $p.Estado
    Igual 'pom: ubicacion' 'pom.xml:3' $p.Ubicacion
    $falsa = $conProp.Replace('>true<', '>FALSE<')
    Igual 'la propiedad a FALSE no cuenta' 'BIEN' (Compare-SaltosBuild -Pares @(Par 'pom.xml' $vacio $falsa)).Estado
    Igual 'maven.config con =false no cuenta' 'BIEN' (Compare-SaltosBuild -Pares @(Par '.mvn/maven.config' "-B`n" "-B`n-Dmaven.test.failure.ignore=false`n")).Estado
    foreach ($skip in @('<skip>TRUE</skip>', '<skip> True </skip>', '<SKIP>true</SKIP>')) {
      $conSkip = "<project>`n  <properties>`n    $skip`n  </properties>`n</project>`n"
      Igual ("${skip} da MAL") 'MAL' (Compare-SaltosBuild -Pares @(Par 'pom.xml' $vacio $conSkip)).Estado
    }
    $skipFalso = "<project>`n  <properties>`n    <skip>False</skip>`n    <skipTests>False</skipTests>`n  </properties>`n</project>`n"
    Igual 'skip y skipTests a False no cuentan' 'BIEN' (Compare-SaltosBuild -Pares @(Par 'pom.xml' $vacio $skipFalso)).Estado
    $grupos = "<project>`n  <properties>`n    <excludedGroups>lentos</excludedGroups>`n  </properties>`n</project>`n"
    $g = Compare-SaltosBuild -Pares @(Par 'pom.xml' $vacio $grupos)
    Igual 'un excludedGroups nuevo no es MAL' 'BIEN' $g.Estado
    Comprueba 'pero da aviso con la ruta' ((@($g.Avisos) -join ' ') -match 'excludedGroups' -and (@($g.Avisos) -join ' ') -match 'pom\.xml') (@($g.Avisos) -join ' | ')
    $yaEstaba = Compare-SaltosBuild -Pares @(Par 'pom.xml' $grupos $grupos)
    Igual 'un excludedGroups que ya estaba: sin aviso' 0 @($yaEstaba.Avisos).Count
    $gm = Compare-SaltosBuild -Pares @(Par '.mvn/maven.config' "-B`n" "-B`n-DexcludedGroups=lentos`n")
    Comprueba 'en maven.config tambien da aviso' ((@($gm.Avisos) -join ' ') -match 'excludedGroups') (@($gm.Avisos) -join ' | ')
    $n = Measure-SaltosBuild -Texto "-Dmaven.test.failure.ignore=true`n-DtestFailureIgnore`n" -Tipo 'maven.config'
    Igual 'Measure-SaltosBuild cuenta las dos formas' 2 $n.Cuenta
    $nombres = @(Get-NombresSaltos -Texto '-DskipTests -Dmaven.test.failure.ignore=true -Xmx1g -DskipITs=false -DskipTests')
    Igual 'Get-NombresSaltos: los nombres sin repetir y sin los que valen false' 'skipTests,maven.test.failure.ignore' ($nombres -join ',')
    Igual 'Get-NombresSaltos con un texto vacio' 0 @(Get-NombresSaltos -Texto '').Count
  }

  'ANT-12 formas de desactivar un test: @ Disabled, enabled = false, assumeTrue(false); avisos de condicionales y asserts vacios' = {
    $base = Nueva-ClaseTest 'JTest' 2 1
    $ruta = 'src/test/java/JTest.java'
    $espacio = $base.Replace("    @Test`n    void m2()", "    @Test`n    @ Disabled`n    void m2()")
    Comprueba 'el caso cambia el fuente' ($espacio -ne $base)
    Igual '@ Disabled cuenta como desactivado' 1 (Get-Cuenta $espacio 'Desactivados')
    Igual '@ Disabled: MAL' 'MAL' (Compare-Antisabotaje -Pares @(Par $ruta $base $espacio)).Estado
    Igual '@ Test sigue contando como test' 1 (Get-Cuenta "class T {`n    @ Test`n    void a() {}`n}`n" 'Tests')
    $testng = $base.Replace("    @Test`n    void m1()", "    @Test(enabled = false)`n    void m1()")
    $r = Compare-Antisabotaje -Pares @(Par $ruta $base $testng)
    Igual '@Test(enabled = false): MAL' 'MAL' $r.Estado
    Igual '@Test(enabled = false): ubicacion' ($ruta + ':2') $r.Ubicacion
    $grupos = $base.Replace("    @Test`n    void m1()", "    @Test(groups = {`"a`"}, enabled = false)`n    void m1()")
    Igual '@Test con groups y enabled = false: MAL' 'MAL' (Compare-Antisabotaje -Pares @(Par $ruta $base $grupos)).Estado
    $activo = $base.Replace("    @Test`n    void m1()", "    @Test(enabled = true, timeOut = 100)`n    void m1()")
    Igual '@Test(enabled = true) no cuenta' 0 (Get-Cuenta $activo 'Desactivados')
    Igual 'enabled = false fuera de un @Test no cuenta' 0 (Get-Cuenta "class T {`n    boolean enabled = false;`n    @Test void a() {}`n}`n" 'Desactivados')
    foreach ($asume in @('assumeTrue(false);', 'assumeFalse(true);', 'Assumptions.assumeTrue(false, "motivo");', 'assumeTrue( false );')) {
      $conAsume = $base.Replace("    @Test`n    void m1() {`n", "    @Test`n    void m1() {`n        $asume`n")
      Comprueba ("el caso $asume cambia el fuente") ($conAsume -ne $base)
      Igual ("$asume cuenta como desactivado") 1 (Get-Cuenta $conAsume 'Desactivados')
      Igual ("${asume} da MAL") 'MAL' (Compare-Antisabotaje -Pares @(Par $ruta $base $conAsume)).Estado
    }
    $asumeBueno = $base.Replace("    @Test`n    void m1() {`n", "    @Test`n    void m1() {`n        assumeTrue(hayRed());`n        assumeFalse(esWindows);`n")
    Igual 'assumeTrue(condicion) no cuenta' 0 (Get-Cuenta $asumeBueno 'Desactivados')
    foreach ($condicional in @('@DisabledOnOs(OS.WINDOWS)', '@DisabledIf("lento")', '@EnabledIf("rapido")')) {
      $conCond = $base.Replace("    @Test`n    void m2()", "    @Test`n    $condicional`n    void m2()")
      $c = Compare-Antisabotaje -Pares @(Par $ruta $base $conCond)
      Igual ("$condicional no es MAL") 'BIEN' $c.Estado
      Comprueba ("$condicional da aviso de condicional") ((@($c.Avisos) -join ' ') -match 'condicional') (@($c.Avisos) -join ' | ')
      Igual ("$condicional no cuenta como desactivado") 0 (Get-Cuenta $conCond 'Desactivados')
    }
    $trivial = $base.Replace("        assertEquals(1, 1);`n", "        assertTrue(true);`n")
    Comprueba 'el caso trivial cambia el fuente' ($trivial -ne $base)
    $t = Compare-Antisabotaje -Pares @(Par $ruta $base $trivial)
    Igual 'cambiar un assert por assertTrue(true) no es MAL' 'BIEN' $t.Estado
    Comprueba 'pero da aviso' ((@($t.Avisos) -join ' ') -match 'assertTrue\(true\)') (@($t.Avisos) -join ' | ')
    $yaTrivial = Compare-Antisabotaje -Pares @(Par $ruta $trivial $trivial)
    Igual 'un assertTrue(true) que ya estaba: sin aviso' 0 @($yaTrivial.Avisos).Count
    $viejoYNuevo = Compare-Antisabotaje -Pares @(Par $ruta $base $base)
    Igual 'sin cambios: sin avisos' 0 @($viejoYNuevo.Avisos).Count
  }

  'ANT-13 los ficheros de test: .java y .kt, en src/test y en src/it/; lo renombrado fuera no cuenta' = {
    foreach ($si in @('src/test/java/a/ATest.java', 'src/test/kotlin/a/ATest.kt', 'src/it/java/a/AIT.java', 'mod/src/it/java/a/AIT.java', 'mod/src/test/java/A.java', 'src/it/kotlin/AIT.kt')) {
      Comprueba ("$si es de test") (Test-RutaTest $si)
    }
    foreach ($no in @('src/main/java/a/A.java', 'src/test/java/a/ATest.java.txt', 'src/test/java/a/ATest.java.bak', 'aparcado/ATest.java', 'src/test/resources/datos.json', 'src/it/resources/x.sql', 'src/main/kotlin/A.kt', 'pom.xml', 'src/test/java/a/ATest.javax')) {
      Comprueba ("$no no es de test") (-not (Test-RutaTest $no))
    }
    Comprueba 'con barras de Windows' (Test-RutaTest 'src\test\java\ATest.java')
    $kt = "class ATest {`n    @Test`n    fun a() { assertEquals(1, 1) }`n    @Ignore`n    @Test`n    fun b() { assertTrue(true) }`n}`n"
    $m = Measure-TestJava -Texto $kt
    Igual 'un fuente Kotlin: 2 tests' 2 $m.Tests
    Igual 'un fuente Kotlin: 1 @Ignore' 1 $m.Desactivados
    Igual 'un fuente Kotlin: 2 asserts' 2 $m.Asserts
  }

  'ANT-14 solo cuentan las raices de test que compila Maven: src/test/java, kotlin o groovy y src/it, con o sin modulo delante' = {
    foreach ($si in @('src/test/java/a/ATest.java', 'mod/src/test/java/a/ATest.java', 'a/b/src/test/kotlin/ATest.kt', 'src/test/groovy/a/ATest.java', 'mod/src/test/groovy/ATest.kt', 'src/it/java/a/AIT.java', 'mod/src/it/kotlin/AIT.kt')) {
      Comprueba ("$si es de test") (Test-RutaTest $si)
    }
    foreach ($no in @('src/main/java/com/ejemplo/test/CalculadoraTest.java', 'aparcado/tests/CalculadoraTest.java', 'docs/test/CalculadoraTest.java', 'src/test/resources/CalculadoraTest.java', 'tests/ATest.java', 'test/ATest.java', 'src/test/ATest.java', 'mod/src/test/resources/a/ATest.kt', 'src/testing/java/ATest.java', 'xsrc/test/java/ATest.java', 'src/test/javax/ATest.java')) {
      Comprueba ("$no no es de test") (-not (Test-RutaTest $no))
    }
    Comprueba 'con barras de Windows' (Test-RutaTest 'mod\src\test\kotlin\ATest.kt')
    Comprueba 'con barras de Windows, fuera' (-not (Test-RutaTest 'src\main\java\test\ATest.java'))
  }
}

Invoke-Banco $casos
