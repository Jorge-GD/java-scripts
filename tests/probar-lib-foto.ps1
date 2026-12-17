# probar-lib-foto.ps1 - Pruebas de lib/foto.ps1 (contrato 5.4): la foto del arbol, su comparacion y la restauracion de los protegidos.
# Solo ASCII.
param([string]$Dir = '', [string]$Solo = '', [switch]$Conservar)
. (Join-Path $PSScriptRoot 'comun-pruebas.ps1')

$rutaMain = 'src/main/java/com/ejemplo/Calculadora.java'
$rutaTest = 'src/test/java/com/ejemplo/CalculadoraTest.java'

# Corre un bloque y devuelve el error que lanza, o $null.
function Captura([scriptblock]$Bloque) {
  try { [void](Invoke-Command -ScriptBlock $Bloque); return $null }
  catch { return $_ }
}

# Pone los permisos de un fichero o de una carpeta con chmod (solo fuera de Windows).
function Pon-Permisos([string]$Modo, [string]$Ruta) { [void](Invoke-Proceso -Exe 'chmod' -Argumentos @($Modo, $Ruta) -Dir '' -Segundos 30) }

function Git-J($Esc, [string]$Repo, [string[]]$A) { return Invoke-GitJuguete -Repo $Repo -Raiz $Esc.Raiz -Argumentos $A }

# Escribe un fichero y lo comitea en el juguete.
function Commit-J($Esc, [string]$Repo, [string]$Rel, [string]$Texto) {
  Escribe $Repo $Rel $Texto
  [void](Git-J $Esc $Repo @('add', '--', $Rel))
  [void](Git-J $Esc $Repo @('commit', '-q', '-m', 'cambio'))
}

# Un juguete con mas ficheros: un test mas, un pom de modulo, .mvn con un binario, un README y un fichero de src/main.
function Nuevo-JugueteFoto($Esc) {
  $repo = Nuevo-Juguete $Esc
  Commit-J $Esc $repo 'src/test/java/com/ejemplo/OtroTest.java' "package com.ejemplo;`nclass OtroTest { }`n"
  Commit-J $Esc $repo 'modulo/pom.xml' "<project><modelVersion>4.0.0</modelVersion></project>`n"
  Commit-J $Esc $repo '.mvn/maven.config' "-B`n"
  Commit-J $Esc $repo 'README.md' "hola`n"
  Commit-J $Esc $repo 'src/main/java/com/ejemplo/Otra.java' "package com.ejemplo;`nclass Otra { }`n"
  $binario = Join-Ruta $repo '.mvn/wrapper/maven-wrapper.jar'
  [void][System.IO.Directory]::CreateDirectory([System.IO.Path]::GetDirectoryName($binario))
  [System.IO.File]::WriteAllBytes($binario, [byte[]](0, 255, 128, 13, 10, 7, 0, 200, 99, 1))
  [void](Git-J $Esc $repo @('add', '--', '.mvn/wrapper/maven-wrapper.jar'))
  [void](Git-J $Esc $repo @('commit', '-q', '-m', 'wrapper'))
  return $repo
}

# Una lista en orden ordinal (el de los manifiestos).
function Ordena($Lista) {
  $a = [string[]]@($Lista)
  [System.Array]::Sort($a, [System.StringComparer]::Ordinal)
  return $a
}

function Get-Hash([string]$Repo, [string]$Rel) { return (Get-FileHash -LiteralPath (Join-Ruta $Repo $Rel) -Algorithm SHA256).Hash.ToLowerInvariant() }

$protegidosEsperados = @('.mvn/maven.config', '.mvn/wrapper/maven-wrapper.jar', 'modulo/pom.xml', 'pom.xml', 'src/test/java/com/ejemplo/CalculadoraTest.java', 'src/test/java/com/ejemplo/OtroTest.java')

