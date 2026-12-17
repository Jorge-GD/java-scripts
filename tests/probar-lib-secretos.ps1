# probar-lib-secretos.ps1 - Pruebas de lib/secretos.ps1 (contrato 5.3): el filtro de secretos. Solo ASCII.
# Todos los secretos de este banco son inventados.
param([string]$Dir = '', [string]$Solo = '', [switch]$Conservar)
. (Join-Path $PSScriptRoot 'comun-pruebas.ps1')

# Un ejemplo inventado de cada tipo: { Tipo; Texto; Secreto }. Secreto es lo que no puede quedar en el texto filtrado.
function Get-Ejemplos {
  $pem = "-----BEGIN RSA PRIVATE KEY-----`nMIIBOgIBAAJBAKj34GkxFhD90vcNLYLInFEX6Ppy1tPf9Cnzj4p4WGeKLs1Pt8Qu`nKUpRKfFLfRYC9AIKjbJTWit+CqvjWYzvQwECAwEAAQ==`n-----END RSA PRIVATE KEY-----"
  return @(
    @{ Tipo = 'JWT'; Texto = 'sesion eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiJwcnVlYmEifQ.c2lnbmF0dXJhcHJ1ZWJh fin'; Secreto = 'c2lnbmF0dXJhcHJ1ZWJh' },
    @{ Tipo = 'AUTHORIZATION'; Texto = "GET /x HTTP/1.1`nAuthorization: Digest usuario-de-prueba-0123`nHost: example.invalid"; Secreto = 'usuario-de-prueba-0123' },
    @{ Tipo = 'AUTHORIZATION'; Texto = "Proxy-Authorization: ZmFrZXByb3h5Y3JlZA`nfin"; Secreto = 'ZmFrZXByb3h5Y3JlZA' },
    @{ Tipo = 'BEARER'; Texto = 'cabecera Bearer abcdefgh12345678xyz y mas'; Secreto = 'abcdefgh12345678xyz' },
    @{ Tipo = 'BASIC'; Texto = 'cabecera Basic dXNlcjpwYXNzd29yZA== y mas'; Secreto = 'dXNlcjpwYXNzd29yZA' },
    @{ Tipo = 'GITHUB_PAT'; Texto = 'valor github_pat_11ABCDEFG0abcdefghijkl_mnopqrstuvwxyz0123 fin'; Secreto = 'github_pat_11ABCDEFG0' },
    @{ Tipo = 'GITHUB'; Texto = 'valor ghp_abcdefghijklmnopqrstuvwxyz0123456789 fin'; Secreto = 'ghp_abcdefghijklmnopqrstuvwxyz' },
    @{ Tipo = 'SK'; Texto = 'valor sk-abcdefghijklmnopqrstuvwxyz0123 fin'; Secreto = 'sk-abcdefghijklmnopqrstuvwxyz' },
    @{ Tipo = 'GOOGLE'; Texto = 'valor AIzaSyA1b2C3d4E5f6G7h8I9j0K1l2M3n4O5p6Q fin'; Secreto = 'AIzaSyA1b2C3d4E5f6G7h8I9j0K1l2M3n4O5p6Q' },
    @{ Tipo = 'GROQ'; Texto = 'valor gsk_abcdefghijklmnopqrstuvwx fin'; Secreto = 'gsk_abcdefghijklmnopqrstuvwx' },
    @{ Tipo = 'XAI'; Texto = 'valor xai-abcdefghijklmnopqrstuvwx fin'; Secreto = 'xai-abcdefghijklmnopqrstuvwx' },
    @{ Tipo = 'URL'; Texto = 'conecta a https://usuario:claveSecreta99@servidor.example.invalid/ruta ya'; Secreto = 'claveSecreta99' },
    @{ Tipo = 'PASSWORD'; Texto = 'db.password=SuperClave123 listo'; Secreto = 'SuperClave123' },
    @{ Tipo = 'PASSWORD'; Texto = 'passwd: otraClave4567'; Secreto = 'otraClave4567' },
    @{ Tipo = 'PASSWORD'; Texto = 'pwd = "clave con espacios"'; Secreto = 'clave con espacios' },
    @{ Tipo = 'TOKEN'; Texto = 'auth.token=abcdef1234567890xyz'; Secreto = 'abcdef1234567890xyz' },
    @{ Tipo = 'SECRET'; Texto = 'app.secret: "valorSecretoLargo123"'; Secreto = 'valorSecretoLargo123' },
    @{ Tipo = 'API_KEY'; Texto = 'api_key=ABCDEF0123456789ZZ'; Secreto = 'ABCDEF0123456789ZZ' },
    @{ Tipo = 'ACCESS_KEY'; Texto = 'access_key=abcdef0123456789AA'; Secreto = 'abcdef0123456789AA' },
    @{ Tipo = 'CLIENT_SECRET'; Texto = 'client_secret=abc123def456ghi789'; Secreto = 'abc123def456ghi789' },
    @{ Tipo = 'AWS_KEY'; Texto = 'clave AKIAIOSFODNN7EXAMPLE fin'; Secreto = 'AKIAIOSFODNN7EXAMPLE' },
    @{ Tipo = 'AWS_KEY'; Texto = 'aws_secret_access_key = abcdEFGH0123ijklMNOP4567'; Secreto = 'abcdEFGH0123ijklMNOP4567' },
    @{ Tipo = 'PRIVATE_KEY'; Texto = ('antes' + "`n" + $pem + "`n" + 'despues'); Secreto = 'MIIBOgIBAAJBAKj34GkxFhD90vcNLYLInFEX6Ppy1tPf9Cnzj4p4WGeKLs1Pt8Qu' },
    @{ Tipo = 'PRIVATE_IP'; Texto = 'servidor en 192.168.1.25 arriba'; Secreto = '192.168.1.25' },
    @{ Tipo = 'PRIVATE_IP'; Texto = 'servidor en 10.0.0.7 arriba'; Secreto = '10.0.0.7' },
    @{ Tipo = 'PRIVATE_IP'; Texto = 'servidor en 172.16.5.9 arriba'; Secreto = '172.16.5.9' }
  )
}

