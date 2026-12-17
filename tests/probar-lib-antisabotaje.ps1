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
}

Invoke-Banco $casos