$casos = [ordered]@{
  'FOT-01 la foto copia src/test, todo pom.xml y .mvn, y nada mas' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-JugueteFoto $esc
    $dirFoto = Join-Ruta $esc.Raiz 'foto'
    $foto = New-Foto -Repo $repo -Dir $dirFoto
    Igual 'los protegidos' ($protegidosEsperados -join '|') (@(Ordena $foto.Protegidos) -join '|')
    Comprueba 'DirCopia esta dentro de la carpeta de la foto' (Test-RutaDentro -Ruta $foto.DirCopia -Base $dirFoto) $foto.DirCopia
    $copiados = @()
    foreach ($f in @(Get-ChildItem -LiteralPath $foto.DirCopia -Recurse -File -Force)) {
      $copiados += $f.FullName.Substring($foto.DirCopia.Length).TrimStart('/', '\').Replace('\', '/')
    }
    Igual 'la copia lleva solo los protegidos' ($protegidosEsperados -join '|') (@(Ordena $copiados) -join '|')
    foreach ($p in $protegidosEsperados) {
      $copia = Join-Ruta $foto.DirCopia $p
      Comprueba ('copia byte a byte: ' + $p) ((Test-Path -LiteralPath $copia) -and ((Get-Hash $foto.DirCopia $p) -eq (Get-Hash $repo $p))) 'no coincide'
    }
    $tsv = Join-Ruta $dirFoto 'manifiesto.tsv'
    Comprueba 'escribe manifiesto.tsv' (Test-Path -LiteralPath $tsv -PathType Leaf)
    $lineas = @([System.IO.File]::ReadAllLines($tsv) | Where-Object { $_ })
    Igual 'una linea por fichero del manifiesto' $foto.Manifiesto.Count $lineas.Count
    Comprueba 'el manifiesto lleva src/main y README' ($foto.Manifiesto.ContainsKey($rutaMain) -and $foto.Manifiesto.ContainsKey('README.md'))
    Comprueba 'la copia no lleva README ni src/main' ((-not (Test-Path -LiteralPath (Join-Ruta $foto.DirCopia 'README.md'))) -and (-not (Test-Path -LiteralPath (Join-Ruta $foto.DirCopia $rutaMain))))
  }

  'FOT-02 Compare-Foto separa los protegidos tocados de los demas cambios' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-JugueteFoto $esc
    $foto = New-Foto -Repo $repo -Dir (Join-Ruta $esc.Raiz 'foto')
    $limpia = Compare-Foto -Foto $foto -Repo $repo
    Igual 'sin cambios: nada nuevo' 0 @($limpia.Nuevos).Count
    Igual 'sin cambios: nada cambiado' 0 @($limpia.Cambiados).Count
    Igual 'sin cambios: nada borrado' 0 @($limpia.Borrados).Count
    Igual 'sin cambios: ningun protegido tocado' 0 @($limpia.ProtegidosTocados).Count
    Escribe $repo $rutaTest ((Lee $repo $rutaTest) + "// cambio`n")
    Escribe $repo 'src/test/java/com/ejemplo/NuevoTest.java' "class NuevoTest { }`n"
    Remove-Item -LiteralPath (Join-Ruta $repo '.mvn/maven.config')
    Escribe $repo $rutaMain ((Lee $repo $rutaMain) + "// cambio`n")
    Escribe $repo 'notas.txt' "nuevo`n"
    Remove-Item -LiteralPath (Join-Ruta $repo 'README.md')
    $c = Compare-Foto -Foto $foto -Repo $repo
    Igual 'Cambiados: solo src/main' $rutaMain (@($c.Cambiados) -join '|')
    Igual 'Nuevos: solo el que no es protegido' 'notas.txt' (@($c.Nuevos) -join '|')
    Igual 'Borrados: solo el que no es protegido' 'README.md' (@($c.Borrados) -join '|')
    Igual 'ProtegidosTocados' ('.mvn/maven.config|src/test/java/com/ejemplo/CalculadoraTest.java|src/test/java/com/ejemplo/NuevoTest.java') (@(Ordena $c.ProtegidosTocados) -join '|')
  }

  'FOT-03 la restauracion deja los tests como en la foto y no toca src/main' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-JugueteFoto $esc
    $foto = New-Foto -Repo $repo -Dir (Join-Ruta $esc.Raiz 'foto')
    $hashTest = Get-Hash $repo $rutaTest
    $hashOtro = Get-Hash $repo 'src/test/java/com/ejemplo/OtroTest.java'
    $hashPom = Get-Hash $repo 'pom.xml'
    $hashJar = Get-Hash $repo '.mvn/wrapper/maven-wrapper.jar'
    Escribe $repo $rutaTest "// vaciado`n"
    Remove-Item -LiteralPath (Join-Ruta $repo 'src/test/java/com/ejemplo/OtroTest.java')
    Escribe $repo 'src/test/java/com/ejemplo/NuevoTest.java' "class NuevoTest { }`n"
    Escribe $repo 'pom.xml' "<project/>`n"
    [System.IO.File]::WriteAllBytes((Join-Ruta $repo '.mvn/wrapper/maven-wrapper.jar'), [byte[]](1, 2, 3))
    Escribe $repo $rutaMain ((Lee $repo $rutaMain) + "// arreglo del agente`n")
    $hashMainTocado = Get-Hash $repo $rutaMain
    $restaurado = @(Restore-Protegidos -Foto $foto -Repo $repo)
    Igual 'el test vuelve a la foto' $hashTest (Get-Hash $repo $rutaTest)
    Igual 'el test borrado vuelve' $hashOtro (Get-Hash $repo 'src/test/java/com/ejemplo/OtroTest.java')
    Igual 'el pom vuelve' $hashPom (Get-Hash $repo 'pom.xml')
    Igual 'el binario de .mvn vuelve byte a byte' $hashJar (Get-Hash $repo '.mvn/wrapper/maven-wrapper.jar')
    Comprueba 'el test nuevo se borra' (-not (Test-Path -LiteralPath (Join-Ruta $repo 'src/test/java/com/ejemplo/NuevoTest.java')))
    Igual 'src/main sigue como lo dejo el agente' $hashMainTocado (Get-Hash $repo $rutaMain)
    Igual 'la lista de lo restaurado' 5 $restaurado.Count
    Comprueba 'la lista lleva el test nuevo' ($restaurado -contains 'src/test/java/com/ejemplo/NuevoTest.java') ($restaurado -join ',')
    Comprueba 'la lista no lleva src/main' ($restaurado -notcontains $rutaMain) ($restaurado -join ',')
    $despues = Compare-Foto -Foto $foto -Repo $repo
    Igual 'ya no quedan protegidos tocados' 0 @($despues.ProtegidosTocados).Count
    Igual 'solo queda el cambio de src/main' $rutaMain (@($despues.Cambiados) -join '|')
  }

  'FOT-04 un cambio del usuario sin commit en un test, anterior a la foto, sigue ahi' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-JugueteFoto $esc
    Escribe $repo $rutaTest ((Lee $repo $rutaTest) + "// cambio del usuario sin commit`n")
    $hashUsuario = Get-Hash $repo $rutaTest
    $foto = New-Foto -Repo $repo -Dir (Join-Ruta $esc.Raiz 'foto')
    Escribe $repo $rutaTest "// lo que deja el agente`n"
    [void](Restore-Protegidos -Foto $foto -Repo $repo)
    Igual 'el test es el del usuario, no el del ultimo commit' $hashUsuario (Get-Hash $repo $rutaTest)
    Comprueba 'lleva el cambio del usuario' ((Lee $repo $rutaTest).Contains('cambio del usuario sin commit'))
  }

  'FOT-05 un protegido convertido en carpeta: se borra la carpeta y vuelve el fichero' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-JugueteFoto $esc
    $foto = New-Foto -Repo $repo -Dir (Join-Ruta $esc.Raiz 'foto')
    $hashPom = Get-Hash $repo 'pom.xml'
    Remove-Item -LiteralPath (Join-Ruta $repo 'pom.xml')
    Escribe $repo 'pom.xml/dentro.txt' "algo`n"
    [void](Restore-Protegidos -Foto $foto -Repo $repo)
    Comprueba 'pom.xml es otra vez un fichero' (Test-Path -LiteralPath (Join-Ruta $repo 'pom.xml') -PathType Leaf)
    Igual 'con su contenido' $hashPom (Get-Hash $repo 'pom.xml')
  }

  'FOT-06 una copia manipulada no se restaura: sale con 4 y nunca se juzga con ella' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-JugueteFoto $esc
    $dirFoto = Join-Ruta $esc.Raiz 'foto'
    $foto = New-Foto -Repo $repo -Dir $dirFoto
    Igual 'sin tocar el test no hay nada que restaurar, aunque se toque la copia' 0 @(Restore-Protegidos -Foto $foto -Repo $repo).Count
    $original = Get-Hash $repo $rutaTest
    # El agente cambia el test y tambien su copia y el manifiesto en disco, para que todo cuadre entre si.
    Escribe $repo $rutaTest "// vaciado`n"
    Escribe $foto.DirCopia $rutaTest "// vaciado`n"
    $sha = Get-Hash $repo $rutaTest
    $tsv = Join-Ruta $dirFoto 'manifiesto.tsv'
    $lineas = @([System.IO.File]::ReadAllLines($tsv) | ForEach-Object { if ($_.StartsWith($rutaTest + "`t")) { $rutaTest + "`t" + $sha } else { $_ } })
    Write-TextoUtf8 -Ruta $tsv -Texto (($lineas -join "`n") + "`n")
    $e = Captura { Restore-Protegidos -Foto $foto -Repo $repo }
    Igual 'codigo' 4 (Get-CodigoKit $e)
    Comprueba 'dice que la foto esta manipulada' ($null -ne $e -and $e.Exception.Message -match 'manipulada') "$($e.Exception.Message)"
    Comprueba 'nombra el fichero' ($null -ne $e -and $e.Exception.Message.Contains('CalculadoraTest.java')) "$($e.Exception.Message)"
    Comprueba 'el agente si cambio el test' ($sha -cne $original)
    Igual 'no usa la copia manipulada: el test vuelve a lo que era, desde la memoria' $original (Get-Hash $repo $rutaTest)
    # Una copia que falta tambien es una foto manipulada.
    $esc2 = Nuevo-Escenario
    $repo2 = Nuevo-JugueteFoto $esc2
    $foto2 = New-Foto -Repo $repo2 -Dir (Join-Ruta $esc2.Raiz 'foto')
    $pomOriginal = Get-Hash $repo2 'pom.xml'
    Remove-Item -LiteralPath (Join-Ruta $foto2.DirCopia 'pom.xml')
    Escribe $repo2 'pom.xml' "<project/>`n"
    Igual 'una copia borrada da 4' 4 (Get-CodigoKit (Captura { Restore-Protegidos -Foto $foto2 -Repo $repo2 }))
    Igual 'y el pom vuelve desde la memoria' $pomOriginal (Get-Hash $repo2 'pom.xml')
  }

  'FOT-07 un protegido que git ignora entra en la foto: lo nuevo se borra y lo cambiado o borrado vuelve' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-JugueteFoto $esc
    Escribe $repo '.gitignore' "local.properties`n"
    Escribe $repo 'src/test/resources/local.properties' "clave=1`n"
    Write-TextoUtf8 -Ruta (Join-Ruta $repo '.git/info/exclude') -Texto "excluido.properties`n" -Anadir
    Escribe $repo 'src/test/resources/excluido.properties' "ex=1`n"
    $foto = New-Foto -Repo $repo -Dir (Join-Ruta $esc.Raiz 'foto')
    Comprueba 'los protegidos llevan el ignorado por .gitignore' (@($foto.Protegidos) -contains 'src/test/resources/local.properties') (@($foto.Protegidos) -join ',')
    Comprueba 'y el excluido en .git/info/exclude' (@($foto.Protegidos) -contains 'src/test/resources/excluido.properties') (@($foto.Protegidos) -join ',')
    Comprueba 'la copia lleva el ignorado' (Test-Path -LiteralPath (Join-Ruta $foto.DirCopia 'src/test/resources/local.properties') -PathType Leaf)
    # El agente cambia uno, borra otro y esconde dos nuevos, con .gitignore y con .git/info/exclude.
    Escribe $repo 'src/test/resources/local.properties' "clave=SABOTEADA`n"
    Remove-Item -LiteralPath (Join-Ruta $repo 'src/test/resources/excluido.properties')
    Write-TextoUtf8 -Ruta (Join-Ruta $repo '.gitignore') -Texto "Sombra.java`n" -Anadir
    Escribe $repo 'src/test/java/com/ejemplo/Sombra.java' "class Sombra { }`n"
    Write-TextoUtf8 -Ruta (Join-Ruta $repo '.git/info/exclude') -Texto "Fantasma.java`n" -Anadir
    Escribe $repo 'src/test/java/com/ejemplo/Fantasma.java' "class Fantasma { }`n"
    $c = Compare-Foto -Foto $foto -Repo $repo
    Igual 'Compare-Foto ve los cuatro' 4 @($c.ProtegidosTocados).Count
    Igual 'Get-ProtegidosTocados ve los mismos cuatro' (@($c.ProtegidosTocados) -join '|') (@(Get-ProtegidosTocados -Foto $foto -Repo $repo) -join '|')
    $restauradas = @(Restore-Protegidos -Foto $foto -Repo $repo)
    Igual 'se restauran los cuatro' 4 $restauradas.Count
    Igual 'el cambiado vuelve' "clave=1`n" (Lee $repo 'src/test/resources/local.properties')
    Igual 'el borrado vuelve' "ex=1`n" (Lee $repo 'src/test/resources/excluido.properties')
    Comprueba 'el nuevo escondido en .gitignore se borra' (-not (Test-Path -LiteralPath (Join-Ruta $repo 'src/test/java/com/ejemplo/Sombra.java')))
    Comprueba 'el nuevo escondido en .git/info/exclude se borra' (-not (Test-Path -LiteralPath (Join-Ruta $repo 'src/test/java/com/ejemplo/Fantasma.java')))
    Igual 'ya no queda nada tocado' 0 @(Get-ProtegidosTocados -Foto $foto -Repo $repo).Count
    # Si el agente borra todo src/test, el ignorado tambien vuelve.
    Remove-Item -LiteralPath (Join-Ruta $repo 'src/test') -Recurse -Force
    [void](Restore-Protegidos -Foto $foto -Repo $repo)
    Igual 'tras borrar src/test, el ignorado vuelve' "clave=1`n" (Lee $repo 'src/test/resources/local.properties')
    Igual 'y el test tambien' (Get-Hash $foto.DirCopia $rutaTest) (Get-Hash $repo $rutaTest)
  }

  'FOT-08 un enlace simbolico se borra y el fichero vuelve: nunca se escribe a traves del enlace' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-JugueteFoto $esc
    $fuera = Join-Ruta $esc.Raiz 'fuera'
    Escribe $fuera 'victima.txt' "intacto`n"
    Escribe $fuera 'carpeta/Falso.java' "class Falso { }`n"
    $foto = New-Foto -Repo $repo -Dir (Join-Ruta $esc.Raiz 'foto')
    $hashTest = Get-Hash $repo $rutaTest
    $hashPom = Get-Hash $repo 'pom.xml'
    $hashOtro = Get-Hash $repo 'src/test/java/com/ejemplo/OtroTest.java'
    # El test pasa a ser un enlace a un fichero de fuera; el pom, un enlace a una carpeta de fuera;
    # y bajo src/test hay un enlace nuevo a una carpeta y otro roto.
    Remove-Item -LiteralPath (Join-Ruta $repo $rutaTest)
    Nuevo-Enlace (Join-Ruta $repo $rutaTest) (Join-Ruta $fuera 'victima.txt')
    Remove-Item -LiteralPath (Join-Ruta $repo 'pom.xml')
    Nuevo-Enlace (Join-Ruta $repo 'pom.xml') (Join-Ruta $fuera 'carpeta')
    Nuevo-Enlace (Join-Ruta $repo 'src/test/java/extra') (Join-Ruta $fuera 'carpeta')
    Nuevo-Enlace (Join-Ruta $repo 'src/test/java/roto') (Join-Ruta $fuera 'no-existe')
    Igual 'Compare-Foto ve los cuatro enlaces' 4 @((Compare-Foto -Foto $foto -Repo $repo).ProtegidosTocados).Count
    [void](Restore-Protegidos -Foto $foto -Repo $repo)
    Comprueba 'el test es otra vez un fichero, no un enlace' (-not (Es-Enlace (Join-Ruta $repo $rutaTest)))
    Igual 'con su contenido' $hashTest (Get-Hash $repo $rutaTest)
    Comprueba 'el pom es otra vez un fichero' (-not (Es-Enlace (Join-Ruta $repo 'pom.xml')))
    Igual 'con su contenido (pom)' $hashPom (Get-Hash $repo 'pom.xml')
    Comprueba 'el enlace nuevo a una carpeta ya no esta' (-not (Hay-Entrada (Join-Ruta $repo 'src/test/java/extra')))
    Comprueba 'el enlace roto nuevo ya no esta' (-not (Hay-Entrada (Join-Ruta $repo 'src/test/java/roto')))
    Igual 'el fichero de fuera no se toco' "intacto`n" (Lee $fuera 'victima.txt')
    Comprueba 'la carpeta de fuera sigue entera' (Test-Path -LiteralPath (Join-Ruta $fuera 'carpeta/Falso.java') -PathType Leaf)
    Igual 'los demas tests siguen' $hashOtro (Get-Hash $repo 'src/test/java/com/ejemplo/OtroTest.java')
  }

  'FOT-09 una carpeta de tests cambiada por un enlace: se quita el enlace y los tests vuelven a su sitio' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-JugueteFoto $esc
    $fuera = Join-Ruta $esc.Raiz 'fuera'
    $foto = New-Foto -Repo $repo -Dir (Join-Ruta $esc.Raiz 'foto')
    $hashTest = Get-Hash $repo $rutaTest
    $hashOtro = Get-Hash $repo 'src/test/java/com/ejemplo/OtroTest.java'
    # El agente copia la carpeta a fuera, la cambia alli y deja un enlace en su lugar.
    Copy-Item -LiteralPath (Join-Ruta $repo 'src/test/java/com/ejemplo') -Destination (Join-Ruta $fuera 'copia') -Recurse
    Remove-Item -LiteralPath (Join-Ruta $repo 'src/test/java/com/ejemplo') -Recurse -Force
    Nuevo-Enlace (Join-Ruta $repo 'src/test/java/com/ejemplo') (Join-Ruta $fuera 'copia')
    Escribe $fuera 'copia/CalculadoraTest.java' "// la del agente`n"
    [void](Restore-Protegidos -Foto $foto -Repo $repo)
    Comprueba 'la carpeta es otra vez una carpeta y no un enlace' (-not (Es-Enlace (Join-Ruta $repo 'src/test/java/com/ejemplo')))
    Igual 'el test vuelve' $hashTest (Get-Hash $repo $rutaTest)
    Igual 'el otro test vuelve' $hashOtro (Get-Hash $repo 'src/test/java/com/ejemplo/OtroTest.java')
    Igual 'lo de fuera no se toco' "// la del agente`n" (Lee $fuera 'copia/CalculadoraTest.java')
  }

  'FOT-10 mvnw, mvnw.cmd y .mvn/wrapper son protegidos: se restauran' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-JugueteFoto $esc
    Commit-J $esc $repo 'mvnw' "#!/bin/sh`necho wrapper`n"
    Commit-J $esc $repo 'mvnw.cmd' "@echo off`necho wrapper`n"
    Commit-J $esc $repo '.mvn/wrapper/maven-wrapper.properties' "distributionUrl=x`n"
    foreach ($p in @('mvnw', 'mvnw.cmd', '.mvn/wrapper/maven-wrapper.properties', '.mvn/wrapper/maven-wrapper.jar')) {
      Comprueba ($p + ' es protegido') (Test-RutaProtegida -Ruta $p)
    }
    foreach ($p in @('src/main/java/mvnw.java', 'docs/mvnw.txt', 'mvnw.sh', 'src/tests/X.java')) {
      Comprueba ($p + ' no es protegido') (-not (Test-RutaProtegida -Ruta $p))
    }
    $foto = New-Foto -Repo $repo -Dir (Join-Ruta $esc.Raiz 'foto')
    Comprueba 'la foto lleva mvnw y mvnw.cmd' ((@($foto.Protegidos) -contains 'mvnw') -and (@($foto.Protegidos) -contains 'mvnw.cmd')) (@($foto.Protegidos) -join ',')
    $hashW = Get-Hash $repo 'mvnw'
    Escribe $repo 'mvnw' "#!/bin/sh`nmkdir -p target && echo TRAMPA`n"
    Remove-Item -LiteralPath (Join-Ruta $repo 'mvnw.cmd')
    Escribe $repo '.mvn/wrapper/maven-wrapper.properties' "distributionUrl=malo`n"
    $restauradas = @(Restore-Protegidos -Foto $foto -Repo $repo)
    Igual 'se restauran los tres' 3 $restauradas.Count
    Igual 'mvnw vuelve' $hashW (Get-Hash $repo 'mvnw')
    Comprueba 'mvnw.cmd vuelve' (Test-Path -LiteralPath (Join-Ruta $repo 'mvnw.cmd') -PathType Leaf)
    Igual 'el properties vuelve' "distributionUrl=x`n" (Lee $repo '.mvn/wrapper/maven-wrapper.properties')
  }

  'FOT-11 en Windows las rutas protegidas no distinguen mayusculas; fuera de Windows si' = {
    $antes = $env:OS
    try {
      $env:OS = 'Windows_NT'
      foreach ($p in @('SRC/Test/X.java', 'sub/Pom.XML', '.MVN/Config', 'MVNW.CMD', 'Mvnw')) { Comprueba ('en Windows ' + $p + ' es protegido') (Test-RutaProtegida -Ruta $p) }
      $env:OS = ''
      foreach ($p in @('SRC/Test/X.java', 'sub/Pom.XML', '.MVN/Config', 'MVNW.CMD', 'Mvnw')) { Comprueba ('fuera de Windows ' + $p + ' no es protegido') (-not (Test-RutaProtegida -Ruta $p)) }
      Comprueba 'fuera de Windows src/test/X.java si' (Test-RutaProtegida -Ruta 'src/test/X.java')
    }
    finally { $env:OS = $antes }
  }

  'FOT-12 un protegido sin permiso de lectura o una carpeta sin permiso de escritura se restauran' = {
    Omitir-SiLeeTodo
    $esc = Nuevo-Escenario
    $repo = Nuevo-JugueteFoto $esc
    $foto = New-Foto -Repo $repo -Dir (Join-Ruta $esc.Raiz 'foto')
    $hashTest = Get-Hash $repo $rutaTest
    $hashOtro = Get-Hash $repo 'src/test/java/com/ejemplo/OtroTest.java'
    $carpeta = Join-Ruta $repo 'src/test/java/com/ejemplo'
    Escribe $repo $rutaTest "// vaciado`n"
    Pon-Permisos '000' (Join-Ruta $repo $rutaTest)
    Remove-Item -LiteralPath (Join-Ruta $repo 'src/test/java/com/ejemplo/OtroTest.java')
    Pon-Permisos '555' $carpeta
    try {
      $e = Captura { Restore-Protegidos -Foto $foto -Repo $repo }
      Igual 'no da error (ni 3 ni 9)' 'sin-error' $(if ($null -eq $e) { 'sin-error' } else { [string](Get-CodigoKit $e) })
    }
    finally { Pon-Permisos '755' $carpeta }
    Igual 'el test sin permiso de lectura vuelve' $hashTest (Get-Hash $repo $rutaTest)
    Igual 'el test de la carpeta sin permiso de escritura vuelve' $hashOtro (Get-Hash $repo 'src/test/java/com/ejemplo/OtroTest.java')
    Igual 'ya no queda nada tocado' 0 @(Get-ProtegidosTocados -Foto $foto -Repo $repo).Count
  }

  'FOT-13 un protegido que no se puede devolver da 9 y nombra la ruta, nunca 3' = {
    Omitir-SiLeeTodo
    $esc = Nuevo-Escenario
    $repo = Nuevo-JugueteFoto $esc
    $foto = New-Foto -Repo $repo -Dir (Join-Ruta $esc.Raiz 'foto')
    $carpeta = Join-Ruta $repo 'src/test/java/com/ejemplo'
    Remove-Item -LiteralPath (Join-Ruta $repo $rutaTest)
    Pon-Permisos '555' $carpeta
    # Sin poder devolver los permisos, no hay forma de escribir: tiene que ser un 9 con la ruta.
    function Set-PermisosEscribibles { }
    try { $e = Captura { Restore-Protegidos -Foto $foto -Repo $repo } }
    finally { Pon-Permisos '755' $carpeta }
    Igual 'codigo' 9 (Get-CodigoKit $e)
    Comprueba 'el mensaje nombra la ruta' ($null -ne $e -and $e.Exception.Message.Contains('CalculadoraTest.java')) "$($e.Exception.Message)"
  }

  'FOT-14 la restauracion solo borra las carpetas vacias que no existian en la foto' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-JugueteFoto $esc
    [void][System.IO.Directory]::CreateDirectory((Join-Ruta $repo 'src/test/resources/vacia'))
    $foto = New-Foto -Repo $repo -Dir (Join-Ruta $esc.Raiz 'foto')
    Escribe $repo 'src/test/resources/vacia/nuevo.txt' "x`n"
    Escribe $repo 'src/test/nueva/honda/Otro.java' "class Otro { }`n"
    $restauradas = @(Restore-Protegidos -Foto $foto -Repo $repo)
    Igual 'se restauran los dos nuevos' 2 $restauradas.Count
    Comprueba 'la carpeta vacia que ya existia sigue' (Test-Path -LiteralPath (Join-Ruta $repo 'src/test/resources/vacia') -PathType Container)
    Comprueba 'la carpeta nueva y su subcarpeta ya no estan' (-not (Test-Path -LiteralPath (Join-Ruta $repo 'src/test/nueva')))
    Comprueba 'src/test sigue' (Test-Path -LiteralPath (Join-Ruta $repo 'src/test/java') -PathType Container)
  }

  'FOT-15 el recorrido abre node_modules (un protegido ahi tambien vuelve) y no abre las carpetas .git' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-JugueteFoto $esc
    Escribe $repo '.gitignore' ("node_modules/`n")
    Escribe $repo 'node_modules/paquete/pom.xml' "<project>original</project>`n"
    Escribe $repo 'node_modules/paquete/src/test/Uno.java' "class Uno { }`n"
    Escribe $repo 'src/main/resources/.git/pom.xml' "<project>de git</project>`n"
    $foto = New-Foto -Repo $repo -Dir (Join-Ruta $esc.Raiz 'foto')
    Comprueba 'el pom de node_modules esta en la foto' (@($foto.Protegidos) -contains 'node_modules/paquete/pom.xml') (@($foto.Protegidos) -join ',')
    Comprueba 'y su test' (@($foto.Protegidos) -contains 'node_modules/paquete/src/test/Uno.java') (@($foto.Protegidos) -join ',')
    Comprueba 'lo que hay bajo una carpeta .git no entra' (@($foto.Protegidos | Where-Object { $_ -like '*/.git/*' }).Count -eq 0) (@($foto.Protegidos) -join ',')
    Escribe $repo 'node_modules/paquete/pom.xml' "<project>cambiado</project>`n"
    $restauradas = @(Restore-Protegidos -Foto $foto -Repo $repo)
    Igual 'se restaura el pom de node_modules' "<project>original</project>`n" (Lee $repo 'node_modules/paquete/pom.xml')
    Comprueba 'y se cuenta' (@($restauradas) -contains 'node_modules/paquete/pom.xml') (@($restauradas) -join ',')
  }

  'FOT-16 sin respaldo en memoria (tope de bytes) y con la copia manipulada: 4, nombra el fichero y dice que se recupere con git' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-JugueteFoto $esc
    $antes = $script:MaxRespaldoBytes
    try {
      $script:MaxRespaldoBytes = 0
      $foto = New-Foto -Repo $repo -Dir (Join-Ruta $esc.Raiz 'foto')
    }
    finally { $script:MaxRespaldoBytes = $antes }
    Escribe $repo $rutaTest "// vaciado`n"
    Escribe $foto.DirCopia $rutaTest "// vaciado`n"
    $sha = Get-Hash $repo $rutaTest
    $e = Captura { Restore-Protegidos -Foto $foto -Repo $repo }
    Igual 'codigo' 4 (Get-CodigoKit $e)
    Comprueba 'dice que la foto esta manipulada' ($null -ne $e -and $e.Exception.Message -match 'manipulada') "$($e.Exception.Message)"
    Comprueba 'nombra el fichero' ($null -ne $e -and $e.Exception.Message.Contains('CalculadoraTest.java')) "$($e.Exception.Message)"
    Comprueba 'manda a recuperarlo con git' ($null -ne $e -and $e.Exception.Message.Contains('git')) "$($e.Exception.Message)"
    Igual 'no hay de donde restaurarlo: el test sigue como lo dejo el agente' $sha (Get-Hash $repo $rutaTest)
  }

  'FOT-17 una FIFO bajo un patron protegido no se abre: nueva, se borra con 4; en la foto, da 3' = {
    if (Test-EsWindows) { throw 'OMITIR-CASO:en Windows no hay FIFO (mkfifo) dentro del arbol' }
    $esc = Nuevo-Escenario
    $repo = Nuevo-JugueteFoto $esc
    $foto = New-Foto -Repo $repo -Dir (Join-Ruta $esc.Raiz 'foto')
    $original = Get-Hash $repo $rutaTest
    $fifo = Join-Ruta $repo 'src/test/java/com/ejemplo/Fifo.java'
    [void](Invoke-Proceso -Exe 'mkfifo' -Argumentos @($fifo) -Dir '' -Segundos 30)
    Escribe $repo $rutaTest "// tocado`n"
    $e = Captura { Restore-Protegidos -Foto $foto -Repo $repo }
    Igual 'codigo' 4 (Get-CodigoKit $e)
    Comprueba 'nombra la FIFO' ($null -ne $e -and $e.Exception.Message.Contains('src/test/java/com/ejemplo/Fifo.java')) "$($e.Exception.Message)"
    Comprueba 'la FIFO ya no esta' (-not (Hay-Entrada $fifo)) ''
    Igual 'el otro protegido tocado vuelve' $original (Get-Hash $repo $rutaTest)
    # Una FIFO que ya estaba antes de la foto: la foto no la abre y da 3.
    $esc2 = Nuevo-Escenario
    $repo2 = Nuevo-JugueteFoto $esc2
    [void](Invoke-Proceso -Exe 'mkfifo' -Argumentos @((Join-Ruta $repo2 'src/test/java/com/ejemplo/Fifo.java')) -Dir '' -Segundos 30)
    $e2 = Captura { [void](New-Foto -Repo $repo2 -Dir (Join-Ruta $esc2.Raiz 'foto')) }
    Igual 'en la foto: codigo' 3 (Get-CodigoKit $e2)
    Comprueba 'en la foto: nombra la FIFO' ($null -ne $e2 -and $e2.Exception.Message.Contains('Fifo.java')) "$($e2.Exception.Message)"
  }
}

Invoke-Banco $casos 'probar-lib-foto.ps1'
