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
    $env:GIT_CEILING_DIRECTORIES = [System.IO.Path]::GetDirectoryName($esc.Raiz)
    try {
      $r = Corre-Push $esc $esc.Raiz
      Igual 'una carpeta sin git' 3 $r.Codigo
      Comprueba 'el mensaje dice que no es un repo' ($r.Texto -match 'repo de git') $r.Texto
      $r2 = Corre-Push $esc (Join-Path $esc.Raiz 'no-existe')
      Igual 'una carpeta que no existe' 3 $r2.Codigo
    }
    finally { $env:GIT_CEILING_DIRECTORIES = $null }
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
}

Invoke-Banco $casos
