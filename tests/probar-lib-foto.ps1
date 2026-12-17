# probar-lib-foto.ps1 - Pruebas de lib/foto.ps1 (contrato 5.4): la foto del arbol, su comparacion y la restauracion de los protegidos.
# Solo ASCII.
param([string]$Dir = '', [string]$Solo = '', [switch]$Conservar)
. (Join-Path $PSScriptRoot 'comun-pruebas.ps1')

$rutaMain = 'src/main/java/com/ejemplo/Calculadora.java'
$rutaTest = 'src/test/java/com/ejemplo/CalculadoraTest.java'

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
}

Invoke-Banco $casos 'probar-lib-foto.ps1'