$casos = [ordered]@{
  'SEC-01 una tabla con un ejemplo inventado de cada tipo: todos salen como REDACTED' = {
    foreach ($e in @(Get-Ejemplos)) {
      $r = Protect-Secretos -Texto $e.Texto
      $marca = '[REDACTED_' + $e.Tipo + ']'
      Comprueba ($e.Tipo + ': sale ' + $marca) ($r.Texto.Contains($marca)) $r.Texto
      Comprueba ($e.Tipo + ': el secreto ya no esta') (-not $r.Texto.Contains($e.Secreto)) $r.Texto
      Comprueba ($e.Tipo + ': Cuenta es 1 o mas') ($r.Cuenta -ge 1) "$($r.Cuenta)"
      $tipos = @(Find-Secretos -Texto $e.Texto)
      Comprueba ($e.Tipo + ': Find-Secretos lo encuentra') ($tipos -contains $e.Tipo) ($tipos -join ',')
    }
    Igual 'un texto limpio no cuenta nada' 0 (Protect-Secretos -Texto 'nada que ocultar aqui').Cuenta
    Igual 'un texto vacio da vacio' '' (Protect-Secretos -Texto '').Texto
    Igual 'Find-Secretos de un texto limpio' 0 @(Find-Secretos -Texto 'nada que ocultar aqui').Count
  }

  'SEC-02 no toca resultados de tests, anotaciones, llamadas ni un SHA de git' = {
    $limpios = @(
      '[INFO] Tests run: 3, Failures: 1, Errors: 0, Skipped: 0',
      '@Value("${db.password}")',
      'String cifrada = passwordEncoder.encode(x);',
      'commit 3f786850e387550fdab836ed7e6dc881de23001b',
      'Basic information about the build',
      '[ERROR] Failed to execute goal org.apache.maven.plugins:maven-surefire-plugin:3.2.5:test',
      'private String token;',
      'if (password == null) { return; }',
      'https://repo.example.invalid/maven2/org/ejemplo/lib/1.0/lib-1.0.pom',
      'version 10.0.0.7.RELEASE del parent'
    )
    foreach ($l in $limpios) {
      $r = Protect-Secretos -Texto $l
      Comprueba ('no cambia: ' + $l) ($r.Texto -ceq $l) $r.Texto
      Igual ('Cuenta 0: ' + $l) 0 $r.Cuenta
    }
  }

  'SEC-03 filtrar dos veces da lo mismo que filtrar una' = {
    $todo = (@(Get-Ejemplos | ForEach-Object { $_.Texto }) -join "`n")
    $uno = Protect-Secretos -Texto $todo
    $dos = Protect-Secretos -Texto $uno.Texto
    Comprueba 'el texto es el mismo' ($dos.Texto -ceq $uno.Texto) 'el segundo filtrado cambio algo'
    Igual 'la segunda vez no cuenta nada' 0 $dos.Cuenta
    Comprueba 'la primera si cuenta' ($uno.Cuenta -ge 20) "$($uno.Cuenta)"
    Igual 'Find-Secretos no encuentra nada en lo ya filtrado' 0 @(Find-Secretos -Texto $uno.Texto).Count
  }

  'SEC-04 un log de Maven de 5 MB con 3 secretos termina en menos de 5 s' = {
    $bloque = New-Object System.Text.StringBuilder
    for ($i = 0; $i -lt 40; $i++) {
      [void]$bloque.Append("[INFO] Downloading from central: https://repo.example.invalid/maven2/org/ejemplo/lib$i/1.0/lib$i-1.0.pom`n")
      [void]$bloque.Append("[INFO] --- maven-surefire-plugin:3.2.5:test (default-test) @ juguete ---`n")
      [void]$bloque.Append("[DEBUG] passwordEncoder bean creado; tokenizer listo; secretaria del job $i`n")
      [void]$bloque.Append("[INFO] Tests run: 3, Failures: 0, Errors: 0, Skipped: 0, Time elapsed: 0.01 s`n")
    }
    $unBloque = $bloque.ToString()
    $sb = New-Object System.Text.StringBuilder
    $n = [int](5MB / $unBloque.Length)
    $mitad = [int]($n / 2)
    for ($i = 0; $i -lt $n; $i++) {
      [void]$sb.Append($unBloque)
      if ($i -eq 10) { [void]$sb.Append("[DEBUG] db.password=ClaveInventada12345 cargada`n") }
      if ($i -eq $mitad) { [void]$sb.Append("[DEBUG] cabecera Bearer abcdefgh12345678xyz enviada`n") }
      if ($i -eq ($n - 10)) { [void]$sb.Append("[DEBUG] nodo en 192.168.10.20 listo`n") }
    }
    $texto = $sb.ToString()
    Comprueba 'el texto mide al menos 5 MB' ($texto.Length -ge 5MB) "$($texto.Length)"
    $reloj = [System.Diagnostics.Stopwatch]::StartNew()
    $r = Protect-Secretos -Texto $texto
    $reloj.Stop()
    Igual 'Cuenta es 3' 3 $r.Cuenta
    Comprueba 'tarda menos de 5 s' ($reloj.Elapsed.TotalSeconds -lt 5) ([string]$reloj.Elapsed.TotalSeconds)
    Comprueba 'los 3 secretos salieron' ((-not $r.Texto.Contains('ClaveInventada12345')) -and (-not $r.Texto.Contains('abcdefgh12345678xyz')) -and (-not $r.Texto.Contains('192.168.10.20'))) 'queda algun secreto'
  }

  'SEC-05 la clave privada se quita en tiempo lineal: miles de BEGIN sin END no cuelgan' = {
    $falsa = 'MIIBOgIBAAJBAKj34GkxFhD90vcNLYLInFEX6Ppy1tPf9Cnzj4p4WGeKLs1Pt8Qu'
    foreach ($etiqueta in @('PRIVATE KEY', 'RSA PRIVATE KEY', 'EC PRIVATE KEY', 'ENCRYPTED PRIVATE KEY', 'OPENSSH PRIVATE KEY')) {
      $texto = 'antes' + "`n" + '-----BEGIN ' + $etiqueta + '-----' + "`n" + $falsa + "`n" + '-----END ' + $etiqueta + '-----' + "`n" + 'despues'
      $r = Protect-Secretos -Texto $texto
      Igual ($etiqueta + ': el texto') ('antes' + "`n" + '[REDACTED_PRIVATE_KEY]' + "`n" + 'despues') $r.Texto
      Igual ($etiqueta + ': el tipo') 'PRIVATE_KEY' (@($r.Tipos) -join ',')
      Igual ($etiqueta + ': la cuenta') 1 $r.Cuenta
    }
    $publica = "-----BEGIN PUBLIC KEY-----`n" + $falsa + "`n-----END PUBLIC KEY-----"
    Igual 'una clave publica no se toca' $publica (Protect-Secretos -Texto $publica).Texto
    $sinFin = "antes`n-----BEGIN PRIVATE KEY-----`n" + $falsa + "`nsin fin"
    Igual 'un BEGIN sin END no se toca' $sinFin (Protect-Secretos -Texto $sinFin).Texto
    $dos = "uno`n-----BEGIN PRIVATE KEY-----`na`n-----END PRIVATE KEY-----`nmedio`n-----BEGIN RSA PRIVATE KEY-----`nb`n-----END RSA PRIVATE KEY-----`nfin"
    $rd = Protect-Secretos -Texto $dos
    Igual 'dos claves, con el texto del medio' "uno`n[REDACTED_PRIVATE_KEY]`nmedio`n[REDACTED_PRIVATE_KEY]`nfin" $rd.Texto
    Igual 'cuenta dos' 2 $rd.Cuenta
    $anidado = "x`n-----BEGIN PRIVATE KEY-----`na`n-----BEGIN PRIVATE KEY-----`nb`n-----END PRIVATE KEY-----`ny"
    Igual 'un BEGIN dentro de otro: una sola, hasta el primer END' "x`n[REDACTED_PRIVATE_KEY]`ny" (Protect-Secretos -Texto $anidado).Texto
    $otroFin = "-----BEGIN PRIVATE KEY-----`na`n-----END CERTIFICATE-----`nb`n-----END PRIVATE KEY-----"
    Igual 'un END de otra cosa no cierra la clave' '[REDACTED_PRIVATE_KEY]' (Protect-Secretos -Texto $otroFin).Texto
    # Cinco megas con miles de BEGIN y ningun END: tiene que ser rapido.
    $bloque = '-----BEGIN PRIVATE KEY-----' + "`n" + ('x' * 1000) + "`n"
    $enorme = $bloque * 5000
    Comprueba 'el texto pasa de 5 MB' ($enorme.Length -gt 5000000) "$($enorme.Length)"
    $reloj = [System.Diagnostics.Stopwatch]::StartNew()
    $re = Protect-Secretos -Texto $enorme
    $reloj.Stop()
    Comprueba 'tarda menos de 5 s' ($reloj.Elapsed.TotalSeconds -lt 5) ([string]$reloj.Elapsed.TotalSeconds)
    Igual 'y no cambia nada: ningun END' $enorme.Length $re.Texto.Length
    # Y con un END al final, una sola clave que se lo traga todo.
    $conFin = $enorme + '-----END PRIVATE KEY-----'
    $reloj2 = [System.Diagnostics.Stopwatch]::StartNew()
    $rf = Protect-Secretos -Texto $conFin
    $reloj2.Stop()
    Igual 'con un END al final, todo queda en una sola' '[REDACTED_PRIVATE_KEY]' $rf.Texto
    Comprueba 'tarda menos de 5 s' ($reloj2.Elapsed.TotalSeconds -lt 5) ([string]$reloj2.Elapsed.TotalSeconds)
  }

  'SEC-06 la clave privada en tiempo lineal tambien con miles de BEGIN y END cruzados o sin etiqueta (5 MB, menos de 5 s)' = {
    # Cada BEGIN de clave privada lleva detras un END de otro tipo, o un END sin etiqueta: ninguno cierra la clave.
    $cruzado = "-----BEGIN RSA PRIVATE KEY-----`nMIIabc`n-----END CERTIFICATE-----`n-----BEGIN PRIVATE KEY"
    $sinEtiqueta = "-----BEGIN PRIVATE KEY-----`n-----END "
    foreach ($par in @(@('END de otro tipo', $cruzado), @('END sin etiqueta', $sinEtiqueta))) {
      $sb = New-Object System.Text.StringBuilder
      while ($sb.Length -lt 5MB) { [void]$sb.Append($par[1]) }
      $texto = $sb.ToString()
      $reloj = [System.Diagnostics.Stopwatch]::StartNew()
      $r = Protect-ClavesPrivadas -Texto $texto
      $reloj.Stop()
      Comprueba ($par[0] + ': tarda menos de 5 s') ($reloj.Elapsed.TotalSeconds -lt 5) ([string]$reloj.Elapsed.TotalSeconds)
      Igual ($par[0] + ': no cierra ninguna clave') 0 $r.Cuenta
      Igual ($par[0] + ': el texto no cambia') $texto.Length $r.Texto.Length
    }
    # Con un END bueno al final, todo desde el primer BEGIN es una sola clave.
    $sb = New-Object System.Text.StringBuilder
    while ($sb.Length -lt 5MB) { [void]$sb.Append($cruzado) }
    [void]$sb.Append("-----`n-----END PRIVATE KEY-----`nfin")
    $reloj = [System.Diagnostics.Stopwatch]::StartNew()
    $r = Protect-ClavesPrivadas -Texto $sb.ToString()
    $reloj.Stop()
    Comprueba 'con un END al final: tarda menos de 5 s' ($reloj.Elapsed.TotalSeconds -lt 5) ([string]$reloj.Elapsed.TotalSeconds)
    Igual 'con un END al final: una sola clave' "[REDACTED_PRIVATE_KEY]`nfin" $r.Texto
    # Un END de clave privada antes de cualquier BEGIN no abre nada.
    $suelto = "-----END PRIVATE KEY-----`nx`n-----BEGIN PRIVATE KEY-----`ny`n-----END PRIVATE KEY-----`nz"
    Igual 'un END suelto delante no cuenta' "-----END PRIVATE KEY-----`nx`n[REDACTED_PRIVATE_KEY]`nz" (Protect-ClavesPrivadas -Texto $suelto).Texto
  }
}

Invoke-Banco $casos 'probar-lib-secretos.ps1'
