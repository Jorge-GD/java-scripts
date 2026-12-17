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
    foreach ($marca in @('<kit>', '%USERPROFILE%', '<modelo>', '<ruta>', '<remoto>', '<url>', '<host>', '<redactado>')) {
      Comprueba ('sale la marca ' + $marca) ($r.Contains($marca)) $r
    }
    Comprueba 'el nombre del fichero del kit se conserva' ($r.Contains('<kit>\lib\comun.ps1')) $r
    Comprueba 'el pom.xml del perfil se conserva' ($r.Contains('pom.xml')) $r
  }

  'INF-02 deja las versiones, los nombres de fichero y 127.0.0.1' = {
    $texto = (@('gh version 2.91.0 (2026-01-01)', 'Copilot 1.0.119', 'Apache Maven 3.9.9', 'pom.xml', 'TEST-a.B.xml',
        'src/main/java/com/ejemplo/Calculadora.java', 'servidor local 127.0.0.1 puerto 8080',
        'Tests run: 3, Failures: 1, Errors: 0, Skipped: 0', 'copilot --reasoning-effort=high --model=<modelo>') -join "`n")
    $r = Protect-Informe -Texto $texto -Exactos @{} -Nombres @()
    Igual 'el texto no cambia' $texto $r
    foreach ($debe in @('2.91.0', '1.0.119', 'pom.xml', 'TEST-a.B.xml', '127.0.0.1')) { Comprueba ('sigue ' + $debe) ($r.Contains($debe)) $r }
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

  'INF-05 una ruta absoluta de Linux pasa a <ruta> y una relativa se queda' = {
    $r = Protect-Informe -Texto 'Maven en /usr/local/maven/bin/mvn y el fichero src/main/java/a/B.java'
    Comprueba 'la ruta absoluta se va' (-not $r.Contains('/usr/local')) $r
    Comprueba 'sale <ruta>' ($r.Contains('<ruta>')) $r
    Comprueba 'la relativa se queda' ($r.Contains('src/main/java/a/B.java')) $r
  }

  'INF-06 las marcas conocidas ganan a las formas: la ruta del kit sale como <kit> y no como <ruta>' = {
    $kit = 'D:\herramientas\kit-java'
    $r = Protect-Informe -Texto ('Carpeta: ' + $kit + '\.trabajo\arreglar\20260101-101010 y ' + $kit.Replace('\', '/') + '/lib') -Exactos @{ $kit = '<kit>' }
    Igual 'las dos formas de la ruta' 'Carpeta: <kit>\.trabajo\arreglar\20260101-101010 y <kit>/lib' $r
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
}

Invoke-Banco $casos 'probar-lib-informe.ps1'
