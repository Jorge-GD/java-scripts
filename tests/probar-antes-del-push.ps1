# probar-antes-del-push.ps1 - Pruebas de antes-del-push.ps1 (contrato 5.10): las comprobaciones sin IA, cada una BIEN, MAL o SIN MEDIR.
# Usa el repo de juguete, el falso de mvn y git real. Solo ASCII.
param([string]$Dir = '', [string]$Solo = '', [switch]$Conservar)
. (Join-Path $PSScriptRoot 'comun-pruebas.ps1')

# ============================== AYUDAS DE ESTE BANCO ==============================
$nombresChecks = @('veredicto', 'rama', 'tests', 'cobertura', 'puertas', 'saltos', 'marcadores', 'parent', 'titulo')
$fuente = 'src/main/java/com/ejemplo/Calculadora.java'
$testFuente = 'src/test/java/com/ejemplo/CalculadoraTest.java'

function Git-J($Esc, [string]$Repo, [string[]]$A) { return Invoke-GitJuguete -Repo $Repo -Raiz $Esc.Raiz -Argumentos $A }

function Captura([scriptblock]$Bloque) {
  try { [void](Invoke-Command -ScriptBlock $Bloque); return $null }
  catch { return $_ }
}

# La linea (1 en adelante) del primer renglon de un texto que lleva el fragmento, o 0.
function Linea-De([string]$Texto, [string]$Fragmento) {
  $lineas = @($Texto -split '\r?\n')
  for ($i = 0; $i -lt $lineas.Count; $i++) { if ($lineas[$i].Contains($Fragmento)) { return ($i + 1) } }
  return 0
}

# Un repo listo para antes-del-push: rama feature/tk-1 sobre main, con el arreglo, un parent en el pom y un commit con titulo bueno.
# -SinArreglo deja el fallo de la Calculadora. -Cambios es un bloque (param($repo)) que toca ficheros antes del commit.
# Los ajustes del repo llevan todo configurado; -Ajustes pisa claves y -SinAjustes no escribe el fichero.
function Nuevo-RepoPush($Esc, [string]$Nombre = 'repo', [switch]$SinArreglo, [switch]$SinAjustes, [hashtable]$Ajustes = @{}, [scriptblock]$Cambios = $null, [string]$Asunto = 'TK-1 arregla la suma') {
  $repo = Nuevo-Juguete $Esc $Nombre
  [void](Git-J $Esc $repo @('checkout', '-q', '-b', 'feature/tk-1'))
  if (-not $SinArreglo) { Arregla-Juguete $repo }
  $pom = Lee $repo 'pom.xml'
  $conParent = $pom.Replace("  <groupId>com.ejemplo</groupId>`n  <artifactId>juguete</artifactId>", "  <parent>`n    <groupId>org.ejemplo</groupId>`n    <artifactId>padre-prueba</artifactId>`n    <version>2.7.18</version>`n  </parent>`n`n  <groupId>com.ejemplo</groupId>`n  <artifactId>juguete</artifactId>")
  Comprueba 'el pom de juguete lleva el parent' ($conParent -ne $pom)
  Escribe $repo 'pom.xml' $conParent
  if ($null -ne $Cambios) { Invoke-Command -ScriptBlock $Cambios -ArgumentList $repo }
  [void](Git-J $Esc $repo @('add', '--', 'pom.xml', 'src'))
  [void](Git-J $Esc $repo @('commit', '-q', '-m', $Asunto))
  if (-not $SinAjustes) {
    $cfg = [ordered]@{
      RamaBase = 'main'
      TituloPatron = '^TK-\d+ '
      CoberturaMinimaLineas = 50
      MarcadoresProhibidos = 'NO-SUBIR'
      MarcadoresCarpetas = @('src', 'no-existe')
      PomParentArtefacto = 'padre-prueba'
      PomParentMinimo = '2.7.0'
    }
    foreach ($k in $Ajustes.Keys) { $cfg[$k] = $Ajustes[$k] }
    Write-Psd1 (Join-Ruta $repo '.git/info/java-scripts.psd1') $cfg
  }
  return $repo
}

function Corre-Push($Esc, [string]$Repo, [string[]]$Extra = @()) {
  return (Lanzar (Join-Path $Esc.Kit 'antes-del-push.ps1') (@('-Repo', $Repo) + $Extra) 120)
}

# La linea de una comprobacion en la salida, o ''.
function Get-Check($R, [string]$Nombre) {
  foreach ($l in @($R.Salida -split '\r?\n')) {
    if ($l -match ('^\[(BIEN|MAL|SIN MEDIR)\] +' + $Nombre + ' ')) { return $l }
  }
  return ''
}

function Get-LineasCheck($R) { return @(($R.Salida -split '\r?\n') | Where-Object { $_ -match '^\[(BIEN|MAL|SIN MEDIR)\] ' }) }

function Cuenta-Llamadas($Esc, [string]$Programa) { return @(Lee-Registro $Esc $Programa | Where-Object { @($_.argumentos) -notcontains '--version' }).Count }

# Un repo con su propia base: main lleva lo que ponga -EnMain y la rama feature/tk-1, lo que ponga -EnRama (despues del arreglo del juguete).
# Cada bloque recibe la ruta del repo. Los ajustes son RamaBase y TituloPatron; -Ajustes pisa o anade claves.
function Nuevo-RepoBase($Esc, [string]$Nombre, [scriptblock]$EnMain = $null, [scriptblock]$EnRama = $null, [hashtable]$Ajustes = @{}) {
  $repo = Nuevo-Juguete $Esc $Nombre
  $rutas = @('pom.xml', 'src', '.mvn')
  if ($null -ne $EnMain) {
    Invoke-Command -ScriptBlock $EnMain -ArgumentList $repo
    [void](Git-J $Esc $repo (@('add', '--') + @($rutas | Where-Object { Test-Path -LiteralPath (Join-Ruta $repo $_) })))
    [void](Git-J $Esc $repo @('commit', '-q', '-m', 'base'))
  }
  [void](Git-J $Esc $repo @('checkout', '-q', '-b', 'feature/tk-1'))
  Arregla-Juguete $repo
  if ($null -ne $EnRama) { Invoke-Command -ScriptBlock $EnRama -ArgumentList $repo }
  [void](Git-J $Esc $repo (@('add', '--') + @($rutas | Where-Object { Test-Path -LiteralPath (Join-Ruta $repo $_) })))
  [void](Git-J $Esc $repo @('commit', '-q', '-m', 'TK-1 cambios'))
  $cfg = [ordered]@{ RamaBase = 'main'; TituloPatron = '^TK-\d+ ' }
  foreach ($k in $Ajustes.Keys) { $cfg[$k] = $Ajustes[$k] }
  Write-Psd1 (Join-Ruta $repo '.git/info/java-scripts.psd1') $cfg
  return $repo
}

# Pisa claves de los ajustes de un repo ya creado (lee el fichero y lo escribe otra vez).
function Cambia-Ajustes([string]$Repo, [hashtable]$Cambios) {
  $ruta = Join-Ruta $Repo '.git/info/java-scripts.psd1'
  $cfg = [ordered]@{}
  $leido = Import-PowerShellDataFile -Path $ruta
  foreach ($k in $leido.Keys) { $cfg[$k] = $leido[$k] }
  foreach ($k in $Cambios.Keys) { $cfg[$k] = $Cambios[$k] }
  Write-Psd1 $ruta $cfg
}

# Un informe de Surefire de una sola clase con un caso, para escribirlo a mano: -Estado es pasa o saltado; -Errores y -Fallos son los
# atributos de la suite.
function Get-XmlSuite([string]$Clase, [string]$Estado, [int]$Errores = 0, [int]$Fallos = 0) {
  $caso = '  <testcase name="sumaDosNumeros" classname="' + $Clase + '" time="0.01"/>'
  if ($Estado -eq 'saltado') { $caso = '  <testcase name="sumaDosNumeros" classname="' + $Clase + '" time="0.01"><skipped/></testcase>' }
  return ('<?xml version="1.0" encoding="UTF-8"?>' + "`n" + '<testsuite name="' + $Clase + '" tests="1" errors="' + $Errores + '" failures="' + $Fallos + '" skipped="0">' + "`n" + $caso + "`n</testsuite>`n")
}

