# probar-lib-informe.ps1 - Pruebas de lib/informe.ps1 (contrato 5.11): el filtro del informe de la VDI y sus ayudas.
# Todos los nombres, rutas y servidores de este banco son inventados. Las rutas de usuario van partidas para que
# este fichero no se encuentre a si mismo en la prueba de privacidad. Solo ASCII.
param([string]$Dir = '', [string]$Solo = '', [switch]$Conservar)
. (Join-Path $PSScriptRoot 'comun-pruebas.ps1')

# Hay este trozo en el texto, sin distinguir mayusculas?
function Hay([string]$Texto, [string]$Trozo) { return ($Texto.IndexOf($Trozo, [System.StringComparison]::OrdinalIgnoreCase) -ge 0) }

$casos = [ordered]@{
  'INF-01 quita el usuario, el equipo, el dominio, el perfil, una ruta UNC, un correo, una URL, un remoto ssh y el id del modelo' = {
    $usuario = 'jperez-prueba'
    $equipo = 'EQUIPO-PRUEBA'
    $dominio = 'DOMINIO-PRUEBA'
    $perfil = 'C:\Us' + 'ers\' + $usuario
    $kit = 'C:\herramientas\kit-java'
    $texto = (@(
        ('Kit en ' + $kit + '\lib\comun.ps1'),
        ('Perfil ' + $perfil + '\proyectos\juguete\pom.xml'),
        'Otra ruta D:\datos\cliente\fichero.txt y C:/trabajo/sub carpeta/x.log',
        'Compartido \\servidor-prueba\recurso\carpeta\fichero.txt',
        ('Sesion de ' + $dominio + '\' + $usuario + ' en ' + $equipo),
        ('Correo ' + $usuario + '@corp.example.invalid'),
        'Web https://git.example.invalid/equipo/repo.git y https://repo.example.invalid/maven2',
        'Remoto git@git.example.invalid:equipo/repo.git',
        'Remoto ssh://git@git.example.invalid/equipo/repo.git',
        'Servidor nexus.corp.example.invalid no responde',
        'Modelo modelo-prueba y modelo-fuerte-prueba') -join "`n")
    $exactos = @{ $kit = '<kit>'; $perfil = '%USERPROFILE%'; 'modelo-prueba' = '<modelo>'; 'modelo-fuerte-prueba' = '<modelo>' }
    $r = Protect-Informe -Texto $texto -Exactos $exactos -Nombres @($usuario, $equipo, $dominio)
    foreach ($privado in @($usuario, $equipo, $dominio, 'herramientas', 'servidor-prueba', 'datos\cliente', 'trabajo/sub', 'git.example.invalid', 'repo.example.invalid', 'nexus.corp', 'equipo/repo', 'modelo-prueba', 'modelo-fuerte-prueba')) {
      Comprueba ('no queda ' + $privado) (-not (Hay $r $privado)) $r
    }
    foreach ($marca in @('<kit>', '%USERPROFILE%', '<modelo>', '<x>', '<redactado>')) {
      Comprueba ('sale la marca ' + $marca) ($r.Contains($marca)) $r
    }
    Comprueba 'lo que cuelga del kit ya no se deja: va a <x>' (-not $r.Contains('comun.ps1')) $r
    Comprueba 'las palabras normales se quedan' ($r.Contains('Sesion de') -and $r.Contains('no responde')) $r
  }

  'INF-02 deja las versiones, pom.xml y 127.0.0.1; un fichero con nombre propio va a <x>' = {
    $texto = (@('gh version 2.91.0', 'Copilot 1.0.119', 'Apache Maven 3.9.9', 'pom.xml', 'settings.xml',
        'servidor local 127.0.0.1 puerto 8080', 'Tests run: 3, Failures: 1, Errors: 0, Skipped: 0') -join "`n")
    $r = Protect-Informe -Texto $texto -Exactos @{} -Nombres @()
    Igual 'el texto no cambia' $texto $r
    Igual 'un nombre de fichero propio no pasa' 'ver <x> ahora' (Protect-Informe -Texto 'ver cliente-acme.xml ahora')
    Igual 'una IP no pasa' 'ver <x> ahora' (Protect-Informe -Texto 'ver 203.0.113.9 ahora')
  }

  'INF-03 sin que se lo pidan, quita el usuario, el equipo, el dominio y el perfil del entorno' = {
    $usuario = 'zeta-usuario-prueba'
    $perfil = 'C:\Us' + 'ers\' + $usuario
    $valores = @{ USERNAME = $usuario; COMPUTERNAME = 'ZETA-EQUIPO-PRUEBA'; USERDOMAIN = 'ZETA-DOMINIO-PRUEBA'; USERPROFILE = $perfil }
    $antes = @{}
    foreach ($k in $valores.Keys) {
      $antes[$k] = [System.Environment]::GetEnvironmentVariable($k)
      [System.Environment]::SetEnvironmentVariable($k, [string]$valores[$k])
    }
    try {
      $texto = ('Perfil ' + $perfil + '\x\pom.xml; sesion de ZETA-DOMINIO-PRUEBA\' + $usuario + ' en ZETA-EQUIPO-PRUEBA')
      $r = Protect-Informe -Texto $texto
      foreach ($privado in @($usuario, 'ZETA-EQUIPO-PRUEBA', 'ZETA-DOMINIO-PRUEBA')) { Comprueba ('no queda ' + $privado) (-not (Hay $r $privado)) $r }
      Comprueba 'el perfil sale como %USERPROFILE%' ($r.Contains('%USERPROFILE%')) $r
    }
    finally { foreach ($k in $antes.Keys) { [System.Environment]::SetEnvironmentVariable($k, $antes[$k]) } }
  }

  'INF-04 pasa antes por el filtro de secretos y un texto ya filtrado no cambia' = {
    $texto = "Authorization: Bearer abcdefgh12345678xyz`nclave db.password=SuperClave123 listo`nversion 2.91.0"
    $r = Protect-Informe -Texto $texto
    Comprueba 'sale una marca REDACTED' ($r.Contains('[REDACTED_')) $r
    Comprueba 'el secreto del Bearer ya no esta' (-not $r.Contains('abcdefgh12345678xyz')) $r
    Comprueba 'la clave ya no esta' (-not $r.Contains('SuperClave123')) $r
    Comprueba 'la version sigue' ($r.Contains('2.91.0')) $r
    Igual 'filtrar dos veces da lo mismo que una' $r (Protect-Informe -Texto $r)
    Igual 'un texto vacio da vacio' '' (Protect-Informe -Texto '')
  }

  'INF-05 una ruta absoluta de Linux pasa a <x> y se lleva el resto de la linea, que puede ser parte de la ruta' = {
    $r = Protect-Informe -Texto 'Maven en /usr/local/maven/bin/mvn y el fichero src/main/java/a/B.java'
    Igual 'la ruta y lo que sigue' 'Maven en <x>' $r
    $r2 = Protect-Informe -Texto 'Cae en D:\work\cliente acme, y sigue con otra cosa'
    Igual 'sin comilla ni cierre, la ruta se lleva el resto de la linea' 'Cae en <x>' $r2
    $r3 = Protect-Informe -Texto 'Dijo "D:\work\cliente acme" y nada mas'
    Igual 'entre comillas acaba en la comilla de cierre' 'Dijo <x> y nada mas' $r3
    $r4 = Protect-Informe -Texto 'Corre cmd /c dir sin tocar nada'
    Igual 'una barra al principio de una palabra empieza una ruta, tambien en /c (la privacidad manda)' 'Corre cmd <x>' $r4
  }

  'INF-06 los valores conocidos se quitan primero: el kit sale como <kit> y no se mezcla con el filtro de palabras' = {
    $kit = 'D:\herramientas\kit-java'
    $r = Protect-Informe -Texto ('Carpeta: ' + $kit + ' y ' + $kit.Replace('\', '/') + ' otra vez') -Exactos @{ $kit = '<kit>' }
    Igual 'las dos formas de la ruta' 'Carpeta: <kit> y <kit> otra vez' $r
    $r2 = Protect-Informe -Texto ('Fallo en ' + $kit + '\lib\comun.ps1') -Exactos @{ $kit = '<kit>' }
    Igual 'lo que cuelga del kit es una palabra mas y va a <x>' 'Fallo en <kit><x>' $r2
  }

  'INF-07 Get-VersionJavaMayor saca la version mayor de cada forma de -version' = {
    Igual 'java 17' 17 (Get-VersionJavaMayor -Texto 'openjdk version "17.0.9" 2023-10-17')
    Igual 'java 8 con la forma vieja' 8 (Get-VersionJavaMayor -Texto 'java version "1.8.0_392"')
    Igual 'java 21 sin punto' 21 (Get-VersionJavaMayor -Texto 'openjdk version "21" 2023-09-19')
    Igual 'java 21 de prueba' 21 (Get-VersionJavaMayor -Texto 'openjdk version "21-ea" 2023-09-19')
    Igual 'un texto sin version' 0 (Get-VersionJavaMayor -Texto 'esto no es java')
    Igual 'un texto vacio' 0 (Get-VersionJavaMayor -Texto '')
  }

  'INF-08 Get-OpcionesCopilot dice que opciones faltan y cual es la de esfuerzo' = {
    $propias = @(Get-OpcionesDelKit)
    Comprueba 'el kit usa mas de 10 opciones' ($propias.Count -gt 10) "$($propias.Count)"
    foreach ($o in @('-p', '--model', '--max-ai-credits', '--usage-output-file', '--deny-tool', '--available-tools')) { Comprueba ('el kit usa ' + $o) ($propias -contains $o) ($propias -join ' ') }
    $ayuda = (@($propias | ForEach-Object { '  ' + $_ + ' <valor>   texto de ayuda' }) + '  --reasoning-effort <nivel>   esfuerzo') -join "`n"
    $todas = Get-OpcionesCopilot -Ayuda $ayuda
    Igual 'no falta ninguna' 0 @($todas.Opciones | Where-Object { -not $_.Esta }).Count
    Igual 'la opcion de esfuerzo' '--reasoning-effort' $todas.Esfuerzo
    $sinTope = ($ayuda -split "`n" | Where-Object { $_ -notmatch 'max-ai-credits' }) -join "`n"
    $faltas = Get-OpcionesCopilot -Ayuda ($sinTope.Replace('--reasoning-effort', '--effort'))
    $mal = @($faltas.Opciones | Where-Object { -not $_.Esta } | ForEach-Object { $_.Opcion })
    Igual 'solo falta --max-ai-credits' '--max-ai-credits' ($mal -join ',')
    Igual 'la opcion de esfuerzo es otra' '--effort' $faltas.Esfuerzo
    $nada = Get-OpcionesCopilot -Ayuda '  --print   imprime'
    Comprueba '-p no se confunde con --print' (@($nada.Opciones | Where-Object { $_.Opcion -eq '-p' -and $_.Esta }).Count -eq 0)
    Igual 'sin opcion de esfuerzo' '' $nada.Esfuerzo
    Igual 'sin ayuda, nada esta' 0 @((Get-OpcionesCopilot -Ayuda '').Opciones | Where-Object { $_.Esta }).Count
  }

  'INF-09 Get-IdsFallidos saca los IDs de los casos que fallan, hasta 30 y sin repetir' = {
    $lineas = @('probar-lib-base.ps1: 1 bien, 2 mal, 0 omitidas (3 s)', 'FALLA MVN-01 una tabla de 10 casos', '        esperaba 1 y hay 2',
      'FALLA probar-x.ps1: no dio RESUMEN (codigo 1)', '        otra linea', 'FALLA MVN-01 el mismo ID otra vez', 'PRUEBAS: 1 bien, 3 mal, 0 omitidas (PowerShell 7.0.0 Core)')
    $ids = @(Get-IdsFallidos -Texto ($lineas -join "`n"))
    Igual 'los IDs y el banco' 'MVN-01,probar-x.ps1' ($ids -join ',')
    $muchas = @(1..40 | ForEach-Object { 'FALLA ABC-' + $_.ToString('00') + ' caso ' + $_ })
    Igual 'como mucho 30' 30 @(Get-IdsFallidos -Texto ($muchas -join "`n")).Count
    Igual 'sin fallos' 0 @(Get-IdsFallidos -Texto "PRUEBAS: 5 bien, 0 mal, 0 omitidas (PowerShell 7.0.0 Core)").Count
  }

  'INF-10 Read-LineaCreditos lee la ultima linea de creditos de una orden' = {
    $a = Read-LineaCreditos -Texto "RESULTADO: PASA`nCREDITOS: gastados 1.5 de 8 en 2 llamadas"
    Comprueba 'la hay' $a.Hay
    Igual 'gastado' 1.5 $a.Gastado
    Igual 'llamadas' 2 $a.Llamadas
    Igual 'sin dato' 0 $a.SinDato
    $b = Read-LineaCreditos -Texto 'CREDITOS: gastados 3 de 3 en 3 llamadas (2 sin dato, contadas a su tope)'
    Igual 'sin dato dos' 2 $b.SinDato
    $c = Read-LineaCreditos -Texto 'CREDITOS: gastados 0 en 0 llamadas'
    Comprueba 'la forma corta tambien' ($c.Hay -and $c.Llamadas -eq 0)
    $d = Read-LineaCreditos -Texto "CREDITOS: gastados 1 de 8 en 1 llamada`nCREDITOS: gastados 2 de 8 en 2 llamadas"
    Igual 'vale la ultima' 2 $d.Gastado
    Comprueba 'un texto sin la linea' (-not (Read-LineaCreditos -Texto 'nada de nada').Hay)
  }

  'INF-11 ninguna de las formas que dieron los verificadores deja nada del dato' = {
    $us = 'C:\Us' + 'ers\'
    $ene = [string][char]0xF1
    $perfil = $us + 'fulanito'
    $valores = @{ USERNAME = 'fulanito'; COMPUTERNAME = 'PC-ACME01'; USERDOMAIN = 'DOMACME'; USERPROFILE = $perfil }
    $antes = @{}
    foreach ($k in $valores.Keys) { $antes[$k] = [System.Environment]::GetEnvironmentVariable($k); [System.Environment]::SetEnvironmentVariable($k, [string]$valores[$k]) }
    try {
      $correoTildes = 'autor jos' + [char]0xE9 + '.garc' + [char]0xED + 'a' + '@acme.example.invalid'
      $tabla = @(
        @('R01 unidad en JSON', 'D:\\proyectos\\cliente-acme\\src\\Main.java', 'cliente-acme'),
        @('R02 UNC en JSON', '\\\\srv-acme\\compartido\\x', 'srv-acme'),
        @('R03 UNC con barras', '//srv-acme/compartido/cliente-acme', 'srv-acme'),
        @('R04 ruta tras dos puntos', 'CLASSPATH=lib/a.jar:/srv/cliente-acme/lib/b.jar', 'cliente-acme'),
        @('R05 subruta bajo el perfil', ($perfil + '\proyectos\cliente-acme\pom.xml'), 'cliente-acme'),
        @('R06 OneDrive bajo el perfil', ($perfil + '\OneDrive - Acme SA\kit'), 'Acme SA'),
        @('R07 ruta larga UNC', '\\?\UNC\srv-acme\compartido\x', 'srv-acme'),
        @('R08 smb', 'smb://srv-acme/compartido', 'srv-acme'),
        @('R09 URL con credenciales', 'https://fulanito:Secreto123@git.acme.example.invalid/eq/repo.git', 'Secreto123'),
        @('R10 remoto scp', ('git' + '@git.acme.example.invalid:equipo/cliente-acme.git'), 'cliente-acme'),
        @('R11 dominio y usuario', 'DOMACME\fulanito', 'fulanito'),
        @('R12 servidor de dos etiquetas', 'Unknown host nexus.miacme', 'miacme'),
        @('R13 unidad con espacio en la ultima carpeta', '"D:\work\cliente acme"', 'acme'),
        @('R14 ruta con enie', ('/srv/compa' + $ene + 'ia-acme/x'), 'acme'),
        @('R15 correo sin dominio de nivel superior', 'fulano.garcia@acme', 'fulano.garcia'),
        @('R18 UTF-16 leido como UTF-8', [System.Text.Encoding]::UTF8.GetString([System.Text.Encoding]::Unicode.GetBytes($us + 'fulanito\x')), 'fulanito'),
        @('P01 Linux con espacio', 'fallo en /srv/datos/clientes acme/repo-acme/pom.xml', 'repo-acme'),
        @('P02 Linux con enie', ('fallo en /srv/compania/a' + $ene + 'o-fiscal/repo-acme/pom.xml'), 'repo-acme'),
        @('P03 tilde del home', 'leido ~/Proyectos/banco-acme/repo-acme', 'banco-acme'),
        @('P04 unidad con espacio al final', 'en D:\repos\nominas banco acme', 'banco acme'),
        @('P05 perfil con espacio', ('en ' + $us + 'Juan Perez\repo'), 'Perez'),
        @('P06 IP interna', 'proxy 10.20.30.40:8080 rechazado', '10.20.30.40'),
        @('P06b IP sin puerto', 'proxy 10.20.30.40 rechazado', '10.20.30.40'),
        @('P07 servidor de dos etiquetas', 'no se resuelve nexus.acme', 'acme'),
        @('P08 servidor de una etiqueta con cifras', 'Connect to SRVNEXUS01:8081 failed', 'SRVNEXUS01'),
        @('P08b servidor sin puerto', 'servidor BUILD07 caido', 'BUILD07'),
        @('P09 servidor que empieza por cifra', 'Connect to 01-nexus.acme.example.invalid failed', 'nexus.acme'),
        @('P10 jdbc', 'url jdbc:oracle:thin:@dbacme:1521/PRODACME', 'dbacme'),
        @('P11 correo con tildes', $correoTildes, 'garc'),
        @('P12 correo sin punto', 'autor juan.perez@acme', 'juan.perez'),
        @('P13 URL local con ruta', 'GET http://localhost:8081/repository/acme-nominas/x', 'acme-nominas'),
        @('P14 token local que no es hex', 'http://localhost:8081/x?token=ZXhhbXBsZXRva2Vu99', 'ZXhhbXBsZXRva2Vu'),
        @('P15 ftp con clave', 'sube a ftp://deploy:clave123@ftp.acme.example.invalid/x', 'clave123'),
        @('P16 repo con dueno', 'remote: acme-org/nominas-batch not found', 'nominas-batch'),
        @('P17 rama', 'On branch feature/ACME-1234-nominas-marzo', 'ACME-1234'),
        @('P18 id de modelo que no esta en los ajustes', ('pedi modelo-prueba y uso gp' + 't-9-turbo-x'), 'turbo'),
        @('P19 UTF-16 con NUL', [string]::Join([string][char]0, [char[]]($us + 'jperez\repo')), 'jperez'),
        @('P20 URL con credenciales', 'https://juan:Secreto99@git.acme.example.invalid/x.git', 'Secreto99'),
        @('P21 ruta de una carpeta', 'cd /repo-nominas-acme', 'acme'),
        @('P22 ruta relativa', 'en ..\..\nominas-acme\src', 'acme'),
        @('P23 UNC con espacios', 'copia \\srvfiles\Area Nominas\Juan Perez\x.txt', 'Perez'),
        @('P24 ruta con %5C', 'C%3A%5CUsers%5Cjperez%5Crepo', 'jperez'),
        @('P25 token de GitHub', 'token ghp_abcdefghijklmnopqrstuvwxyz0123456789', 'ghp_abcdefghijklmnop'),
        @('P26 Bearer', 'Authorization: Bearer abcdEFGH1234.ijklMNOP5678', 'abcdEFGH1234'),
        @('P27 variables de entorno', 'JAVA_HOME=/usr/lib/jvm/jdk-17 MAVEN_USER=jperez77', 'jperez77'),
        @('P28 dominio y usuario ajenos', 'whoami ACMECORP\jperez', 'jperez'),
        @('P29 scp sin usuario', 'origin  git.acme.example.invalid:equipo/nominas.git (fetch)', 'nominas'),
        @('P30 unidad con espacios', 'C:\Program Files\Acme Bank Tools\bin\copilot.cmd no arranca', 'Bank'),
        @('P31 correo cortado a 160', (('x' * 140 + ' juan.perez@acme.example.invalid').Substring(0, 160)), 'juan.perez'),
        @('P32 WSL', ('/mnt/c/Us' + 'ers/jperez/repo'), 'jperez'),
        @('C1 Maven home con espacio', 'Maven home: /opt/herramientas acme/maven', 'acme/maven'),
        @('C1b runtime con enie', ('runtime: /usr/lib/jvm/a' + $ene + 'o-2026/jdk-nominas'), 'jdk-nominas'),
        @('C2 servidor de una etiqueta con puerto', 'Connect to SRVPROXY01:8080 [SRVPROXY01] failed: Connection refused', 'SRVPROXY01'),
        @('C2b servidor con final desconocido', 'no resuelve nexus.acmecorp', 'acmecorp'),
        @('C3 correo con tildes', ('contacto jos' + [char]0xE9 + '.garc' + [char]0xED + 'a@acme.example.invalid'), 'garc')
      )
      foreach ($fila in $tabla) {
        $salida = Protect-Informe -Texto $fila[1] -Exactos @{ 'modelo-prueba' = '<modelo>' } -Nombres @()
        $limpio = $salida.Replace([string][char]0, '')
        Comprueba ($fila[0] + ': no queda ' + $fila[2]) ($limpio.IndexOf($fila[2], [System.StringComparison]::OrdinalIgnoreCase) -lt 0) ($fila[1].Replace([string][char]0, '') + '  ->  ' + $limpio)
        Comprueba ($fila[0] + ': no deja ningun NUL') (-not $salida.Contains([string][char]0)) $limpio
      }
    }
    finally { foreach ($k in $antes.Keys) { [System.Environment]::SetEnvironmentVariable($k, $antes[$k]) } }
  }

  'INF-12 una frase normal de error de Maven conserva sus palabras' = {
    $frases = @(
      '[ERROR] Failed to execute goal on project calculadora: Could not resolve dependencies. The build cannot continue!',
      '[ERROR] Non-resolvable parent POM for the project: Could not transfer artifact, see the log (default-compile).',
      '[INFO] BUILD FAILURE',
      '[ERROR] Tests run: 3, Failures: 1, Errors: 0, Skipped: 0, Time elapsed: 0.015 s',
      'Java version: 17.0.9 y Apache Maven 3.9.6 en 21.0.2')
    foreach ($f in $frases) { Igual ('sin cambios: ' + $f) $f (Protect-Informe -Texto $f) }
    $mezcla = Protect-Informe -Texto '[ERROR] Failed to read org.ejemplo:lib:jar:1.0 en central (default) on project calculadora'
    Igual 'solo cambia la palabra con puntos y dos puntos' '[ERROR] Failed to read <x> en central (default) on project calculadora' $mezcla
    $varias = Protect-Informe -Texto 'uno a/b c\d e@f dos'
    Igual 'varias palabras raras seguidas pasan a un solo <x>' 'uno <x> dos' $varias
  }

  'INF-13 un texto en UTF-16 leido como UTF-8 pierde sus NUL y se filtra despues' = {
    $us = 'C:\Us' + 'ers\'
    $ancho = [System.Text.Encoding]::UTF8.GetString([System.Text.Encoding]::Unicode.GetBytes($us + 'fulanito\certs\cacerts -Dhost=PC-ACME01 listo'))
    Comprueba 'el texto de partida lleva NUL' ($ancho.Contains([string][char]0))
    $r = Protect-Informe -Texto $ancho
    Comprueba 'no queda ningun NUL' (-not $r.Contains([string][char]0)) $r
    Comprueba 'no queda el usuario' ($r.IndexOf('fulanito', [System.StringComparison]::OrdinalIgnoreCase) -lt 0) $r
    Comprueba 'no queda el equipo' ($r.IndexOf('ACME01', [System.StringComparison]::OrdinalIgnoreCase) -lt 0) $r
    $limpio = Protect-Informe -Texto ([System.Text.Encoding]::UTF8.GetString([System.Text.Encoding]::Unicode.GetBytes('openjdk version 17.0.9 listo')))
    Igual 'un texto sin nada privado se lee bien una vez quitados los NUL' 'openjdk version 17.0.9 listo' $limpio
  }

  'INF-14 se corta despues de filtrar, nunca antes: 160 por linea y 200 la respuesta' = {
    $linea = '[ERROR] ' + ('x' * 125) + ' aviso a juan.perez@acme.example.invalid y a /datos/acme'
    $l = @(Get-PrimerasLineas -Texto ($linea + "`n`notra linea`n") -N 3)
    Igual 'solo dos lineas, sin las vacias' 2 $l.Count
    Comprueba 'cada linea cabe en 160' ($l[0].Length -le 160 -and $l[1].Length -le 160) ($l -join ' | ')
    Comprueba 'no queda ni medio correo' ($l[0].IndexOf('juan', [System.StringComparison]::OrdinalIgnoreCase) -lt 0) $l[0]
    $largo = @(Get-PrimerasLineas -Texto (('palabra ' * 40) + "`n") -N 1)
    Igual 'una sola linea larga queda en 160' 160 $largo[0].Length
    Igual 'una respuesta larga queda en 200' 200 (Get-TextoUnaLinea -Texto ('ab ' * 100) -Max 200).Length
    Igual 'un texto corto no cambia' 'hola mundo' (Get-TextoUnaLinea -Texto "hola`n  mundo" -Max 200)
    $resp = Get-TextoUnaLinea -Texto (('x' * 185) + ' juan.perez@acme.example.invalid y mas') -Max 200
    Comprueba 'cortar despues de filtrar: ni medio correo' ($resp.IndexOf('juan', [System.StringComparison]::OrdinalIgnoreCase) -lt 0) $resp
  }

  'INF-15 las versiones se sacan con el numero y el producto de una lista fija, no se copia la linea' = {
    Igual 'git' 'git 2.47.1' (@(Get-VersionesProducto -Texto 'git version 2.47.1' -Producto 'git'))[0]
    Igual 'git de Windows' 'git 2.45.1' (@(Get-VersionesProducto -Texto 'git version 2.45.1.windows.1' -Producto 'git'))[0]
    Igual 'gh' 'gh 2.91.0' (@(Get-VersionesProducto -Texto "gh version 2.91.0 (2026-01-01)`nhttps://github.com/cli/cli/releases/tag/v2.91.0" -Producto 'gh'))[0]
    Igual 'java nuevo' 'openjdk 17.0.9' (@(Get-VersionesProducto -Texto "openjdk version `"17.0.9`" 2023-10-17`nOpenJDK Runtime Environment (build 17.0.9+9)" -Producto 'java'))[0]
    Igual 'java viejo' 'java 1.8.0_392' (@(Get-VersionesProducto -Texto 'java version "1.8.0_392"' -Producto 'java'))[0]
    Igual 'copilot' 'copilot 1.0.119' (@(Get-VersionesProducto -Texto "GitHub Copilot CLI 1.0.119.`nRun copilot update" -Producto 'copilot'))[0]
    $m = @(Get-VersionesProducto -Texto "Apache Maven 3.9.9 (abc)`nMaven home: /opt/herramientas acme/maven`nJava version: 17.0.9, vendor: Acme, runtime: /usr/lib/jvm/jdk-acme" -Producto 'mvn')
    Igual 'mvn: dos lineas' 'Apache Maven 3.9.9|Java version: 17.0.9' ($m -join '|')
    $con = @(Get-VersionesProducto -Texto ([System.Text.Encoding]::UTF8.GetString([System.Text.Encoding]::Unicode.GetBytes('openjdk version "17.0.9" 2023-10-17'))) -Producto 'java')
    Igual 'con NUL tambien' 'openjdk 17.0.9' $con[0]
    Igual 'un texto sin version no copia nada' 0 @(Get-VersionesProducto -Texto 'Error en PC-ACME01 con el usuario fulanito' -Producto 'git').Count
    Igual 'un producto de otro nombre no vale' 0 @(Get-VersionesProducto -Texto 'acme-git version 2.0.0' -Producto 'git').Count
  }

  'INF-16 las marcas del propio kit pasan el filtro y filtrar dos veces da lo mismo' = {
    $texto = 'Salida <modelo> en <kit> y <trabajo> con %USERPROFILE% y [REDACTED_TOKEN] mas a/b'
    $r = Protect-Informe -Texto $texto -Exactos @{ 'k1' = '<kit>' }
    Igual 'las marcas se quedan y lo raro va a <x>' 'Salida <modelo> en <kit> y <trabajo> con %USERPROFILE% y [REDACTED_TOKEN] mas <x>' $r
    Igual 'idempotente' $r (Protect-Informe -Texto $r)
    $conocidos = Protect-Informe -Texto 'a/b <x> <x> c' -SoloConocidos
    Igual 'con -SoloConocidos no se toca el resto de las palabras' 'a/b <x> <x> c' $conocidos
  }

  'INF-17 una ruta que empieza a mitad de palabra se detecta y se lleva hasta su cierre o hasta el final de la linea' = {
    $us = 'C:\Us' + 'ers\'
    $j = '\\'
    $tabla = @(
      @('detras de =', 'MAVEN_OPTS=-Dmaven.repo.local=D:\repos\nominas banco acme', 'banco'),
      @('en JSON', ('{"cwd":"D:' + $j + 'repos' + $j + 'nominas banco acme' + $j + 'src"}'), 'banco'),
      @('entre comillas invertidas', 'Trabajo en `D:\repos\nominas banco acme\src` ahora', 'banco'),
      @('Windows sin unidad', 'leido \datos\nominas banco acme\x.txt', 'banco'),
      @('Linux detras de dos puntos', 'CLASSPATH=a.jar:/srv/nominas banco acme/lib', 'banco'),
      @('una carpeta que acaba en punto', 'en D:\Clientes\Acme Corp. Banco Nominas\pom.xml', 'Banco'),
      @('file:///', 'abre file:///D:/repos/nominas banco acme/x', 'banco'),
      @('entre < >', 'ver <D:\repos\nominas banco acme> ya', 'banco'),
      @('perfil en JSON con tres palabras', ('{"p":"' + $us.Replace('\', $j) + 'otro' + $j + 'Banco Acme Nominas' + $j + 'x"}'), 'Acme'),
      @('variables de entorno', 'JAVA_HOME=/usr/lib/jvm/jdk-17 MAVEN_USER=fulanito77', 'fulanito77'),
      @('relativa con espacios', 'en ..\..\nominas acme\src', 'acme'),
      @('URL local', 'GET http://localhost:8081/repository/acme nominas/x', 'nominas')
    )
    foreach ($fila in $tabla) {
      $r = Protect-Informe -Texto $fila[1] -Exactos @{} -Nombres @()
      Comprueba ($fila[0] + ': no queda ' + $fila[2]) ($r.IndexOf($fila[2], [System.StringComparison]::OrdinalIgnoreCase) -lt 0) ($fila[1] + '  ->  ' + $r)
    }
    Igual 'detras de la comilla de cierre sigue el texto' 'Trabajo en <x> ahora' (Protect-Informe -Texto $tabla[2][1])
    Igual 'detras del > de cierre sigue el texto' 'ver <x> ya' (Protect-Informe -Texto $tabla[7][1])
    Igual 'entre parentesis acaba en el parentesis' '[ERROR] no POM in this directory <x>. Please verify the directory.' (Protect-Informe -Texto ('[ERROR] no POM in this directory (' + $us + 'x\proyecto acme). Please verify the directory.'))
    Igual 'sin cierre, hasta el final de la linea, y la linea siguiente sigue' ("Error: main class <x>`nsegunda linea") (Protect-Informe -Texto "Error: main class /opt/x/y because the file is missing`nsegunda linea")
  }

  'INF-18 una IP de cuatro tramos numericos va a <x>, tambien con ceros delante; 127.0.0.1 se queda' = {
    Igual 'con ceros delante' 'proxy <x> rechazado' (Protect-Informe -Texto 'proxy 010.020.030.040 rechazado')
    Igual 'cuatro tramos sin ceros' 'proxy <x> rechazado' (Protect-Informe -Texto 'proxy 203.0.113.40 rechazado')
    Igual 'cuatro tramos que no son una IP valida' 'host <x> fuera' (Protect-Informe -Texto 'host 999.1.2.3 fuera')
    Igual 'la de la propia maquina' 'local 127.0.0.1 puerto 8080' (Protect-Informe -Texto 'local 127.0.0.1 puerto 8080')
    Igual 'una version de tres tramos sigue' 'git 2.47.1' (Protect-Informe -Texto 'git 2.47.1')
  }

  'INF-19 el Detalle de Copilot cortado a 300 pierde su ultima palabra antes de filtrar' = {
    $cortado = (('a/b ' * 73) + 'fulanito77@acme.example.invalid').Substring(0, 300)
    Comprueba 'el texto de partida acaba en medio id' ($cortado.EndsWith(' fulanito')) $cortado
    $d = Get-DetalleCopilot -Texto $cortado
    Comprueba 'no queda medio id' ($d.IndexOf('fulanito', [System.StringComparison]::OrdinalIgnoreCase) -lt 0) $d
    Igual 'uno corto conserva su ultima palabra' 'Error: quota exceeded' (Get-DetalleCopilot -Texto 'Error: quota exceeded')
    Igual 'solo la primera linea que no esta vacia' 'Error: sin cuota' (Get-DetalleCopilot -Texto "`nError: sin cuota`nsegunda")
    Comprueba 'cabe en 160' ((Get-DetalleCopilot -Texto ('palabra ' * 60)).Length -le 160)
  }

  'INF-20 las palabras que escribe el kit pasan el filtro: opciones con guiones, estados con guion bajo y la version de Java 8' = {
    foreach ($t in @('--max-ai-credits esta', '-p esta', 'RESULTADO: PARADA_SEGURIDAD', 'el build dio FALLO_BUILD', 'java 1.8.0_392', 'mvn -B test -o')) {
      Igual ('sin cambios: ' + $t) $t (Protect-Informe -Texto $t)
    }
    Igual 'una palabra con cifras sigue sin pasar' 'host <x>' (Protect-Informe -Texto 'host SRV_ACME01')
  }

  'INF-21 una barra al principio de una palabra o detras de un signo empieza una ruta, aunque su primera carpeta lleve blancos' = {
    $j = '\\'
    $tabla = @(
      @('Linux tras un blanco', 'leido /Nominas Banco Acme/pom.xml ya'),
      @('Windows sin unidad tras un blanco', 'leido \Nominas Banco Acme\pom.xml ya'),
      @('en negrita', 'El repo esta en **D:\Nominas Banco Acme\juguete** ahora'),
      @('en negrita sin unidad', 'en **/srv/Nominas Banco Acme/x**'),
      @('UNC en negrita', 'en **\\srv01\Nominas Banco Acme\x**'),
      @('en cursiva', 'carpeta _D:\Nominas Banco Acme_ creada'),
      @('celda de tabla', '|D:\Nominas Banco Acme\x|'),
      @('celda de tabla con blancos', '| ruta | /Nominas Banco Acme/x |'),
      @('detras de =', 'dir=/Nominas Banco Acme/x'),
      @('detras de dos puntos', 'dir:\Nominas Banco Acme\x'),
      @('detras de <', 'ver </Nominas Banco Acme/x ya'),
      @('detras de (', 'fallo (\Nominas Banco Acme\x'),
      @('detras de [', 'fallo [/Nominas Banco Acme/x'),
      @('detras de comillas', ('cwd "' + $j + 'Nominas Banco Acme' + $j + 'x')),
      @('detras de un parentesis de cierre', 'fallo)D:\Nominas Banco Acme\x'),
      @('detras de una arroba', 'mvn -f@D:\Nominas Banco Acme\pom.xml'),
      @('file:/ de Java', 'jar file:/D:/Nominas Banco Acme/x.jar no esta')
    )
    foreach ($fila in $tabla) {
      $r = Protect-Informe -Texto $fila[1] -Exactos @{} -Nombres @()
      Comprueba ($fila[0] + ': no queda nada de la ruta') ($r -notmatch '(?i)nominas|banco|acme|srv01|juguete') ($fila[1] + '  ->  ' + $r)
    }
    Igual 'la celda de tabla se va hasta el final de la linea' '<x>' (Protect-Informe -Texto '|D:\Nominas Banco Acme\x|')
    Igual 'y/o y 1/2 no empiezan una ruta: no se llevan el resto de la linea' 'pasa <x> falla en <x> casos' (Protect-Informe -Texto 'pasa y/o falla en 1/2 casos')
    Igual 'entre comillas sigue acabando en su cierre' 'Dijo <x> y nada mas' (Protect-Informe -Texto 'Dijo "/Nominas Banco Acme/x" y nada mas')
  }
}

Invoke-Banco $casos 'probar-lib-informe.ps1'
