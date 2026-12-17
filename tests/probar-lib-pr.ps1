# probar-lib-pr.ps1 - Pruebas de lib/jacoco.ps1, lib/pom.ps1 y lib/veredicto.ps1 (contrato 5.8). Solo ASCII.
param([string]$Dir = '', [string]$Solo = '', [switch]$Conservar)
. (Join-Path $PSScriptRoot 'comun-pruebas.ps1')

# ============================== AYUDAS DE ESTE BANCO ==============================
# Un jacoco.csv de un modulo, con las columnas de JaCoCo y una sola fila.
function Escribe-Csv([string]$Repo, [string]$Modulo, [int]$LineaPerdida, [int]$LineaCubierta, [int]$RamaPerdida, [int]$RamaCubierta) {
  $rel = 'target/site/jacoco/jacoco.csv'
  if ($Modulo -ne '') { $rel = $Modulo + '/' + $rel }
  Escribe $Repo $rel ("GROUP,PACKAGE,CLASS,INSTRUCTION_MISSED,INSTRUCTION_COVERED,BRANCH_MISSED,BRANCH_COVERED,LINE_MISSED,LINE_COVERED`nprueba,com.ejemplo,Clase,0,9,$RamaPerdida,$RamaCubierta,$LineaPerdida,$LineaCubierta`n")
  return (Join-Ruta $Repo $rel)
}

function Pon-Hora([string]$Ruta, [DateTime]$Hora) { [System.IO.File]::SetLastWriteTimeUtc($Ruta, $Hora.ToUniversalTime()) }