$casos = [ordered]@{
  'APU-01 rama limpia con todo configurado y en verde: 9 lineas sin MAL, en orden, y salida 0' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-RepoPush $esc
    $env:FALSO_MVN = 'verify'
    $r = Corre-Push $esc $repo @('-Construir')
    Igual 'salida 0' 0 $r.Codigo
    $lineas = @(Get-LineasCheck $r)
    Igual 'nueve lineas' 9 $lineas.Count
    for ($i = 0; $i -lt 9; $i++) {
      $esperado = '[BIEN]'.PadRight(11) + ' ' + $nombresChecks[$i].PadRight(12)
      if ($i -lt $lineas.Count) { Comprueba ('la linea ' + ($i + 1) + ' es ' + $nombresChecks[$i] + ' en BIEN') ($lineas[$i].StartsWith($esperado)) $lineas[$i] }
    }
    Comprueba 'el encabezado dice rama y base' ($r.Salida -match '(?m)^Antes del push: rama feature/tk-1 contra main') $r.Salida
    Comprueba 'el encabezado avisa de que no hay fetch' ($r.Salida -match '(?m)^Antes del push: .*fetch') $r.Salida
    Comprueba 'el resumen' ($r.Salida -match '(?m)^Resumen: 9 BIEN, 0 MAL, 0 SIN MEDIR') $r.Salida
    Comprueba 'puertas dice que la base es local' ((Get-Check $r 'puertas') -match 'base local') (Get-Check $r 'puertas')
    Comprueba 'veredicto: build verde sobre este arbol' ((Get-Check $r 'veredicto') -match 'build verde sobre este arbol') (Get-Check $r 'veredicto')
    Comprueba 'tests: 1 test' ((Get-Check $r 'tests') -match '1 tests \(1 ejecutados, 0 saltados\)') (Get-Check $r 'tests')
    Comprueba 'rama limpia' ((Get-Check $r 'rama') -match "rama 'feature/tk-1' limpia") (Get-Check $r 'rama')
    Comprueba 'escribe la ruta de su carpeta' ($r.Salida -match 'antes-del-push') $r.Salida
  }

  'APU-02 con -Construir, un build rojo da veredicto MAL y salida 1' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-RepoPush $esc -SinArreglo
    $r = Corre-Push $esc $repo @('-Construir')
    Igual 'salida 1' 1 $r.Codigo
    $v = Get-Check $r 'veredicto'
    Comprueba 'veredicto MAL' ($v.StartsWith('[MAL]')) $v
    Comprueba 'dice el estado y una linea clave' ($v -match 'FALLA' -and $v -match 'sumaDosNumeros') $v
    $guardado = Get-Veredicto -Repo $repo
    Comprueba 'se guarda el veredicto' ($null -ne $guardado -and $guardado.Estado -eq 'MAL') ''
    $env:FALSO_MVN = 'toca-arbol'
    $r2 = Corre-Push $esc $repo @('-Construir')
    $v2 = Get-Check $r2 'veredicto'
    Comprueba 'si el build cambia ficheros del arbol, MAL' ($v2.StartsWith('[MAL]') -and $v2 -match 'el build cambio ficheros del arbol') $v2
  }

  'APU-03 arbol sucio en una rama main: un solo MAL que dice las dos cosas; HEAD suelto: MAL' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-Juguete $esc
    Escribe $repo 'sucio.txt' 'algo'
    $r = Corre-Push $esc $repo
    $ramas = @(@($r.Salida -split '\r?\n') | Where-Object { $_ -match '^\[MAL\] +rama ' })
    Igual 'una sola linea de rama en MAL' 1 $ramas.Count
    Comprueba 'dice arbol sucio y rama protegida' ($ramas.Count -eq 1 -and $ramas[0] -match 'arbol sucio' -and $ramas[0] -match 'rama protegida: main') ($ramas -join '|')
    Comprueba 'con el fichero sin seguimiento' ($ramas.Count -eq 1 -and $ramas[0].Contains('sucio.txt')) ($ramas -join '|')
    Igual 'salida 1' 1 $r.Codigo
    $limpio = Nuevo-RepoPush $esc 'repo2'
    $sha = (Invoke-Git -Repo $limpio -Argumentos @('rev-parse', 'HEAD')).Salida.Trim()
    [void](Git-J $esc $limpio @('checkout', '-q', $sha))
    $r2 = Corre-Push $esc $limpio
    $rama2 = Get-Check $r2 'rama'
    Comprueba 'HEAD suelto: MAL' ($rama2.StartsWith('[MAL]') -and $rama2 -match 'HEAD suelto') $rama2
    $mayus = Nuevo-RepoPush $esc 'repo3' -Ajustes @{ RamasProtegidas = @('FEATURE/TK-1') }
    $rama3 = Get-Check (Corre-Push $esc $mayus) 'rama'
    Comprueba 'una rama protegida de los ajustes, sin distinguir mayusculas: MAL' ($rama3.StartsWith('[MAL]') -and $rama3 -match 'rama protegida') $rama3
  }

  'APU-04 un caso rojo en Surefire: MAL con fichero:linea; un informe viejo: SIN MEDIR; un pom sin informes: MAL' = {
    $esc = Nuevo-Escenario
    $rojo = Nuevo-RepoPush $esc 'rojo' -SinArreglo
    $r = Corre-Push $esc $rojo @('-Construir')
    $t = Get-Check $r 'tests'
    Comprueba 'caso rojo: MAL con la ubicacion' ($t.StartsWith('[MAL]') -and $t -match 'fallaron 1 test\(s\) de 1' -and $t.Contains($testFuente + ':9')) $t
    $verde = Nuevo-RepoPush $esc 'verde'
    $env:FALSO_MVN = 'verify'
    [void](Corre-Push $esc $verde @('-Construir'))
    $futuro = [DateTime]::UtcNow.AddHours(1)
    [System.IO.File]::SetLastWriteTimeUtc((Join-Ruta $verde $fuente), $futuro)
    $r2 = Corre-Push $esc $verde
    $t2 = Get-Check $r2 'tests'
    Comprueba 'informe viejo: SIN MEDIR' ($t2.StartsWith('[SIN MEDIR]') -and $t2 -match 'informes viejos') $t2
    $c2 = Get-Check $r2 'cobertura'
    Comprueba 'cobertura vieja: SIN MEDIR' ($c2.StartsWith('[SIN MEDIR]') -and $c2 -match 'viejo') $c2
    $sin = Nuevo-RepoPush $esc 'sin'
    $t3 = Get-Check (Corre-Push $esc $sin) 'tests'
    Comprueba 'pom sin informes: MAL' ($t3.StartsWith('[MAL]') -and $t3 -match 'pom.xml') $t3
  }

  'APU-05 cobertura de lineas por debajo del minimo: MAL' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-RepoPush $esc
    Escribe $esc.Raiz 'jacoco-bajo.csv' "GROUP,PACKAGE,CLASS,INSTRUCTION_MISSED,INSTRUCTION_COVERED,BRANCH_MISSED,BRANCH_COVERED,LINE_MISSED,LINE_COVERED`nprueba,com.ejemplo,Clase,9,1,0,0,9,1`n"
    $env:FALSO_MVN = 'verify'
    $env:FALSO_JACOCO = Join-Ruta $esc.Raiz 'jacoco-bajo.csv'
    $r = Corre-Push $esc $repo @('-Construir')
    $c = Get-Check $r 'cobertura'
    Comprueba 'MAL con el porcentaje y el minimo' ($c.StartsWith('[MAL]') -and $c -match 'lineas 10\.0 % < 50\.0 %') $c
    Igual 'salida 1' 1 $r.Codigo
    $ramas = Nuevo-RepoPush $esc 'ramas' -Ajustes @{ CoberturaMinimaRamas = 80 }
    Escribe $esc.Raiz 'jacoco-alto.csv' "GROUP,PACKAGE,CLASS,INSTRUCTION_MISSED,INSTRUCTION_COVERED,BRANCH_MISSED,BRANCH_COVERED,LINE_MISSED,LINE_COVERED`nprueba,com.ejemplo,Clase,0,9,5,5,1,9`n"
    $env:FALSO_JACOCO = Join-Ruta $esc.Raiz 'jacoco-alto.csv'
    $c2 = Get-Check (Corre-Push $esc $ramas @('-Construir')) 'cobertura'
    Comprueba 'las ramas por debajo del minimo tambien dan MAL' ($c2.StartsWith('[MAL]') -and $c2 -match 'ramas 50\.0 % < 80\.0 %') $c2
  }

  'APU-06 un @Disabled anadido en la rama: MAL con la ubicacion' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-RepoPush $esc -Cambios {
      param($repo)
      Escribe $repo $testFuente ((Lee $repo $testFuente).Replace("    @Test`n", "    @Test`n    @Disabled`n"))
    }
    [void](Git-J $esc $repo @('update-ref', 'refs/remotes/origin/main', 'refs/heads/main'))
    $r = Corre-Push $esc $repo
    $p = Get-Check $r 'puertas'
    $linea = Linea-De (Lee $repo $testFuente) '@Disabled'
    Comprueba 'MAL con @Disabled y su ubicacion' ($p.StartsWith('[MAL]') -and $p -match '@Disabled/@Ignore' -and $p.EndsWith($testFuente + ':' + $linea)) $p
    Comprueba 'con origin/main, la base es origin/main' ($p -match 'origin/main' -and $r.Salida -match 'contra origin/main') $r.Salida
    $s = Get-Check $r 'saltos'
    Comprueba 'los saltos siguen en BIEN' ($s.StartsWith('[BIEN]')) $s
    Igual 'salida 1' 1 $r.Codigo
  }

  'APU-07 un marcador encontrado: MAL fichero:linea; una regex que no vale: MAL' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-RepoPush $esc -Cambios {
      param($repo)
      Escribe $repo $fuente ((Lee $repo $fuente) + "// NO-SUBIR esto`n")
    }
    $r = Corre-Push $esc $repo
    $m = Get-Check $r 'marcadores'
    $linea = Linea-De (Lee $repo $fuente) 'NO-SUBIR'
    Comprueba 'MAL con fichero:linea' ($m.StartsWith('[MAL]') -and $m.EndsWith($fuente + ':' + $linea)) $m
    $mala = Nuevo-RepoPush $esc 'repo2' -Ajustes @{ MarcadoresProhibidos = '(' }
    $m2 = Get-Check (Corre-Push $esc $mala) 'marcadores'
    Comprueba 'una regex que no vale: MAL' ($m2.StartsWith('[MAL]') -and $m2 -match 'expresion regular') $m2
    $sinCarpeta = Nuevo-RepoPush $esc 'repo3' -Ajustes @{ MarcadoresCarpetas = @('no-existe') }
    $m3 = Get-Check (Corre-Push $esc $sinCarpeta) 'marcadores'
    Comprueba 'ninguna carpeta existe: SIN MEDIR' ($m3.StartsWith('[SIN MEDIR]') -and $m3 -match 'no-existe') $m3
    $limpio = Nuevo-RepoPush $esc 'repo4'
    $m4 = Get-Check (Corre-Push $esc $limpio) 'marcadores'
    Comprueba 'una carpeta que no existe se ignora y sin marcadores: BIEN' ($m4.StartsWith('[BIEN]')) $m4
  }

  'APU-08 un parent por debajo del minimo: MAL pom.xml:linea' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-RepoPush $esc -Ajustes @{ PomParentMinimo = '2.8.0' }
    $r = Corre-Push $esc $repo
    $p = Get-Check $r 'parent'
    $linea = Linea-De (Lee $repo 'pom.xml') '<version>2.7.18</version>'
    Comprueba 'MAL con la linea de la version' ($p.StartsWith('[MAL]') -and $p -match '2\.7\.18' -and $p -match '2\.8\.0' -and $p.EndsWith('pom.xml:' + $linea)) $p
    $otro = Nuevo-RepoPush $esc 'repo2' -Ajustes @{ PomParentArtefacto = 'otro-padre' }
    $p2 = Get-Check (Corre-Push $esc $otro) 'parent'
    Comprueba 'otro parent: SIN MEDIR' ($p2.StartsWith('[SIN MEDIR]') -and $p2 -match 'otro-padre') $p2
    $sinPom = Nuevo-Juguete $esc 'repo3'
    [void](Git-J $esc $sinPom @('checkout', '-q', '-b', 'feature/x'))
    Write-Psd1 (Join-Ruta $sinPom '.git/info/java-scripts.psd1') ([ordered]@{ PomParentArtefacto = 'padre-prueba'; PomParentMinimo = '2.7.0' })
    $p3 = Get-Check (Corre-Push $esc $sinPom) 'parent'
    Comprueba 'un pom sin parent: SIN MEDIR' ($p3.StartsWith('[SIN MEDIR]')) $p3
  }

  'APU-09 un titulo sin el patron: MAL' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-RepoPush $esc
    $t1 = Get-Check (Corre-Push $esc $repo @('-Titulo', 'arregla la suma')) 'titulo'
    Comprueba 'un -Titulo sin el patron: MAL' ($t1.StartsWith('[MAL]') -and $t1 -match 'arregla la suma') $t1
    $t2 = Get-Check (Corre-Push $esc $repo @('-Titulo', 'TK-9 vale')) 'titulo'
    Comprueba 'un -Titulo con el patron: BIEN' ($t2.StartsWith('[BIEN]')) $t2
    $malo = Nuevo-RepoPush $esc 'repo2' -Asunto 'arregla la suma'
    $t3 = Get-Check (Corre-Push $esc $malo) 'titulo'
    Comprueba 'el asunto del commit propio sin el patron: MAL' ($t3.StartsWith('[MAL]') -and $t3 -match 'arregla la suma') $t3
    $regex = Nuevo-RepoPush $esc 'repo3' -Ajustes @{ TituloPatron = '(' }
    $t4 = Get-Check (Corre-Push $esc $regex) 'titulo'
    Comprueba 'una regex que no vale: MAL con ese motivo' ($t4.StartsWith('[MAL]') -and $t4 -match 'expresion regular') $t4
    $sinCommits = Nuevo-Juguete $esc 'repo4'
    [void](Git-J $esc $sinCommits @('checkout', '-q', '-b', 'feature/x'))
    Write-Psd1 (Join-Ruta $sinCommits '.git/info/java-scripts.psd1') ([ordered]@{ RamaBase = 'main'; TituloPatron = '^TK-\d+ ' })
    $t5 = Get-Check (Corre-Push $esc $sinCommits) 'titulo'
    Comprueba 'sin commits propios ni -Titulo: SIN MEDIR' ($t5.StartsWith('[SIN MEDIR]') -and $t5 -match 'commits propios') $t5
  }

  'APU-10 un skipTests anadido al pom en la rama: MAL en saltos' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-RepoPush $esc -Cambios {
      param($repo)
      $pom = Lee $repo 'pom.xml'
      Escribe $repo 'pom.xml' $pom.Replace('<project.build.sourceEncoding>UTF-8</project.build.sourceEncoding>', "<project.build.sourceEncoding>UTF-8</project.build.sourceEncoding>`n    <skipTests>true</skipTests>")
    }
    $r = Corre-Push $esc $repo
    $s = Get-Check $r 'saltos'
    $linea = Linea-De (Lee $repo 'pom.xml') '<skipTests>true</skipTests>'
    Comprueba 'MAL con pom.xml:linea' ($s.StartsWith('[MAL]') -and $s.EndsWith('pom.xml:' + $linea)) $s
    Igual 'salida 1' 1 $r.Codigo
    $limpio = Nuevo-RepoPush $esc 'repo2'
    $env:MAVEN_OPTS = '-DskipTests -Xmx512m'
    try { $s2 = Get-Check (Corre-Push $esc $limpio) 'saltos' }
    finally { $env:MAVEN_OPTS = $null }
    Comprueba 'MAVEN_OPTS con skipTests se dice en el detalle' ($s2 -match 'MAVEN_OPTS' -and $s2 -match 'skipTests') $s2
  }

  'APU-11 sin ajustes del repo: cada comprobacion configurable da SIN MEDIR y nombra su clave; salida 0' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-RepoPush $esc -SinAjustes
    $env:FALSO_MVN = 'verify'
    $r = Corre-Push $esc $repo @('-Construir')
    Igual 'salida 0' 0 $r.Codigo
    $claves = [ordered]@{ cobertura = 'CoberturaMinimaLineas'; puertas = 'RamaBase'; saltos = 'RamaBase'; marcadores = 'MarcadoresProhibidos'; parent = 'PomParentArtefacto'; titulo = 'TituloPatron' }
    foreach ($nombre in $claves.Keys) {
      $l = Get-Check $r $nombre
      Comprueba ("$nombre en SIN MEDIR y nombra " + $claves[$nombre]) ($l.StartsWith('[SIN MEDIR]') -and $l.Contains($claves[$nombre])) $l
    }
    Comprueba 'el resumen cuenta 3 BIEN y 6 SIN MEDIR' ($r.Salida -match '(?m)^Resumen: 3 BIEN, 0 MAL, 6 SIN MEDIR') $r.Salida
  }

  'APU-12 con -Estricto, un SIN MEDIR da salida 1' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-RepoPush $esc -SinAjustes
    $env:FALSO_MVN = 'verify'
    $r1 = Corre-Push $esc $repo @('-Construir')
    Igual 'sin -Estricto, salida 0' 0 $r1.Codigo
    $r2 = Corre-Push $esc $repo @('-Estricto')
    Igual 'con -Estricto, salida 1' 1 $r2.Codigo
    $r3 = Corre-Push $esc $repo
    Igual 'otra vez sin -Estricto, salida 0' 0 $r3.Codigo
    $completo = Nuevo-RepoPush $esc 'repo2'
    $r4 = Corre-Push $esc $completo @('-Construir', '-Estricto')
    Igual 'con todo en BIEN, -Estricto da 0' 0 $r4.Codigo
  }

  'APU-13 -Construir llama una vez a mvn y guarda el veredicto; sin -Construir da vigente con 0 llamadas; editar da SIN MEDIR' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-RepoPush $esc
    $env:FALSO_MVN = 'verify'
    $r1 = Corre-Push $esc $repo @('-Construir')
    Igual 'una llamada a mvn' 1 (Cuenta-Llamadas $esc 'mvn')
    $args1 = @((Lee-Registro $esc 'mvn')[0].argumentos) -join ' '
    Igual 'con los argumentos de construir' '-B verify' $args1
    $v = Get-Veredicto -Repo $repo
    Comprueba 'el veredicto queda guardado' ($null -ne $v -and $v.Estado -eq 'BIEN') ''
    $r2 = Corre-Push $esc $repo
    $l2 = Get-Check $r2 'veredicto'
    Comprueba 'vigente' ($l2.StartsWith('[BIEN]') -and $l2 -match '\(vigente\)') $l2
    Igual 'sigue habiendo una llamada' 1 (Cuenta-Llamadas $esc 'mvn')
    Escribe $repo $fuente ((Lee $repo $fuente) + "// otra cosa`n")
    $r3 = Corre-Push $esc $repo
    $l3 = Get-Check $r3 'veredicto'
    Comprueba 'tras editar, SIN MEDIR' ($l3.StartsWith('[SIN MEDIR]') -and $l3 -match 'usa -Construir') $l3
    Igual 'ni asi llama a mvn' 1 (Cuenta-Llamadas $esc 'mvn')
    $nuevo = Nuevo-RepoPush $esc 'repo2'
    $l4 = Get-Check (Corre-Push $esc $nuevo) 'veredicto'
    Comprueba 'sin veredicto, SIN MEDIR' ($l4.StartsWith('[SIN MEDIR]') -and $l4 -match 'sin veredicto: usa -Construir') $l4
  }

  'APU-14 una carpeta sin git: salida 3' = {
    $esc = Nuevo-Escenario
    $r = Corre-Push $esc (Nuevo-SinRepo $esc)
    Igual 'una carpeta sin git' 3 $r.Codigo
    Comprueba 'el mensaje dice que no es un repo' ($r.Texto -match 'repo de git') $r.Texto
    $r2 = Corre-Push $esc (Join-Path $esc.Raiz 'no-existe')
    Igual 'una carpeta que no existe' 3 $r2.Codigo
    $repo = Nuevo-RepoPush $esc 'repo'
    Actualiza-Config $esc @{ MvnExe = 'mvn-que-no-existe' }
    $r3 = Corre-Push $esc $repo @('-Construir')
    Igual '-Construir sin Maven' 3 $r3.Codigo
    Comprueba 'el mensaje nombra el programa' ($r3.Texto -match 'mvn-que-no-existe') $r3.Texto
  }

  'APU-15 tras cualquier orden, los refs, el indice y la huella no cambian; sin -Construir, mvn no recibe llamadas' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-RepoPush $esc
    Escribe $repo 'nuevo.txt' 'x'
    [void](Git-J $esc $repo @('add', '--', 'nuevo.txt'))
    Escribe $repo 'suelto.txt' 'y'
    $antes = Get-EstadoRefs -Repo $repo
    $huellaAntes = Get-HuellaArbol (Get-ManifiestoArbol -Repo $repo)
    $env:FALSO_MVN = 'verify'
    [void](Corre-Push $esc $repo)
    Igual 'sin -Construir, 0 llamadas a mvn' 0 (Cuenta-Llamadas $esc 'mvn')
    $d1 = Compare-EstadoRefs $antes (Get-EstadoRefs -Repo $repo)
    Igual 'sin -Construir, refs sin mover' 0 @($d1.RefsMovidas).Count
    Comprueba 'sin -Construir, indice igual' (-not $d1.IndiceCambiado)
    Igual 'sin -Construir, misma huella' $huellaAntes (Get-HuellaArbol (Get-ManifiestoArbol -Repo $repo))
    [void](Corre-Push $esc $repo @('-Construir', '-Estricto'))
    $d2 = Compare-EstadoRefs $antes (Get-EstadoRefs -Repo $repo)
    Igual 'con -Construir, refs sin mover' 0 @($d2.RefsMovidas).Count
    Comprueba 'con -Construir, indice igual' (-not $d2.IndiceCambiado)
    Igual 'con -Construir, misma huella' $huellaAntes (Get-HuellaArbol (Get-ManifiestoArbol -Repo $repo))
    Igual 'con -Construir, una llamada' 1 (Cuenta-Llamadas $esc 'mvn')
  }

  'APU-16 unos ajustes del repo ilegibles: salida 2 y el mensaje nombra el fichero' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-RepoPush $esc -SinAjustes
    Escribe $repo '.git/info/java-scripts.psd1' "@{ RamaBase = 'main'"
    $r = Corre-Push $esc $repo
    Igual 'salida 2' 2 $r.Codigo
    Comprueba 'nombra el fichero' ($r.Texto -match 'java-scripts\.psd1') $r.Texto
    Igual 'no se llamo a mvn' 0 (Cuenta-Llamadas $esc 'mvn')
  }

  'APU-17 un repo sin commits: se comprueba la rama y las comprobaciones con base salen SIN MEDIR' = {
    $esc = Nuevo-Escenario
    $repo = Join-Path $esc.Raiz 'vacio'
    New-Item -ItemType Directory -Path $repo -Force | Out-Null
    [void](Invoke-GitJuguete -Repo $repo -Raiz $esc.Raiz -Argumentos @('init', '-q'))
    Write-Psd1 (Join-Ruta $repo '.git/info/java-scripts.psd1') ([ordered]@{ RamaBase = 'main'; TituloPatron = '^TK-\d+ ' })
    $r = Corre-Push $esc $repo
    Comprueba 'no es un defecto del kit' ($r.Codigo -eq 0 -or $r.Codigo -eq 1) "codigo $($r.Codigo): $($r.Texto)"
    Igual 'nueve lineas' 9 @(Get-LineasCheck $r).Count
    foreach ($n in @('puertas', 'saltos', 'titulo')) {
      $l = Get-Check $r $n
      Comprueba ("$n sale SIN MEDIR") ($l.StartsWith('[SIN MEDIR]')) $l
    }
  }
  'APU-18 un test que se renombra o se mueve fuera de los tests cuenta como borrado: baja el total y es MAL' = {
    $esc = Nuevo-Escenario
    $destinos = [ordered]@{
      bak = 'src/test/java/com/ejemplo/CalculadoraTest.java.bak'
      txt = 'src/test/java/com/ejemplo/CalculadoraTest.java.txt'
      aparcado = 'src/aparcado/CalculadoraTest.java'
      main = 'src/main/java/com/ejemplo/CalculadoraTest.java'
    }
    foreach ($k in $destinos.Keys) {
      $destino = $destinos[$k]
      $repo = Nuevo-RepoPush $esc ('rn-' + $k) -Cambios {
        param($repo)
        $nuevo = Join-Ruta $repo $destino
        [void][System.IO.Directory]::CreateDirectory([System.IO.Path]::GetDirectoryName($nuevo))
        Move-Item -LiteralPath (Join-Ruta $repo $testFuente) -Destination $nuevo
      }
      $p = Get-Check (Corre-Push $esc $repo) 'puertas'
      Comprueba ("renombrar el test a ${destino}: MAL con los tests quitados") ($p.StartsWith('[MAL]') -and $p -match 'quitados 1 test\(s\)') $p
      Comprueba ("renombrar el test a ${destino}: la ubicacion es el fichero viejo") ($p.EndsWith($testFuente + ':7')) $p
    }
    $dentro = Nuevo-RepoPush $esc 'rn-dentro' -Cambios {
      param($repo)
      $nuevo = Join-Ruta $repo 'src/test/java/com/otro/CalculadoraTest.java'
      [void][System.IO.Directory]::CreateDirectory([System.IO.Path]::GetDirectoryName($nuevo))
      Move-Item -LiteralPath (Join-Ruta $repo $testFuente) -Destination $nuevo
    }
    $d = Get-Check (Corre-Push $esc $dentro) 'puertas'
    Comprueba 'un test que se mueve a otra carpeta de tests: BIEN' ($d.StartsWith('[BIEN]')) $d
    $entra = Nuevo-RepoBase $esc 'rn-entra' -EnMain {
      param($repo)
      Escribe $repo 'src/main/java/com/ejemplo/Viejo.txt' "class ViejoTest { @Test void a() { assertTrue(true); } }`n"
    } -EnRama {
      param($repo)
      Move-Item -LiteralPath (Join-Ruta $repo 'src/main/java/com/ejemplo/Viejo.txt') -Destination (Join-Ruta $repo 'src/test/java/com/ejemplo/ViejoTest.java')
    }
    $e = Get-Check (Corre-Push $esc $entra) 'puertas'
    Comprueba 'un fichero que entra en los tests como un renombrado: BIEN' ($e.StartsWith('[BIEN]')) $e
  }

  'APU-19 las carpetas de marcadores se normalizan: ., ./src, src//main, src/./main' = {
    $esc = Nuevo-Escenario
    $n = 0
    foreach ($carpeta in @('.', './', './src', 'src//main', 'src/./main', 'src\main', 'src/main/')) {
      $n++
      $repo = Nuevo-RepoPush $esc ('mc' + $n) -Ajustes @{ MarcadoresCarpetas = @($carpeta) } -Cambios {
        param($repo)
        Escribe $repo 'src/main/resources/datos.sql' "-- datos`nNO-SUBIR`n"
      }
      $m = Get-Check (Corre-Push $esc $repo) 'marcadores'
      Comprueba ("MarcadoresCarpetas '$carpeta': MAL con fichero:linea") ($m.StartsWith('[MAL]') -and $m.EndsWith('src/main/resources/datos.sql:2')) $m
    }
    $fuera = Nuevo-RepoPush $esc 'mc-fuera' -Ajustes @{ MarcadoresCarpetas = @('..', 'src/../..') }
    $f = Get-Check (Corre-Push $esc $fuera) 'marcadores'
    Comprueba 'una carpeta que sale del repo no se lee: SIN MEDIR' ($f.StartsWith('[SIN MEDIR]')) $f
    $otra = Nuevo-RepoPush $esc 'mc-otra' -Ajustes @{ MarcadoresCarpetas = @('src/test') } -Cambios {
      param($repo)
      Escribe $repo 'src/main/resources/datos.sql' "-- datos`nNO-SUBIR`n"
    }
    $o = Get-Check (Corre-Push $esc $otra) 'marcadores'
    Comprueba 'una carpeta que no contiene el marcador: BIEN' ($o.StartsWith('[BIEN]')) $o
    if (Test-EsWindows) {
      $mayus = Nuevo-RepoPush $esc 'mc-mayus' -Ajustes @{ MarcadoresCarpetas = @('SRC') } -Cambios {
        param($repo)
        Escribe $repo 'src/main/resources/datos.sql' "-- datos`nNO-SUBIR`n"
      }
      $w = Get-Check (Corre-Push $esc $mayus) 'marcadores'
      Comprueba 'en Windows SRC es src: MAL' ($w.StartsWith('[MAL]')) $w
    }
  }

  'APU-20 marcadores en un fichero grande: se lee sin tope; los binarios se saltan y se cuentan en el detalle' = {
    $esc = Nuevo-Escenario
    $grande = Nuevo-RepoPush $esc 'grande' -Cambios {
      param($repo)
      Escribe $repo 'src/grande.sql' ((('x' * 99) + "`n") * 22000 + "NO-SUBIR al final`n")
    }
    $g = Get-Check (Corre-Push $esc $grande) 'marcadores'
    Comprueba 'un fichero de 2,2 MB con el marcador en la ultima linea: MAL' ($g.StartsWith('[MAL]') -and $g.EndsWith('src/grande.sql:22001')) $g
    $bin = Nuevo-RepoPush $esc 'binarios' -Cambios {
      param($repo)
      [void][System.IO.Directory]::CreateDirectory((Join-Ruta $repo 'src/main/resources'))
      [System.IO.File]::WriteAllBytes((Join-Ruta $repo 'src/main/resources/logo.bin'), [byte[]](0, 1, 2, 0, 78, 79, 45, 83, 85, 66, 73, 82, 0))
      [System.IO.File]::WriteAllBytes((Join-Ruta $repo 'src/main/resources/otro.bin'), [byte[]](0, 78, 79, 45, 83, 85, 66, 73, 82))
    }
    $b = Get-Check (Corre-Push $esc $bin) 'marcadores'
    Comprueba 'los binarios no cuentan como coincidencia y se dicen en el detalle' ($b.StartsWith('[BIEN]') -and $b -match '2 binario\(s\) saltado\(s\)') $b
    $latin = [System.Text.Encoding]::GetEncoding(28591)
    $mixto = Nuevo-RepoPush $esc 'latin' -Cambios {
      param($repo)
      [void][System.IO.Directory]::CreateDirectory((Join-Ruta $repo 'src/main/resources'))
      $texto = "NO-SUBIR primero`n" + (('y' * 80 + "`n") * 200) + 'canci' + [char]0xF3 + "n`n"
      [System.IO.File]::WriteAllBytes((Join-Ruta $repo 'src/main/resources/viejo.txt'), $latin.GetBytes($texto))
    }
    $l = Get-Check (Corre-Push $esc $mixto) 'marcadores'
    Comprueba 'un fichero en Latin-1 con el marcador: una sola coincidencia en la linea 1' ($l.StartsWith('[MAL]') -and $l -match '1 coincidencia\(s\)' -and $l.EndsWith('viejo.txt:1')) $l
  }

  'APU-21 el titulo se lee en UTF-8 aunque el repo pida otra codificacion de salida' = {
    $esc = Nuevo-Escenario
    $o = [string][char]0xF3
    $repo = Nuevo-RepoPush $esc 'tilde' -Asunto ('TK-7 canci' + $o + 'n') -Ajustes @{ TituloPatron = ('^TK-\d+ canci' + $o + 'n$') }
    $asunto = (Invoke-Git -Repo $repo -Argumentos @('log', '-1', '--format=%s', '--encoding=UTF-8')).Salida.Trim()
    Igual 'el asunto se guardo con su tilde' ('TK-7 canci' + $o + 'n') $asunto
    Escribe $repo '.git/config' ((Lee $repo '.git/config') + "[i18n]`n`tlogOutputEncoding = ISO-8859-1`n")
    $t = Get-Check (Corre-Push $esc $repo) 'titulo'
    Comprueba 'con i18n.logOutputEncoding=ISO-8859-1, el titulo con tilde cumple el patron' ($t.StartsWith('[BIEN]') -and $t.Contains('canci' + $o + 'n')) $t
  }

  'APU-22 un PomParentMinimo que no es una version numerica da salida 2 sin gastar nada' = {
    $esc = Nuevo-Escenario
    $n = 0
    foreach ($malo in @('latest', 'v3.0', '2.x', '${revision}')) {
      $n++
      $repo = Nuevo-RepoPush $esc ('pm' + $n) -Ajustes @{ PomParentMinimo = $malo }
      $r = Corre-Push $esc $repo @('-Construir')
      Igual ("minimo '$malo': salida 2") 2 $r.Codigo
      Comprueba ("minimo '$malo': el mensaje nombra la clave") ($r.Texto -match 'PomParentMinimo') $r.Texto
      Igual ("minimo '$malo': no se llamo a mvn") 0 (Cuenta-Llamadas $esc 'mvn')
    }
    $bueno = Nuevo-RepoPush $esc 'pm-bueno' -Ajustes @{ PomParentMinimo = '2.7.0-SNAPSHOT' }
    $p = Get-Check (Corre-Push $esc $bueno) 'parent'
    Comprueba 'un minimo con sufijo SNAPSHOT vale' ($p.StartsWith('[BIEN]')) $p
  }

  'APU-23 una cobertura minima fuera de 0..100 da salida 2; un CSV sin lineas medidas da SIN MEDIR' = {
    $esc = Nuevo-Escenario
    $n = 0
    foreach ($par in @(@('CoberturaMinimaLineas', 150), @('CoberturaMinimaLineas', -5), @('CoberturaMinimaRamas', 101), @('CoberturaMinimaRamas', -1))) {
      $n++
      $repo = Nuevo-RepoPush $esc ('cm' + $n) -Ajustes @{ $par[0] = $par[1] }
      $r = Corre-Push $esc $repo @('-Construir')
      Igual ($par[0] + ' = ' + $par[1] + ': salida 2') 2 $r.Codigo
      Comprueba ($par[0] + ' = ' + $par[1] + ': el mensaje nombra la clave') ($r.Texto -match $par[0]) $r.Texto
      Igual ($par[0] + ' = ' + $par[1] + ': no se llamo a mvn') 0 (Cuenta-Llamadas $esc 'mvn')
    }
    foreach ($limite in @(0, 100)) {
      $repo = Nuevo-RepoPush $esc ('cm-lim' + $limite) -Ajustes @{ CoberturaMinimaLineas = $limite }
      $r = Corre-Push $esc $repo
      Comprueba ("un minimo de $limite vale (sale 0 o 1)") ($r.Codigo -eq 0 -or $r.Codigo -eq 1) "salida $($r.Codigo): $($r.Texto)"
    }
    $cabecera = "GROUP,PACKAGE,CLASS,INSTRUCTION_MISSED,INSTRUCTION_COVERED,BRANCH_MISSED,BRANCH_COVERED,LINE_MISSED,LINE_COVERED`n"
    $vacios = [ordered]@{ cabecera = $cabecera; sinnumeros = ($cabecera + "j,p,C,x,y,z,w,?,?`n"); ceroLineas = ($cabecera + "j,p,C,0,4,3,2,0,0`n") }
    foreach ($k in $vacios.Keys) {
      Escribe $esc.Raiz ('jacoco-' + $k + '.csv') $vacios[$k]
      $repo = Nuevo-RepoPush $esc ('cv-' + $k)
      $env:FALSO_MVN = 'verify'
      $env:FALSO_JACOCO = Join-Ruta $esc.Raiz ('jacoco-' + $k + '.csv')
      $r = Corre-Push $esc $repo @('-Construir')
      $c = Get-Check $r 'cobertura'
      Comprueba ("CSV ${k} : SIN MEDIR y lo dice") ($c.StartsWith('[SIN MEDIR]') -and $c -match 'sin lineas medidas') $c
      Igual ("CSV ${k} : sale 0") 0 $r.Codigo
    }
  }

  'APU-24 un parametro que no existe da salida 2 y no hace nada' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-RepoPush $esc -SinAjustes
    $r = Corre-Push $esc $repo @('-Estrito')
    Igual 'salida 2' 2 $r.Codigo
    Comprueba 'el mensaje nombra el parametro' ($r.Texto -match 'Estrito') $r.Texto
    Igual 'no escribio ninguna comprobacion' 0 @(Get-LineasCheck $r).Count
    $r2 = Corre-Push $esc $repo @('-Construir', '-Verbose-no-existe', 'otro')
    Igual 'varios sobrantes: salida 2' 2 $r2.Codigo
    Igual 'y no se llamo a mvn' 0 (Cuenta-Llamadas $esc 'mvn')
    $texto = [System.IO.File]::ReadAllText((Join-Path $esc.Kit 'antes-del-push.ps1'))
    Comprueba 'el script lleva [CmdletBinding()]' ($texto -match '(?m)^\[CmdletBinding\(\)\]\s*$')
  }

  'APU-25 saltos: .mvn/maven.config ignorado por git, maven.test.failure.ignore, excludedGroups y MAVEN_OPTS' = {
    $esc = Nuevo-Escenario
    $ignorado = Nuevo-RepoPush $esc 'ignorado'
    Escribe $ignorado '.git/info/exclude' "target/`n.mvn/`n"
    Escribe $ignorado '.mvn/maven.config' "-B`n-DskipTests`n"
    $r = Corre-Push $esc $ignorado
    $s = Get-Check $r 'saltos'
    Comprueba 'un maven.config ignorado por git se lee del disco: MAL con fichero:linea' ($s.StartsWith('[MAL]') -and $s.EndsWith('.mvn/maven.config:2')) $s
    Igual 'salida 1' 1 $r.Codigo
    $jvm = Nuevo-RepoPush $esc 'jvm'
    Escribe $jvm '.git/info/exclude' "target/`n.mvn/`n"
    Escribe $jvm '.mvn/jvm.config' "-Xmx1g`n-Dmaven.test.failure.ignore=true`n"
    $sj = Get-Check (Corre-Push $esc $jvm) 'saltos'
    Comprueba 'un jvm.config ignorado con maven.test.failure.ignore: MAL' ($sj.StartsWith('[MAL]') -and $sj.EndsWith('.mvn/jvm.config:2')) $sj
    $yaEstaba = Nuevo-RepoBase $esc 'ya-estaba' -EnMain {
      param($repo)
      Escribe $repo '.mvn/maven.config' "-B`n-DskipTests`n"
    } -EnRama {
      param($repo)
      Escribe $repo '.mvn/maven.config' "-B`n-DskipTests`n"
    }
    [void](Git-J $esc $yaEstaba @('add', '--', '.mvn/maven.config'))
    $sy = Get-Check (Corre-Push $esc $yaEstaba) 'saltos'
    Comprueba 'un salto que ya estaba en la base y sigue igual: BIEN' ($sy.StartsWith('[BIEN]')) $sy
    $enRama = Nuevo-RepoBase $esc 'en-rama' -EnMain {
      param($repo)
      Escribe $repo 'src/main/resources/.keep' "x`n"
    } -EnRama {
      param($repo)
      Escribe $repo 'src/main/resources/.keep' "y`n"
    }
    Escribe $enRama '.git/info/exclude' "target/`n"
    $pomConProp = (Lee $enRama 'pom.xml').Replace('<project.build.sourceEncoding>UTF-8</project.build.sourceEncoding>', "<project.build.sourceEncoding>UTF-8</project.build.sourceEncoding>`n    <maven.test.failure.ignore>true</maven.test.failure.ignore>")
    Escribe $enRama 'pom.xml' $pomConProp
    [void](Git-J $esc $enRama @('add', '--', 'pom.xml'))
    [void](Git-J $esc $enRama @('commit', '-q', '-m', 'TK-2 pom'))
    $sp = Get-Check (Corre-Push $esc $enRama) 'saltos'
    $lineaProp = Linea-De (Lee $enRama 'pom.xml') '<maven.test.failure.ignore>'
    Comprueba 'la propiedad maven.test.failure.ignore en el pom: MAL con pom.xml:linea' ($sp.StartsWith('[MAL]') -and $sp.EndsWith('pom.xml:' + $lineaProp)) $sp
    $grupos = Nuevo-RepoPush $esc 'grupos' -Cambios {
      param($repo)
      $pom = Lee $repo 'pom.xml'
      Escribe $repo 'pom.xml' $pom.Replace('<project.build.sourceEncoding>UTF-8</project.build.sourceEncoding>', "<project.build.sourceEncoding>UTF-8</project.build.sourceEncoding>`n    <excludedGroups>lentos</excludedGroups>")
    }
    $sg = Get-Check (Corre-Push $esc $grupos) 'saltos'
    Comprueba 'un excludedGroups nuevo: BIEN con aviso' ($sg.StartsWith('[BIEN]') -and $sg -match 'aviso' -and $sg -match 'excludedGroups') $sg
    $limpio = Nuevo-RepoPush $esc 'maven-opts'
    $env:MAVEN_OPTS = '-Dmaven.test.failure.ignore=true -DskipITs=false -DtestFailureIgnore -Xmx512m'
    try { $so = Get-Check (Corre-Push $esc $limpio) 'saltos' }
    finally { $env:MAVEN_OPTS = $null }
    Comprueba 'MAVEN_OPTS con maven.test.failure.ignore y testFailureIgnore se dice en el detalle' ($so -match 'MAVEN_OPTS' -and $so -match 'maven\.test\.failure\.ignore' -and $so -match 'testFailureIgnore') $so
    Comprueba 'y lo que vale false no se dice' (-not ($so -match 'skipITs')) $so
  }

  'APU-26 puertas: los tests de src/it y los .kt cuentan; los condicionales y assertTrue(true) dan aviso' = {
    $esc = Nuevo-Escenario
    $it = 'src/it/java/com/ejemplo/CalculadoraIT.java'
    $kt = 'src/test/kotlin/com/ejemplo/CalcKtTest.kt'
    $textoIt = "class CalculadoraIT {`n    @Test`n    void a() { assertEquals(1, 1); }`n    @Test`n    void b() { assertEquals(2, 2); }`n}`n"
    $textoKt = "class CalcKtTest {`n    @Test`n    fun a() { assertEquals(1, 1) }`n}`n"
    $enMain = {
      param($repo)
      Escribe $repo $it $textoIt
      Escribe $repo $kt $textoKt
    }
    $conDisabled = Nuevo-RepoBase $esc 'it-disabled' -EnMain $enMain -EnRama {
      param($repo)
      Escribe $repo $it $textoIt.Replace("    @Test`n    void b()", "    @Test`n    @Disabled`n    void b()")
    }
    $p1 = Get-Check (Corre-Push $esc $conDisabled) 'puertas'
    Comprueba 'un @Disabled en src/it/java: MAL con la ubicacion' ($p1.StartsWith('[MAL]') -and $p1.EndsWith($it + ':5')) $p1
    $sinIt = Nuevo-RepoBase $esc 'it-borrado' -EnMain $enMain -EnRama {
      param($repo)
      Move-Item -LiteralPath (Join-Ruta $repo $it) -Destination (Join-Ruta $repo ($it + '.bak'))
    }
    $p2 = Get-Check (Corre-Push $esc $sinIt) 'puertas'
    Comprueba 'un IT renombrado a .bak: MAL' ($p2.StartsWith('[MAL]') -and $p2 -match 'quitados 2 test\(s\)') $p2
    $kotlin = Nuevo-RepoBase $esc 'kt-sin-assert' -EnMain $enMain -EnRama {
      param($repo)
      Escribe $repo $kt "class CalcKtTest {`n    @Test`n    fun a() { }`n}`n"
    }
    $p3 = Get-Check (Corre-Push $esc $kotlin) 'puertas'
    Comprueba 'un .kt al que se le quita el assert: MAL' ($p3.StartsWith('[MAL]') -and $p3 -match 'quitados 1 assert' -and $p3.EndsWith($kt + ':3')) $p3
    $kotlinIgnore = Nuevo-RepoBase $esc 'kt-ignore' -EnMain $enMain -EnRama {
      param($repo)
      Escribe $repo $kt "class CalcKtTest {`n    @Ignore`n    @Test`n    fun a() { assertEquals(1, 1) }`n}`n"
    }
    $p4 = Get-Check (Corre-Push $esc $kotlinIgnore) 'puertas'
    Comprueba 'un @Ignore en un .kt: MAL' ($p4.StartsWith('[MAL]') -and $p4 -match '@Disabled/@Ignore') $p4
    $condicional = Nuevo-RepoBase $esc 'condicional' -EnMain $enMain -EnRama {
      param($repo)
      Escribe $repo $it $textoIt.Replace("    @Test`n    void b()", "    @Test`n    @DisabledOnOs(OS.WINDOWS)`n    void b()")
      Escribe $repo $kt "class CalcKtTest {`n    @Test`n    fun a() { assertTrue(true) }`n}`n"
    }
    $p5 = Get-Check (Corre-Push $esc $condicional) 'puertas'
    Comprueba 'un @DisabledOnOs y un assertTrue(true): BIEN con avisos de las dos cosas' ($p5.StartsWith('[BIEN]') -and $p5 -match 'condicionales' -and $p5 -match 'assertTrue\(true\)') $p5
  }
  'APU-27 tests: todo saltado es SIN MEDIR; una suite con errors o failures es MAL aunque sus casos parezcan verdes' = {
    $esc = Nuevo-Escenario
    $clase = 'com.ejemplo.CalculadoraTest'
    $informe = 'target/surefire-reports/TEST-com.ejemplo.CalculadoraTest.xml'
    $saltados = Nuevo-RepoPush $esc 'saltados'
    Escribe $saltados $informe (Get-XmlSuite $clase 'saltado')
    $t = Get-Check (Corre-Push $esc $saltados) 'tests'
    Comprueba 'todos los tests saltados: SIN MEDIR y lo dice' ($t.StartsWith('[SIN MEDIR]') -and $t -match '0 ejecutados' -and $t -match '1 saltados') $t
    $conErrores = Nuevo-RepoPush $esc 'con-errores'
    Escribe $conErrores $informe (Get-XmlSuite $clase 'pasa' -Errores 1)
    $e = Get-Check (Corre-Push $esc $conErrores) 'tests'
    Comprueba 'errors=1 en la suite con el caso verde: MAL con el nombre y la clase' ($e.StartsWith('[MAL]') -and $e -match 'errors=1' -and $e -match 'CalculadoraTest' -and $e.EndsWith($testFuente)) $e
    $conFallos = Nuevo-RepoPush $esc 'con-fallos'
    Escribe $conFallos $informe (Get-XmlSuite $clase 'pasa' -Fallos 2)
    $f = Get-Check (Corre-Push $esc $conFallos) 'tests'
    Comprueba 'failures=2 en la suite con el caso verde: MAL' ($f.StartsWith('[MAL]') -and $f -match 'failures=2') $f
    $limpio = Nuevo-RepoPush $esc 'limpio'
    Escribe $limpio $informe (Get-XmlSuite $clase 'pasa')
    $l = Get-Check (Corre-Push $esc $limpio) 'tests'
    Comprueba 'errors=0 failures=0 y un caso que corre: BIEN' ($l.StartsWith('[BIEN]') -and $l -match '1 ejecutados') $l
    $viejo = Nuevo-RepoPush $esc 'informe-viejo'
    Escribe $viejo $informe (Get-XmlSuite $clase 'pasa' -Errores 3)
    [System.IO.File]::SetLastWriteTimeUtc((Join-Ruta $viejo $informe), [DateTime]::UtcNow.AddHours(-2))
    $v = Get-Check (Corre-Push $esc $viejo) 'tests'
    Comprueba 'una suite con errors pero de un informe viejo no da MAL: SIN MEDIR' ($v.StartsWith('[SIN MEDIR]') -and $v -match 'viejos') $v
  }

  'APU-28 el veredicto no cuenta lo de target/ ni se queda vigente con otros argumentos o MAVEN_OPTS' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-RepoPush $esc 'sin-ignorar' -Ajustes @{ ArgsConstruir = @('-B', 'verify') }
    Escribe $repo '.git/info/exclude' ''
    $env:FALSO_MVN = 'verify'
    $v1 = Get-Check (Corre-Push $esc $repo @('-Construir')) 'veredicto'
    Comprueba 'con target/ sin ignorar, el build verde no cuenta como cambio del arbol' ($v1.StartsWith('[BIEN]') -and $v1 -notmatch 'cambio ficheros') $v1
    $v2 = Get-Check (Corre-Push $esc $repo) 'veredicto'
    Comprueba 'sin -Construir sigue vigente' ($v2.StartsWith('[BIEN]') -and $v2 -match 'vigente') $v2
    Escribe $repo 'target/otro.txt' 'algo mas'
    Escribe $repo 'mod/target/classes/X.class' 'y'
    $v3 = Get-Check (Corre-Push $esc $repo) 'veredicto'
    Comprueba 'un fichero mas en target/ no la invalida' ($v3.StartsWith('[BIEN]') -and $v3 -match 'vigente') $v3
    Cambia-Ajustes $repo @{ ArgsConstruir = @('-B', 'verify', '-Dalgo=1') }
    $v4 = Get-Check (Corre-Push $esc $repo) 'veredicto'
    Comprueba 'otros argumentos de Maven: SIN MEDIR y lo dice' ($v4.StartsWith('[SIN MEDIR]') -and $v4 -match 'argumentos de Maven' -and $v4 -match 'usa -Construir') $v4
    Cambia-Ajustes $repo @{ ArgsConstruir = @('-B', 'verify') }
    $v5 = Get-Check (Corre-Push $esc $repo) 'veredicto'
    Comprueba 'con los argumentos de antes vuelve a ser vigente' ($v5.StartsWith('[BIEN]') -and $v5 -match 'vigente') $v5
    $env:MAVEN_OPTS = '-Dalgo=distinto'
    try { $v6 = Get-Check (Corre-Push $esc $repo) 'veredicto' }
    finally { $env:MAVEN_OPTS = $null }
    Comprueba 'otro MAVEN_OPTS: SIN MEDIR y lo dice' ($v6.StartsWith('[SIN MEDIR]') -and $v6 -match 'MAVEN_OPTS' -and $v6 -match 'usa -Construir') $v6
    Escribe $repo 'src/main/java/com/ejemplo/Otra.java' "class Otra { }`n"
    $v7 = Get-Check (Corre-Push $esc $repo) 'veredicto'
    Comprueba 'un cambio en src sigue diciendo que el arbol cambio' ($v7.StartsWith('[SIN MEDIR]') -and $v7 -match 'el arbol cambio: usa -Construir') $v7
  }

  'APU-29 un build que mueve refs deja el veredicto en MAL y lo dice' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-RepoPush $esc 'refs'
    $sha = (Get-EstadoRefs -Repo $repo).Head
    $tag = (Join-Ruta $repo '.git/refs/tags/x').Replace('\', '/')
    $falso = Join-Ruta $esc.Raiz 'mvn-tag.ps1'
    Escribe $esc.Raiz 'mvn-tag.ps1' ("if (`$args -contains '--version') { 'Apache Maven 3.9.9 (de mentira)'; exit 0 }`n[void][System.IO.Directory]::CreateDirectory('" + (Split-Path -Parent $tag) + "')`n[System.IO.File]::WriteAllText('" + $tag + "', '" + $sha + "' + [char]10)`nexit 0`n")
    Actualiza-Config $esc @{ MvnExe = $falso }
    $r = Corre-Push $esc $repo @('-Construir')
    $v = Get-Check $r 'veredicto'
    Comprueba 'el build crea un tag: MAL con los refs movidos' ($v.StartsWith('[MAL]') -and $v -match 'el build movio refs' -and $v -match 'refs/tags/x') $v
    Igual 'salida 1' 1 $r.Codigo
    $g = Get-Veredicto -Repo $repo
    Comprueba 'el veredicto guardado es MAL' ($null -ne $g -and $g.Estado -eq 'MAL') ''
  }

  'APU-30 un test movido a una carpeta test/ o tests/ que Maven no compila cuenta como borrado: MAL' = {
    $esc = Nuevo-Escenario
    $destinos = [ordered]@{
      maintest = 'src/main/java/com/ejemplo/test/CalculadoraTest.java'
      aparcado = 'aparcado/tests/CalculadoraTest.java'
      docs = 'docs/test/CalculadoraTest.java'
      recursos = 'src/test/resources/CalculadoraTest.java'
    }
    foreach ($k in $destinos.Keys) {
      $destino = $destinos[$k]
      $repo = Nuevo-RepoPush $esc ('rt-' + $k) -Cambios {
        param($repo)
        $nuevo = Join-Ruta $repo $destino
        [void][System.IO.Directory]::CreateDirectory([System.IO.Path]::GetDirectoryName($nuevo))
        Move-Item -LiteralPath (Join-Ruta $repo $testFuente) -Destination $nuevo
      }
      $p = Get-Check (Corre-Push $esc $repo) 'puertas'
      Comprueba ("mover el test a ${destino}: MAL con los tests quitados") ($p.StartsWith('[MAL]') -and $p -match 'quitados 1 test\(s\)') $p
    }
  }

  'APU-32 un PomParentMinimo con solo espacios da salida 2 sin gastar nada' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-RepoPush $esc 'pm-espacios' -Ajustes @{ PomParentMinimo = '   ' }
    $r = Corre-Push $esc $repo @('-Construir')
    Igual 'salida 2' 2 $r.Codigo
    Comprueba 'el mensaje nombra la clave' ($r.Texto -match 'PomParentMinimo') $r.Texto
    Igual 'no se llamo a mvn' 0 (Cuenta-Llamadas $esc 'mvn')
  }

  'APU-31 veredicto: SIN_TESTS por informes ilegibles es MAL y los nombra; sin casos ejecutados es SIN MEDIR, tambien vigente' = {
    $esc = Nuevo-Escenario
    $roto = Nuevo-RepoPush $esc 'informe-roto'
    $env:FALSO_MVN = 'informe-roto'
    $v = Get-Check (Corre-Push $esc $roto @('-Construir')) 'veredicto'
    Comprueba 'un informe ilegible: MAL y lo nombra' ($v.StartsWith('[MAL]') -and $v -match 'TEST-com\.ejemplo\.Roto\.xml') $v
    $vacio = Nuevo-RepoPush $esc 'sin-tests'
    $env:FALSO_MVN = 'sin-tests'
    $s = Get-Check (Corre-Push $esc $vacio @('-Construir')) 'veredicto'
    Comprueba 'sin casos ejecutados: SIN MEDIR' ($s.StartsWith('[SIN MEDIR]') -and $s -match 'sin tests') $s
    $g = Get-Veredicto -Repo $vacio
    Comprueba 'se guarda SIN MEDIR' ($null -ne $g -and $g.Estado -eq 'SIN MEDIR') "$($g.Estado)"
    $s2 = Get-Check (Corre-Push $esc $vacio) 'veredicto'
    Comprueba 'el guardado sigue siendo SIN MEDIR, no MAL' ($s2.StartsWith('[SIN MEDIR]') -and $s2 -match 'vigente') $s2
  }
}

Invoke-Banco $casos