$casos = [ordered]@{
  'JAC-01 suma de dos modulos: porcentajes exactos con 1 decimal' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-Juguete $esc
    $fuente = Join-Ruta $repo 'src/main/java/com/ejemplo/Calculadora.java'
    Pon-Hora $fuente ([DateTime]::UtcNow.AddHours(-2))
    [void](Escribe-Csv $repo 'mod-a' 1 9 2 2)
    [void](Escribe-Csv $repo 'mod-b' 4 6 3 3)
    $j = Read-Jacoco -Repo $repo
    Comprueba 'presente' $j.Presente
    Comprueba 'no es viejo' (-not $j.Viejo)
    Igual 'lineas cubiertas' 15 $j.LineasCubiertas
    Igual 'lineas perdidas' 5 $j.LineasPerdidas
    Igual 'ramas cubiertas' 5 $j.RamasCubiertas
    Igual 'ramas perdidas' 5 $j.RamasPerdidas
    Igual 'porcentaje de lineas' '75.0' ([Math]::Round($j.PorcLineas, 1).ToString('0.0', [System.Globalization.CultureInfo]::InvariantCulture))
    Igual 'porcentaje de ramas' '50.0' ([Math]::Round($j.PorcRamas, 1).ToString('0.0', [System.Globalization.CultureInfo]::InvariantCulture))
    $sin = Nuevo-Juguete $esc 'repo2'
    $v = Read-Jacoco -Repo $sin
    Comprueba 'sin informe no esta presente' (-not $v.Presente)
    Comprueba 'sin informe tampoco es viejo' (-not $v.Viejo)
  }

  'JAC-02 un CSV mas viejo que src/main: Viejo; sin columnas: se salta' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-Juguete $esc
    $fuente = Join-Ruta $repo 'src/main/java/com/ejemplo/Calculadora.java'
    $csv = Escribe-Csv $repo '' 1 9 0 0
    Pon-Hora $csv ([DateTime]::UtcNow.AddHours(-3))
    Pon-Hora $fuente ([DateTime]::UtcNow.AddHours(-1))
    $j = Read-Jacoco -Repo $repo
    Comprueba 'presente' $j.Presente
    Comprueba 'viejo' $j.Viejo
    # Un modulo nuevo con un CSV al dia no tapa al viejo: manda el mas antiguo.
    $nuevo = Escribe-Csv $repo 'mod-b' 0 5 0 0
    Pon-Hora $nuevo ([DateTime]::UtcNow)
    Comprueba 'el mas antiguo manda' (Read-Jacoco -Repo $repo).Viejo
    # Un CSV sin las columnas de lineas y ramas se salta: si es el unico, no hay informe.
    $otro = Nuevo-Juguete $esc 'repo3'
    Escribe $otro 'target/site/jacoco/jacoco.csv' "GROUP,PACKAGE,CLASS,INSTRUCTION_MISSED,INSTRUCTION_COVERED`nprueba,com.ejemplo,Clase,0,9`n"
    Comprueba 'un CSV sin columnas se salta' (-not (Read-Jacoco -Repo $otro).Presente)
    $mezcla = Nuevo-Juguete $esc 'repo4'
    Pon-Hora (Join-Ruta $mezcla 'src/main/java/com/ejemplo/Calculadora.java') ([DateTime]::UtcNow.AddHours(-2))
    Escribe $mezcla 'a/target/site/jacoco/jacoco.csv' "GROUP,PACKAGE,CLASS,INSTRUCTION_MISSED`nprueba,com.ejemplo,Clase,0`n"
    [void](Escribe-Csv $mezcla 'b' 2 8 1 3)
    $m = Read-Jacoco -Repo $mezcla
    Comprueba 'con uno bueno y uno sin columnas, cuenta el bueno' ($m.Presente -and $m.LineasCubiertas -eq 8 -and $m.LineasPerdidas -eq 2) "$($m.LineasCubiertas)/$($m.LineasPerdidas)"
  }

  'POM-01 comparar versiones: 2.7.18 >= 2.7.0, 10.0 > 9.9, 3.1.0-SNAPSHOT = 3.1.0' = {
    Igual '2.7.18 contra 2.7.0' 1 (Compare-Version '2.7.18' '2.7.0')
    Igual '2.7.0 contra 2.7.18' -1 (Compare-Version '2.7.0' '2.7.18')
    Igual '10.0 contra 9.9' 1 (Compare-Version '10.0' '9.9')
    Igual '3.1.0-SNAPSHOT contra 3.1.0' 0 (Compare-Version '3.1.0-SNAPSHOT' '3.1.0')
    Igual '2.7.18.RELEASE contra 2.7.18' 0 (Compare-Version '2.7.18.RELEASE' '2.7.18')
    Igual '3.1 contra 3.1.0' 0 (Compare-Version '3.1' '3.1.0')
    Igual '3.1.1 contra 3.1' 1 (Compare-Version '3.1.1' '3.1')
    Igual '2.9.9 contra 3.0.0' -1 (Compare-Version '2.9.9' '3.0.0')
    Igual '1.0.0-RC1 contra 1.0.1' -1 (Compare-Version '1.0.0-RC1' '1.0.1')
  }

  'POM-02 sin parent o sin version: $null; con parent saca artifactId, version y linea' = {
    $pom = "<project>`n  <modelVersion>4.0.0</modelVersion>`n  <!-- <parent><artifactId>comentado</artifactId><version>1.0</version></parent> -->`n  <parent>`n    <groupId>org.ejemplo</groupId>`n    <artifactId>padre-prueba</artifactId>`n    <version>2.7.18</version>`n    <relativePath/>`n  </parent>`n  <artifactId>hijo</artifactId>`n  <version>9.9.9</version>`n</project>`n"
    $p = Get-ParentPom -Texto $pom
    Igual 'artifactId del parent' 'padre-prueba' $p.ArtifactId
    Igual 'version del parent' '2.7.18' $p.Version
    Igual 'linea de la version' 7 $p.LineaVersion
    Comprueba 'sin <parent>: $null' ($null -eq (Get-ParentPom -Texto "<project>`n  <artifactId>x</artifactId>`n  <version>1</version>`n</project>`n"))
    Comprueba 'un parent solo en un comentario: $null' ($null -eq (Get-ParentPom -Texto "<project>`n<!-- <parent><artifactId>a</artifactId><version>1</version></parent> -->`n</project>`n"))
    Comprueba 'un parent sin <version>: $null' ($null -eq (Get-ParentPom -Texto "<project>`n  <parent>`n    <artifactId>padre-prueba</artifactId>`n  </parent>`n  <version>3</version>`n</project>`n"))
    Comprueba 'un texto vacio: $null' ($null -eq (Get-ParentPom -Texto ''))
  }

  'VER-01 guardar y leer el veredicto; en otro repo da $null' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-Juguete $esc
    $otro = Nuevo-Juguete $esc 'repo2'
    Comprueba 'antes de guardar, $null' ($null -eq (Get-Veredicto -Repo $repo))
    $huella = ('ab' * 32)
    Save-Veredicto -Repo $repo -Huella $huella -Estado 'BIEN' -Resumen "build verde`nsobre este arbol"
    $v = Get-Veredicto -Repo $repo
    Comprueba 'se lee' ($null -ne $v)
    Igual 'huella' $huella $v.Huella
    Igual 'estado' 'BIEN' $v.Estado
    Igual 'el resumen se queda en una linea' 'build verde sobre este arbol' $v.Resumen
    Comprueba 'la fecha es ISO en UTC' ($v.Fecha -match '^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(\.\d+)?Z$') $v.Fecha
    $fichero = Join-Path (Get-DirRepoTrabajo -Repo $repo) 'veredicto.txt'
    Comprueba 'el fichero es veredicto.txt en la carpeta del repo' (Test-Path -LiteralPath $fichero)
    $lineas = @([System.IO.File]::ReadAllLines($fichero) | Where-Object { $_ })
    Igual 'cuatro lineas clave=valor' 4 $lineas.Count
    $claves = (@($lineas | ForEach-Object { ($_ -split '=')[0] }) -join ',')
    Igual 'con las claves del contrato' 'huella,estado,fecha,resumen' $claves
    Comprueba 'en otro repo da $null' ($null -eq (Get-Veredicto -Repo $otro))
    Save-Veredicto -Repo $repo -Huella ('cd' * 32) -Estado 'MAL' -Resumen 'FALLA'
    Igual 'guardar otra vez pisa' 'MAL' (Get-Veredicto -Repo $repo).Estado
  }

  'JAC-03 un CSV sin filas con numeros, o con 0 lineas, no mide nada: SIN DATOS y nunca presente' = {
    $esc = Nuevo-Escenario
    $cabecera = "GROUP,PACKAGE,CLASS,INSTRUCTION_MISSED,INSTRUCTION_COVERED,BRANCH_MISSED,BRANCH_COVERED,LINE_MISSED,LINE_COVERED`n"
    $casosVacios = [ordered]@{
      'solo la cabecera' = $cabecera
      'filas sin numeros' = ($cabecera + "j,p,C,x,y,z,w,?,?`nj,p,D,a,b,c,d,e,f`n")
      'filas con 0 lineas' = ($cabecera + "j,p,C,0,4,3,2,0,0`n")
      'un fichero de 0 bytes' = ''
    }
    $n = 0
    foreach ($nombre in $casosVacios.Keys) {
      $n++
      $repo = Nuevo-Juguete $esc ('vacio' + $n)
      Pon-Hora (Join-Ruta $repo 'src/main/java/com/ejemplo/Calculadora.java') ([DateTime]::UtcNow.AddHours(-2))
      Escribe $repo 'target/site/jacoco/jacoco.csv' $casosVacios[$nombre]
      $j = Read-Jacoco -Repo $repo
      Comprueba ("$nombre : no esta presente") (-not $j.Presente)
      Comprueba ("$nombre : dice que no hay datos") ([bool]$j.SinDatos)
    }
    $sin = Nuevo-Juguete $esc 'sin-csv'
    Comprueba 'sin ningun CSV no hay SinDatos' (-not (Read-Jacoco -Repo $sin).SinDatos)
    $mezcla = Nuevo-Juguete $esc 'mezcla'
    Pon-Hora (Join-Ruta $mezcla 'src/main/java/com/ejemplo/Calculadora.java') ([DateTime]::UtcNow.AddHours(-2))
    Escribe $mezcla 'a/target/site/jacoco/jacoco.csv' $cabecera
    [void](Escribe-Csv $mezcla 'b' 1 9 0 0)
    $m = Read-Jacoco -Repo $mezcla
    Comprueba 'con un modulo vacio y otro bueno, cuenta el bueno' ($m.Presente -and -not $m.SinDatos -and $m.LineasCubiertas -eq 9 -and $m.LineasPerdidas -eq 1) "$($m.LineasCubiertas)/$($m.LineasPerdidas)"
    $basura = Nuevo-Juguete $esc 'basura'
    Pon-Hora (Join-Ruta $basura 'src/main/java/com/ejemplo/Calculadora.java') ([DateTime]::UtcNow.AddHours(-2))
    Escribe $basura 'target/site/jacoco/jacoco.csv' ($cabecera + "j,p,C,0,9,0,0,1,9`nj,p,D,x,y,z,w,?,?`n")
    $b = Read-Jacoco -Repo $basura
    Comprueba 'una fila sin numeros se ignora y no suma ceros' ($b.Presente -and $b.LineasCubiertas -eq 9 -and $b.LineasPerdidas -eq 1) "$($b.LineasCubiertas)/$($b.LineasPerdidas)"
  }

  'POM-03 una version minima solo vale si es numerica' = {
    foreach ($si in @('2.7.0', '3', '10.0.1', '3.1.0-SNAPSHOT', '2.7.18.RELEASE', ' 2.7.0 ')) { Comprueba ("'$si' es numerica") (Test-VersionNumerica $si) }
    foreach ($no in @('latest', 'v3.0', '', '1..2', '.1', '2.x', '${revision}', 'x.y.z', '3.0 beta')) { Comprueba ("'$no' no es numerica") (-not (Test-VersionNumerica $no)) }
  }
  'VER-02 el manifiesto del build deja fuera lo de target/ en cualquier nivel' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-Juguete $esc
    Escribe $repo '.git/info/exclude' ''
    Escribe $repo 'target/classes/A.class' 'x'
    Escribe $repo 'mod/target/classes/B.class' 'y'
    Escribe $repo 'mod/targets/C.txt' 'z'
    Escribe $repo 'src/main/java/com/ejemplo/Nuevo.java' 'class Nuevo {}'
    $todo = Get-ManifiestoArbol -Repo $repo
    $m = Get-ManifiestoBuild -Repo $repo
    Comprueba 'el manifiesto normal ve target/ y mod/target/' ($todo.ContainsKey('target/classes/A.class') -and $todo.ContainsKey('mod/target/classes/B.class'))
    Comprueba 'el del build no los ve' (-not $m.ContainsKey('target/classes/A.class') -and -not $m.ContainsKey('mod/target/classes/B.class'))
    Comprueba 'pero ve lo que se parece (targets/) y el codigo' ($m.ContainsKey('mod/targets/C.txt') -and $m.ContainsKey('src/main/java/com/ejemplo/Nuevo.java'))
    $antes = Get-HuellaArbol $m
    Escribe $repo 'target/classes/A.class' 'cambiado'
    Igual 'cambiar algo en target/ no cambia la huella' $antes (Get-HuellaArbol (Get-ManifiestoBuild -Repo $repo))
    Escribe $repo 'src/main/java/com/ejemplo/Nuevo.java' 'class Nuevo { }'
    Comprueba 'cambiar el codigo si' ($antes -ne (Get-HuellaArbol (Get-ManifiestoBuild -Repo $repo)))
  }

  'VER-03 la huella del veredicto son 64 hex: el arbol y, aparte, los argumentos de Maven y MAVEN_OPTS' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-Juguete $esc
    $m = Get-ManifiestoBuild -Repo $repo
    $h = Get-HuellaVeredicto -Manifiesto $m -ArgsMaven @('-B', 'verify') -MavenOpts '-Xmx1g'
    Comprueba 'son 64 hex' ($h -match '^[0-9a-f]{64}$') $h
    Igual 'los 48 primeros son los de la huella del arbol' (Get-HuellaArbol $m).Substring(0, 48) $h.Substring(0, 48)
    Igual 'lo mismo da lo mismo' $h (Get-HuellaVeredicto -Manifiesto $m -ArgsMaven @('-B', 'verify') -MavenOpts '-Xmx1g')
    $otrosArgs = Get-HuellaVeredicto -Manifiesto $m -ArgsMaven @('-B', 'verify', '-Dx=1') -MavenOpts '-Xmx1g'
    Comprueba 'otros argumentos: cambia solo el contexto' (($otrosArgs.Substring(0, 48) -eq $h.Substring(0, 48)) -and ($otrosArgs.Substring(48) -ne $h.Substring(48)))
    $otrasOpts = Get-HuellaVeredicto -Manifiesto $m -ArgsMaven @('-B', 'verify') -MavenOpts ''
    Comprueba 'otro MAVEN_OPTS: cambia solo el contexto' (($otrasOpts.Substring(0, 48) -eq $h.Substring(0, 48)) -and ($otrasOpts.Substring(48) -ne $h.Substring(48)))
    $unido = Get-HuellaVeredicto -Manifiesto $m -ArgsMaven @('-B verify') -MavenOpts '-Xmx1g'
    Comprueba 'dos argumentos no son uno con un espacio' ($unido -ne $h)
    $sinNada = Get-HuellaVeredicto -Manifiesto $m -ArgsMaven @() -MavenOpts ''
    Comprueba 'sin argumentos ni MAVEN_OPTS tambien da 64 hex' ($sinNada -match '^[0-9a-f]{64}$') $sinNada
    Comprueba 'mismo arbol con otro contexto: Test-MismoArbolHuella cierto' (Test-MismoArbolHuella $h $otrosArgs)
    Escribe $repo 'src/main/java/com/ejemplo/Extra.java' 'class Extra {}'
    $conExtra = Get-HuellaVeredicto -Manifiesto (Get-ManifiestoBuild -Repo $repo) -ArgsMaven @('-B', 'verify') -MavenOpts '-Xmx1g'
    Comprueba 'con otro arbol: falso' (-not (Test-MismoArbolHuella $h $conExtra))
    Comprueba 'una huella corta o rota no es de ningun arbol' (-not (Test-MismoArbolHuella 'basura' $h) -and -not (Test-MismoArbolHuella $h ''))
  }
}

Invoke-Banco $casos
