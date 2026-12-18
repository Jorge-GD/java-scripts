# probar-lib-base.ps1 - Pruebas de la base: lib/salida, config, proceso, git, arbol, maven, surefire, firma y juguete (5.1)
# y de tests/probar-todo.ps1 (6.3). Solo ASCII.
param([string]$Dir = '', [string]$Solo = '', [switch]$Conservar)
. (Join-Path $PSScriptRoot 'comun-pruebas.ps1')

# ============================== AYUDAS DE ESTE BANCO ==============================
# Corre un bloque y devuelve el error que lanza, o $null.
function Captura([scriptblock]$Bloque) {
  try { [void](Invoke-Command -ScriptBlock $Bloque); return $null }
  catch { return $_ }
}

# El codigo del kit con el que acaba un bloque, o 'sin-error'.
function Codigo-De([scriptblock]$Bloque) {
  $e = Captura $Bloque
  if ($null -eq $e) { return 'sin-error' }
  return (Get-CodigoKit $e)
}

function Git-J($Esc, [string]$Repo, [string[]]$A) { return Invoke-GitJuguete -Repo $Repo -Raiz $Esc.Raiz -Argumentos $A }

# Escribe un fichero y lo comitea en el juguete.
function Commit-J($Esc, [string]$Repo, [string]$Rel, [string]$Texto, [string]$Mensaje = 'cambio') {
  Escribe $Repo $Rel $Texto
  [void](Git-J $Esc $Repo @('add', '--', $Rel))
  [void](Git-J $Esc $Repo @('commit', '-q', '-m', $Mensaje))
}

# Un programa de mentira escrito por la prueba, dentro del escenario.
function Nuevo-Falso($Esc, [string]$Nombre, [string[]]$Lineas) {
  $ruta = Join-Ruta $Esc.Raiz ('falsos/' + $Nombre + '.ps1')
  Write-TextoUtf8 -Ruta $ruta -Texto (($Lineas -join "`n") + "`n")
  return $ruta
}

# Pone los permisos de un fichero o de una carpeta con chmod (solo fuera de Windows).
function Pon-Permisos([string]$Modo, [string]$Ruta) { [void](Invoke-Proceso -Exe 'chmod' -Argumentos @($Modo, $Ruta) -Dir '' -Segundos 30) }

# Pone y quita variables de entorno de un bloque: guarda las que se tocan y las deja como estaban.
function Con-Entorno([hashtable]$Valores, [scriptblock]$Bloque) {
  $antes = @{}
  foreach ($k in $Valores.Keys) { $antes[$k] = [System.Environment]::GetEnvironmentVariable($k) }
  try {
    foreach ($k in $Valores.Keys) { [System.Environment]::SetEnvironmentVariable($k, $Valores[$k]) }
    Invoke-Command -ScriptBlock $Bloque
  }
  finally {
    foreach ($k in $Valores.Keys) { [System.Environment]::SetEnvironmentVariable($k, $antes[$k]) }
  }
}

function Get-Lineas([string]$Texto) { return @(($Texto -split "`r?`n") | Where-Object { $_ -ne '' }) }

function Get-Sha256([string]$Ruta) { return (Get-FileHash -LiteralPath $Ruta -Algorithm SHA256).Hash.ToLowerInvariant() }

# Un informe de Surefire con los casos de $Casos (hashtables n, e (pasa|falla|error|saltado), m, t).
function Get-XmlSurefire([string]$Clase, $Casos) {
  $cuerpo = ''
  foreach ($c in $Casos) {
    $abre = '  <testcase name="' + $c.n + '" classname="' + $Clase + '" time="0.01"'
    if ($c.e -eq 'pasa') { $cuerpo += $abre + "/>`n"; continue }
    $msg = [System.Security.SecurityElement]::Escape([string]$c.m)
    if ($c.e -eq 'saltado') { $cuerpo += $abre + "><skipped/></testcase>`n"; continue }
    $etiqueta = 'failure'
    if ($c.e -eq 'error') { $etiqueta = 'error' }
    $cuerpo += $abre + '><' + $etiqueta + ' message="' + $msg + '" type="x.Fallo"><![CDATA[' + $c.t + "]]></$etiqueta></testcase>`n"
  }
  return ('<?xml version="1.0" encoding="UTF-8"?>' + "`n" + '<testsuite name="' + $Clase + '" tests="' + @($Casos).Count + '">' + "`n" + $cuerpo + "</testsuite>`n")
}

function Nuevo-KitTodo($Esc, [string[]]$Bancos) {
  $tests = Join-Path $Esc.Kit 'tests'
  foreach ($f in @(Get-ChildItem -LiteralPath $tests -Filter 'probar-*.ps1')) {
    if ($f.Name -ne 'probar-todo.ps1') { Remove-Item -LiteralPath $f.FullName }
  }
  foreach ($b in $Bancos) {
    Copy-Item -LiteralPath (Join-Ruta $tests ('datos/todo/' + $b + '.ps1')) -Destination (Join-Path $tests ('probar-' + $b + '.ps1'))
  }
  return (Join-Path $tests 'probar-todo.ps1')
}

$falsoDormido = Join-Ruta $PSScriptRoot 'falsos/dormido.ps1'
$informeVerde = Get-XmlSurefire 'com.ejemplo.CalculadoraTest' @(@{ n = 'sumaDosNumeros'; e = 'pasa' })

# ================================== CASOS ==================================
$casos = [ordered]@{
  'SAL-01 codigos del kit y numeros en cualquier cultura' = {
    $e2 = Captura { New-ErrorKit -Codigo 2 -Mensaje 'uso malo' }
    Igual 'New-ErrorKit 2 llega como 2' 2 (Get-CodigoKit $e2)
    Comprueba 'el mensaje se conserva' ($e2.Exception.Message -eq 'uso malo') $e2.Exception.Message
    $e9 = Captura { throw 'una cosa cualquiera' }
    Igual 'una excepcion cualquiera llega como 9' 9 (Get-CodigoKit $e9)
    Igual 'sin error llega como 9' 9 (Get-CodigoKit $null)
    $hilo = [System.Threading.Thread]::CurrentThread
    $antes = $hilo.CurrentCulture
    try {
      $rara = [System.Globalization.CultureInfo]::InvariantCulture.Clone()
      $rara.NumberFormat.NumberDecimalSeparator = ','
      $rara.NumberFormat.NumberGroupSeparator = '.'
      $hilo.CurrentCulture = $rara
      Igual 'Format-Num 1234.5 con coma decimal' '1234.5' (Format-Num 1234.5)
      Igual 'Format-Num recorta a 3 decimales' '0.123' (Format-Num 0.12345)
      Igual 'Format-Num de un entero' '3' (Format-Num 3)
      Comprueba 'la cultura de la prueba si usa la coma' ((1.5).ToString() -eq '1,5') (1.5).ToString()
    }
    finally { $hilo.CurrentCulture = $antes }
  }

  'CFG-01 el parametro gana al fichero y el fichero al valor por defecto' = {
    $esc = Nuevo-Escenario -Config @{ Modelo = 'modelo-prueba'; TopeCreditos = 7; MinutosMaven = 5 }
    Escribe $esc.Raiz 'solo.psd1' "@{ MinutosMaven = 5 }"
    $cfg = Get-ConfigKit -Ruta (Join-Ruta $esc.Raiz 'solo.psd1')
    Igual 'el fichero gana al defecto' 5 $cfg.MinutosMaven
    Igual 'el defecto vale donde el fichero calla' 20 $cfg.MinutosCopilot
    Igual 'defecto de FlagEsfuerzo' '--reasoning-effort' $cfg.FlagEsfuerzo
    $sin = Get-ConfigKit -Ruta (Join-Ruta $esc.Raiz 'no-existe.psd1')
    Igual 'sin fichero, todo por defecto' 30 $sin.MinutosMaven
    Igual 'sin fichero, el modelo esta vacio' '' $sin.Modelo
    $esperada = Join-Ruta $script:KitRaiz '.trabajo'
    Igual 'DirTrabajo vacio es <kit>/.trabajo' $esperada (Get-ConfigKit -Ruta (Join-Ruta $esc.Raiz 'no-existe.psd1')).DirTrabajo
    $env:JSKIT_CONFIG = $esc.Config
    $viaEntorno = Get-ConfigKit
    Igual 'JSKIT_CONFIG apunta al fichero' 7 $viaEntorno.TopeCreditos
    Igual 'el parametro gana al fichero: modelo' 'otro-modelo' (Resolve-Modelo -Valor 'otro-modelo' -Config $viaEntorno)
    Igual 'sin parametro, el fichero: modelo' 'modelo-prueba' (Resolve-Modelo -Valor '' -Config $viaEntorno)
    Igual 'el parametro gana al fichero: tope' 3 (Resolve-Tope -Valor 3 -Config $viaEntorno)
    Igual 'sin parametro, el fichero: tope' 7 (Resolve-Tope -Valor $null -Config $viaEntorno)
    # Las plantillas que se suben dan justo los valores por defecto y ningun aviso.
    $todo = @(Get-ConfigKit -Ruta (Join-Ruta $script:KitRaiz 'config.ejemplo.psd1') 6>&1)
    $plantilla = @($todo | Where-Object { $_ -is [hashtable] })[0]
    Igual 'la plantilla del kit no da avisos' 0 @($todo | Where-Object { $_ -is [System.Management.Automation.InformationRecord] }).Count
    # La unica excepcion es TopePorLlamada: la plantilla recomienda 3 y el defecto es 0 (lo mira CFG-10).
    foreach ($k in $sin.Keys) {
      if ($k -ceq 'TopePorLlamada') { continue }
      Igual ('la plantilla del kit deja el defecto de ' + $k) (ConvertTo-Psd1Valor $sin[$k]) (ConvertTo-Psd1Valor $plantilla[$k])
    }
    $repo = Nuevo-Juguete $esc
    $defRepo = Get-ConfigRepo -Repo $repo
    Copy-Item -LiteralPath (Join-Ruta $script:KitRaiz 'config-repo.ejemplo.psd1') -Destination (Join-Ruta (Get-GitComun -Repo $repo) 'info/java-scripts.psd1')
    $todoRepo = @(Get-ConfigRepo -Repo $repo 6>&1)
    $plantillaRepo = @($todoRepo | Where-Object { $_ -is [hashtable] })[0]
    Igual 'la plantilla del repo no da avisos' 0 @($todoRepo | Where-Object { $_ -is [System.Management.Automation.InformationRecord] }).Count
    foreach ($k in $defRepo.Keys) { Igual ('la plantilla del repo deja el defecto de ' + $k) (ConvertTo-Psd1Valor $defRepo[$k]) (ConvertTo-Psd1Valor $plantillaRepo[$k]) }
  }

  'CFG-02 modelo auto, vacio o con espacios da 2 antes de lanzar nada' = {
    $esc = Nuevo-Escenario
    $cfg = Get-ConfigKit
    foreach ($m in @('auto', 'AUTO ', 'Auto', ' ', 'dos palabras', '-empieza-mal', 'con"comilla')) {
      Igual ("Resolve-Modelo '$m' da 2") 2 (Codigo-De { Resolve-Modelo -Valor $m -Config $cfg })
    }
    $vacio = Get-ConfigKit -Ruta (Join-Ruta $esc.Raiz 'no-existe.psd1')
    Igual 'sin parametro ni fichero da 2' 2 (Codigo-De { Resolve-Modelo -Valor '' -Config $vacio })
    Igual 'un modelo nulo sin fichero da 2' 2 (Codigo-De { Resolve-Modelo -Valor $null -Config $vacio })
    $deFichero = @{ Modelo = 'AUTO' }
    Igual 'auto puesto en el fichero tambien da 2' 2 (Codigo-De { Resolve-Modelo -Valor '' -Config $deFichero })
    $e = Captura { Resolve-Modelo -Valor '' -Config $vacio }
    Comprueba 'el mensaje dice donde ponerlo' ($e.Exception.Message -match 'Modelo' -and $e.Exception.Message -match 'config.local.psd1') $e.Exception.Message
    Igual 'un modelo bueno pasa' 'modelo-prueba' (Resolve-Modelo -Valor 'modelo-prueba' -Config $cfg)
    Igual 'un modelo con punto y dos puntos pasa' 'm1.5:x_y' (Resolve-Modelo -Valor 'm1.5:x_y' -Config $cfg)
  }

  'CFG-03 un tope ausente, 0, negativo o mayor que 10000 da 2' = {
    $esc = Nuevo-Escenario
    $vacio = Get-ConfigKit -Ruta (Join-Ruta $esc.Raiz 'no-existe.psd1')
    foreach ($t in @(0, -1, 10001, 'abc', 0.5)) {
      Igual ("Resolve-Tope '$t' da 2") 2 (Codigo-De { Resolve-Tope -Valor $t -Config $vacio })
    }
    Igual 'un tope ausente (sin parametro ni fichero) da 2' 2 (Codigo-De { Resolve-Tope -Valor $null -Config $vacio })
    Igual 'el tope 1 pasa' 1 (Resolve-Tope -Valor 1 -Config $vacio)
    Igual 'el tope 10000 pasa' 10000 (Resolve-Tope -Valor 10000 -Config $vacio)
    Igual 'un tope como texto pasa' 12 (Resolve-Tope -Valor '12' -Config $vacio)
    $e = Captura { Resolve-Tope -Valor $null -Config $vacio }
    Comprueba 'el mensaje dice donde ponerlo' ($e.Exception.Message -match 'TopeCreditos' -and $e.Exception.Message -match 'config.local.psd1') $e.Exception.Message
    $cero = @{ TopeCreditos = 0 }
    Igual 'un tope 0 en el fichero da 2' 2 (Codigo-De { Resolve-Tope -Valor $null -Config $cero })
  }

  'CFG-04 un psd1 roto da 2 y nombra el fichero; una clave rara avisa y sigue' = {
    $esc = Nuevo-Escenario
    Escribe $esc.Raiz 'roto.psd1' "@{ Modelo = 'x' "
    $e = Captura { Get-ConfigKit -Ruta (Join-Ruta $esc.Raiz 'roto.psd1') }
    Igual 'sintaxis rota da 2' 2 (Get-CodigoKit $e)
    Comprueba 'el mensaje nombra el fichero' ($e.Exception.Message -match 'roto.psd1') $e.Exception.Message
    Escribe $esc.Raiz 'rara.psd1' "@{ ClaveRara = 1; MinutosMaven = 3 }"
    $todo = @(Get-ConfigKit -Ruta (Join-Ruta $esc.Raiz 'rara.psd1') 6>&1)
    $avisos = @($todo | Where-Object { $_ -is [System.Management.Automation.InformationRecord] } | ForEach-Object { "$_" })
    $cfg = @($todo | Where-Object { $_ -is [hashtable] })[0]
    Igual 'una clave desconocida da un solo aviso' 1 $avisos.Count
    Comprueba 'el aviso dice la clave' (@($avisos -match 'ClaveRara').Count -eq 1) ($avisos -join ' | ')
    Igual 'y sigue con el resto' 3 $cfg.MinutosMaven
    $malos = @("MinutosMaven = 'abc'", 'MavenOffline = 1', "MavenArgsExtra = '-s'", "Esfuerzo = 'ultra'", 'MinutosMaven = 0', 'MinutosCopilot = -1', 'InstruccionesRepo = 0', 'TopePorLlamada = -2', 'MvnExe = 5')
    foreach ($m in $malos) {
      Escribe $esc.Raiz 'tipo.psd1' ('@{ ' + $m + ' }')
      Igual ("un tipo que no vale ($m) da 2") 2 (Codigo-De { Get-ConfigKit -Ruta (Join-Ruta $esc.Raiz 'tipo.psd1') })
    }
    $repo = Nuevo-Juguete $esc
    Escribe (Get-GitComun -Repo $repo) 'info/java-scripts.psd1' '@{ RamaBase = '
    $er = Captura { Get-ConfigRepo -Repo $repo }
    Igual 'los ajustes del repo rotos tambien dan 2' 2 (Get-CodigoKit $er)
    Comprueba 'y nombran el fichero' ($er.Exception.Message -match 'java-scripts.psd1') $er.Exception.Message
  }

  'CFG-05 Get-ConfigRepo lee java-scripts.psd1 desde el git-common-dir en un worktree' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-Juguete $esc
    $comun = Get-GitComun -Repo $repo
    Escribe $comun 'info/java-scripts.psd1' "@{ RamaBase = 'develop'; CoberturaMinimaLineas = 80; MarcadoresCarpetas = @('src/main'); Modelo = 'no-vale' }"
    $wt = Join-Path $esc.Trabajo 'wt1'
    New-WorktreeSuelto -Repo $repo -Commit 'HEAD' -Dir $wt
    $todo = @(Get-ConfigRepo -Repo $wt 6>&1)
    $c = @($todo | Where-Object { $_ -is [hashtable] })[0]
    Igual 'RamaBase leida desde el worktree' 'develop' $c.RamaBase
    Igual 'cobertura leida' 80 $c.CoberturaMinimaLineas
    Igual 'una lista leida' 'src/main' (@($c.MarcadoresCarpetas) -join ',')
    Igual 'lo que no se puso, por defecto: RamasProtegidas vacia' 0 @($c.RamasProtegidas).Count
    Comprueba 'las claves del kit no salen del fichero del repo' (-not $c.ContainsKey('Modelo'))
    Comprueba 'y la clave rara avisa' (@(@($todo | Where-Object { $_ -is [System.Management.Automation.InformationRecord] } | ForEach-Object { "$_" }) -match 'Modelo').Count -eq 1)
    Igual 'el git-common-dir del worktree es el del repo' (Resolve-Path -LiteralPath $comun).Path (Resolve-Path -LiteralPath (Get-GitComun -Repo $wt)).Path
    Remove-WorktreeSuelto -Repo $repo -Dir $wt
    $sin = Nuevo-Juguete $esc 'repo2'
    $d = Get-ConfigRepo -Repo $sin
    Igual 'sin fichero, RamaBase vacia' '' $d.RamaBase
    Comprueba 'sin fichero, ArgsConstruir por defecto' ((@($d.ArgsConstruir) -join ' ') -eq '-B verify')
  }

  'CFG-06 un DirTrabajo con % o ! da 2' = {
    $esc = Nuevo-Escenario
    foreach ($v in @('/tmp/a%b', 'C:\x%TEMP%\y', '/tmp/a!b', '!x')) {
      Escribe $esc.Raiz 'dir.psd1' ("@{ DirTrabajo = '" + $v + "' }")
      Igual ("DirTrabajo '$v' da 2") 2 (Codigo-De { Get-ConfigKit -Ruta (Join-Ruta $esc.Raiz 'dir.psd1') })
    }
    $e = Captura { Get-ConfigKit -Ruta (Join-Ruta $esc.Raiz 'dir.psd1') }
    Comprueba 'el mensaje nombra la clave' ($e.Exception.Message -match 'DirTrabajo') $e.Exception.Message
    Escribe $esc.Raiz 'dir.psd1' "@{ DirTrabajo = 'trabajo-bueno' }"
    $c = Get-ConfigKit -Ruta (Join-Ruta $esc.Raiz 'dir.psd1')
    Comprueba 'una ruta relativa se hace absoluta' ([System.IO.Path]::IsPathRooted($c.DirTrabajo)) $c.DirTrabajo
  }

  'CFG-07 la carpeta de cada orden y la de cada repo' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-Juguete $esc
    $o1 = New-DirOrden -Script 'arreglar'
    $o2 = New-DirOrden -Script 'arreglar'
    Comprueba 'la orden existe' (Test-Path -LiteralPath $o1 -PathType Container) $o1
    Comprueba 'dos ordenes seguidas no comparten carpeta' ($o1 -ne $o2) "$o1 $o2"
    Igual 'cuelga de <trabajo>/<script>' (Join-Ruta $esc.Trabajo 'arreglar') ([System.IO.Path]::GetDirectoryName($o1))
    Comprueba 'el nombre lleva la fecha y la hora' ([System.IO.Path]::GetFileName($o1) -match '^\d{8}-\d{6}') $o1
    $r = Get-DirRepoTrabajo -Repo $repo
    $sha = [System.Security.Cryptography.SHA256]::Create()
    $bytes = $sha.ComputeHash([System.Text.Encoding]::UTF8.GetBytes(([System.IO.Path]::GetFullPath($repo)).ToLowerInvariant()))
    $id = ((@($bytes | ForEach-Object { $_.ToString('x2') })) -join '').Substring(0, 12)
    Igual 'el id son los 12 primeros hex del SHA-256 de la ruta en minusculas' (Join-Ruta $esc.Trabajo ('repos/' + $id)) $r
    Comprueba 'la carpeta del repo existe' (Test-Path -LiteralPath $r -PathType Container) $r
    Igual 'es estable' $r (Get-DirRepoTrabajo -Repo $repo)
    Comprueba 'otro repo, otra carpeta' ((Get-DirRepoTrabajo -Repo (Nuevo-Juguete $esc 'repo2')) -ne $r)
  }

  'CFG-08 un tope con digitos que no son ASCII da 2, no 9' = {
    $esc = Nuevo-Escenario
    $arabes = ([string][char]0x663 + [char]0x663)
    $mezcla = ([string][char]0x661 + [char]0x660)
    $ancho = ([string][char]0xFF11 + [char]0xFF12)
    foreach ($v in @($arabes, $mezcla, $ancho, ('1' + [char]0x662))) {
      Igual ('el tope con digitos raros ' + (($v.ToCharArray() | ForEach-Object { '{0:X4}' -f [int]$_ }) -join ' ') + ' da 2') 2 (Codigo-De { Resolve-Tope -Valor $v -Config @{ TopeCreditos = 5 } })
    }
    Igual 'un tope ASCII sigue valiendo' 25 (Resolve-Tope -Valor '25' -Config @{ TopeCreditos = 5 })
    Igual 'y uno tipado' 7 (Resolve-Tope -Valor 7 -Config @{ TopeCreditos = 5 })
  }

  'CFG-09 JSKIT_CONFIG que no existe o que es una carpeta da 2 y nombra la variable' = {
    $esc = Nuevo-Escenario
    $falta = Join-Ruta $esc.Raiz 'no-existe.psd1'
    $env:JSKIT_CONFIG = $falta
    $e = Captura { Get-ConfigKit }
    Igual 'un fichero que no existe da 2' 2 (Get-CodigoKit $e)
    Comprueba 'el mensaje nombra JSKIT_CONFIG y la ruta' ($null -ne $e -and $e.Exception.Message -match 'JSKIT_CONFIG' -and $e.Exception.Message.Contains($falta)) "$($e.Exception.Message)"
    $env:JSKIT_CONFIG = $esc.Raiz
    Igual 'una carpeta da 2' 2 (Codigo-De { Get-ConfigKit })
    $env:JSKIT_CONFIG = $esc.Config
    Igual 'un fichero que existe vale' 'sin-error' (Codigo-De { Get-ConfigKit })
    Igual 'un -Ruta explicito que no existe sigue dando los valores por defecto' 'sin-error' (Codigo-De { Get-ConfigKit -Ruta $falta })
  }

  'CFG-10 la plantilla del kit pone TopePorLlamada = 3: la unica clave que no deja su defecto' = {
    $todo = @(Get-ConfigKit -Ruta (Join-Ruta $script:KitRaiz 'config.ejemplo.psd1') 6>&1)
    $plantilla = @($todo | Where-Object { $_ -is [hashtable] })[0]
    Igual 'TopePorLlamada de la plantilla' 3 $plantilla.TopePorLlamada
    Igual 'el defecto sigue siendo 0' 0 (Get-DefectosKit).TopePorLlamada
  }

  'PRO-01 un falso devuelve su codigo, su salida y sus errores por separado' = {
    $esc = Nuevo-Escenario
    $eco = Nuevo-Falso $esc 'eco' @(
      "[Console]::Out.WriteLine('hola')",
      "[Console]::Error.WriteLine('oops')",
      'for ($i = 0; $i -lt $args.Count; $i++) { [Console]::Out.WriteLine(''arg'' + $i + ''='' + $args[$i]) }',
      'exit 7')
    $r = Invoke-Proceso -Exe $eco -Argumentos @() -Dir '' -Segundos 30
    Igual 'codigo' 7 $r.Codigo
    Igual 'salida' 'hola' $r.Salida.Trim()
    Igual 'errores' 'oops' $r.Errores.Trim()
    Comprueba 'Texto junta las dos' ($r.Texto -match 'hola' -and $r.Texto -match 'oops') $r.Texto
    Comprueba 'no se ha agotado' (-not $r.Agotado)
    Comprueba 'Segundos es un numero pequeno' ($r.Segundos -ge 0 -and $r.Segundos -lt 30) "$($r.Segundos)"
    $raros = @('con espacios', 'comillas "dobles" dentro', 'a&b', 'x,y', '-Dtest=A,B', 'x=y', 'barra\', 'dir con espacio\')
    $r2 = Invoke-Proceso -Exe $eco -Argumentos $raros -Dir '' -Segundos 30
    $lineas = Get-Lineas $r2.Salida
    for ($i = 0; $i -lt $raros.Count; $i++) {
      Igual ("el argumento $i llega entero") ('arg' + $i + '=' + $raros[$i]) $lineas[$i + 1]
    }
    Igual 'ConvertTo-ArgWin deja lo simple' 'plano' (ConvertTo-ArgWin 'plano')
    Igual 'ConvertTo-ArgWin entrecomilla el espacio' '"a b"' (ConvertTo-ArgWin 'a b')
    Igual 'ConvertTo-ArgWin escapa la comilla' '"a\"b"' (ConvertTo-ArgWin 'a"b')
    Igual 'ConvertTo-ArgWin dobla la barra final' '"a b\\"' (ConvertTo-ArgWin 'a b\')
    Igual 'la coma no se entrecomilla fuera de cmd' 'x,y' (ConvertTo-ArgWin 'x,y')
    foreach ($c in @('x,y', '-Dtest=A,B', 'a&b', 'a|b', 'a<b', 'a>b', 'a^b', 'a(b', 'a)b', 'a;b', 'a=b')) {
      Igual ("para cmd se entrecomilla $c") ('"' + $c + '"') (ConvertTo-ArgWin $c -ParaCmd)
    }
    $log = Join-Ruta $esc.Raiz 'logs/eco.log'
    [void](Invoke-Proceso -Exe $eco -Argumentos @() -Dir '' -Segundos 30 -Log $log)
    Comprueba 'el log lleva la salida' ((Lee $esc.Raiz 'logs/eco.log') -match 'hola')
  }

  'PRO-02 un falso colgado con un hijo: vuelve pronto y no deja procesos' = {
    $esc = Nuevo-Escenario
    $r = Invoke-Proceso -Exe $falsoDormido -Argumentos @() -Dir '' -Segundos 2
    Comprueba 'Agotado' $r.Agotado
    Igual 'codigo -1' -1 $r.Codigo
    Comprueba 'vuelve en menos de 8 s' ($r.Segundos -lt 8) "$($r.Segundos)"
    $pids = @(Get-PidsFalso $esc)
    Comprueba 'el falso apunto su PID y el de su hijo' ($pids.Count -ge 2) "$pids"
    $vivos = @(Espera-Muertos $pids 10)
    Igual 'ningun PID vivo a los 10 s' 0 $vivos.Count
  }

  'PRO-03 solo Windows: los argumentos llegan enteros a un .ps1 y a un .cmd' = {
    Omitir-SiNoWindows
    $esc = Nuevo-Escenario
    $raros = @('con espacios', 'comillas "dobles"', 'a&b', 'x,y', '-Dtest=A,B', 'x=y')
    $ps1 = Nuevo-Falso $esc 'eco-args' @('for ($i = 0; $i -lt $args.Count; $i++) { [Console]::Out.WriteLine(''arg'' + $i + ''='' + $args[$i]) }')
    $cmd = Join-Ruta $esc.Raiz 'falsos/eco-args.cmd'
    Write-TextoUtf8 -Ruta $cmd -Texto ("@echo off`r`necho arg0=%~1`r`necho arg1=%~2`r`necho arg2=%~3`r`necho arg3=%~4`r`necho arg4=%~5`r`necho arg5=%~6`r`n")
    foreach ($programa in @($ps1, $cmd)) {
      $r = Invoke-Proceso -Exe $programa -Argumentos $raros -Dir '' -Segundos 30
      $lineas = Get-Lineas $r.Salida
      for ($i = 0; $i -lt $raros.Count; $i++) {
        $esperado = 'arg' + $i + '=' + $raros[$i]
        if ($programa -eq $cmd) { $esperado = $esperado.Replace('"', '') }
        Igual ("$programa argumento $i") $esperado $lineas[$i]
      }
    }
  }

  'PRO-04 un programa que no existe da un error claro con su nombre' = {
    $esc = Nuevo-Escenario
    $e = Captura { Invoke-Proceso -Exe 'programa-que-no-existe-xyz' -Argumentos @() -Dir '' -Segundos 5 }
    Comprueba 'lanza un error' ($null -ne $e)
    Igual 'el codigo es 3 (entorno)' 3 (Get-CodigoKit $e)
    Comprueba 'el mensaje nombra el programa' ($e.Exception.Message -match 'programa-que-no-existe-xyz') $e.Exception.Message
    Comprueba 'es un error del kit y no una excepcion de .NET' ($e.Exception.Data.Contains('CodigoKit') -and $e.Exception.GetType().FullName -eq 'System.Exception') $e.Exception.GetType().FullName
    $e2 = Captura { Invoke-Proceso -Exe 'git' -Argumentos @('--version') -Dir (Join-Ruta $esc.Raiz 'no/existe') -Segundos 5 }
    Igual 'una carpeta que no existe tambien da 3' 3 (Get-CodigoKit $e2)
    $vacio = Captura { Invoke-Proceso -Exe '' -Argumentos @() -Dir '' -Segundos 5 }
    Igual 'un nombre vacio da 3' 3 (Get-CodigoKit $vacio)
  }

  'PRO-05 un falso que lee la entrada estandar no se queda colgado' = {
    $esc = Nuevo-Escenario
    $lee = Nuevo-Falso $esc 'lee' @('$t = [Console]::In.ReadToEnd()', '[Console]::Out.WriteLine(''leido='' + $t.Length)', 'exit 0')
    $r = Invoke-Proceso -Exe $lee -Argumentos @() -Dir '' -Segundos 25
    Comprueba 'no se agota' (-not $r.Agotado)
    Igual 'sale con 0' 0 $r.Codigo
    Igual 'no leyo nada' 'leido=0' $r.Salida.Trim()
    Comprueba 'tarda poco' ($r.Segundos -lt 20) "$($r.Segundos)"
  }

  'PRO-06 un programa que acaba y deja un hijo con la tuberia: la salida del padre no se pierde' = {
    $esc = Nuevo-Escenario
    $pidHijo = Join-Ruta $esc.Estado 'hijo.pid'
    $falso = Nuevo-Falso $esc 'deja-hijo' @(
      '[Console]::Out.WriteLine(''HOLA DEL PADRE'')',
      ('$h = Start-Process -FilePath ' + (ConvertTo-Psd1Valor (Get-PowerShellExe)) + ' -ArgumentList @(''-NoProfile'', ''-Command'', ''Start-Sleep -Seconds 30'') -NoNewWindow -PassThru'),
      ('[System.IO.File]::WriteAllText(' + (ConvertTo-Psd1Valor $pidHijo) + ', [string]$h.Id)'),
      'exit 0')
    $r = Invoke-Proceso -Exe $falso -Argumentos @() -Dir '' -Segundos 60
    Igual 'sale con 0' 0 $r.Codigo
    Comprueba 'no se agota' (-not $r.Agotado)
    Comprueba 'la salida del padre no se pierde' ($r.Salida -match 'HOLA DEL PADRE') ('Salida=[' + $r.Salida + ']')
    Comprueba 'tarda menos de 5 s aunque el hijo duerma 30' ($r.Segundos -lt 5) "$($r.Segundos)"
    if (Test-Path -LiteralPath $pidHijo) {
      $hijo = [int][System.IO.File]::ReadAllText($pidHijo).Trim()
      $vivos = @(Espera-Muertos @($hijo) 5)
      if (-not (Test-EsWindows)) { Igual 'el hijo que tenia la tuberia ya no vive' 0 $vivos.Count }
      if ($vivos.Count -gt 0) { Stop-Process -Id $hijo -Force -ErrorAction SilentlyContinue }
    }
    else { Comprueba 'el falso apunto el PID de su hijo' $false $pidHijo }
  }

  'PRO-07 un programa sin permiso de ejecucion da 3 y un mensaje sin texto de .NET' = {
    $esc = Nuevo-Escenario
    $f = Join-Ruta $esc.Raiz 'sin-permiso.sh'
    Write-TextoUtf8 -Ruta $f -Texto "#!/bin/sh`nexit 0`n"
    $e = Captura { Invoke-Proceso -Exe $f -Argumentos @('x') -Dir '' -Segundos 10 }
    Igual 'da 3' 3 (Get-CodigoKit $e)
    Comprueba 'nombra el programa' ($null -ne $e -and $e.Exception.Message -match 'sin-permiso\.sh') "$($e.Exception.Message)"
    Comprueba 'sin Exception ni Win32 en el mensaje' ($null -ne $e -and $e.Exception.Message -notmatch 'Exception|Win32') "$($e.Exception.Message)"
  }

  'PRO-08 -QuitarEntorno quita del hijo las variables con ese nombre o ese comodin' = {
    $esc = Nuevo-Escenario
    $falso = Nuevo-Falso $esc 'entorno' @('[Console]::Out.WriteLine(''a='' + $env:KIT_PRUEBA_A + '';b='' + $env:KIT_PRUEBA_B2 + '';c='' + $env:OTRA_PRUEBA)')
    Con-Entorno @{ KIT_PRUEBA_A = '1'; KIT_PRUEBA_B2 = '2'; OTRA_PRUEBA = '3' } {
      $sin = Invoke-Proceso -Exe $falso -Argumentos @() -Dir '' -Segundos 30
      Igual 'sin -QuitarEntorno pasan todas' 'a=1;b=2;c=3' $sin.Salida.Trim()
      $con = Invoke-Proceso -Exe $falso -Argumentos @() -Dir '' -Segundos 30 -QuitarEntorno @('KIT_PRUEBA_A', 'KIT_PRUEBA_B*')
      Igual 'con -QuitarEntorno se van el nombre y el comodin' 'a=;b=;c=3' $con.Salida.Trim()
      Igual 'y el proceso de la prueba conserva las suyas' '1' $env:KIT_PRUEBA_A
    }
  }

  'PRO-09 dormido.ps1 apunta su llamada en FALSO_REGISTRO como los demas falsos' = {
    $esc = Nuevo-Escenario
    $r = Invoke-Proceso -Exe $falsoDormido -Argumentos @('x', 'y') -Dir '' -Segundos 2
    [void](Espera-Muertos @(Get-PidsFalso $esc) 10)
    $llamadas = @(Lee-Registro $esc 'dormido')
    Igual 'una llamada apuntada' 1 $llamadas.Count
    if ($llamadas.Count -eq 1) { Igual 'con sus argumentos' 'x y' (@($llamadas[0].argumentos) -join ' ') }
  }

  'PRO-10 lib/ busca los programas en el PATH sin Get-Command: carpetas vacias o que no existen se saltan y sin permiso de ejecucion no vale' = {
    $usos = @()
    foreach ($f in @(Get-ChildItem -LiteralPath (Join-Ruta $script:KitRaiz 'lib') -File -Filter '*.ps1')) {
      $tokens = $null
      $errores = $null
      [void][System.Management.Automation.Language.Parser]::ParseFile($f.FullName, [ref]$tokens, [ref]$errores)
      foreach ($t in @($tokens)) {
        if ([string]$t.Kind -eq 'Comment') { continue }
        if ($t.Text -match '(?i)^(?:Microsoft\.PowerShell\.Core\\)?(?:Get-Command|gcm)$') { $usos += ($f.Name + ':' + $t.Extent.StartLineNumber) }
      }
    }
    Igual 'lib/ no llama a Get-Command (salvo en un comentario)' '' ($usos -join ', ')
    if (Test-EsWindows) { return }
    $esc = Nuevo-Escenario
    $bin = Join-Ruta $esc.Raiz 'bin-fulanito'
    [void](New-Item -ItemType Directory -Path (Join-Ruta $bin 'fulanito-carpeta') -Force)
    Escribe $bin 'fulanito-xyz' "#!/bin/sh`necho hola`n"
    Escribe $bin 'fulanito-noexec' "#!/bin/sh`necho hola`n"
    [System.IO.File]::SetUnixFileMode((Join-Ruta $bin 'fulanito-xyz'), [System.IO.UnixFileMode]'UserRead, UserWrite, UserExecute')
    $sep = [string][System.IO.Path]::PathSeparator
    $path = (Join-Ruta $esc.Raiz 'no-existe') + $sep + $sep + $bin + $sep + [string]$env:PATH
    Con-Entorno @{ PATH = $path } {
      $l = Get-Lanzable 'fulanito-xyz'
      Igual 'encuentra el ejecutable detras de una carpeta vacia y otra que no existe' (Join-Ruta $bin 'fulanito-xyz') $l.Ruta
      $n = Get-Lanzable 'fulanito-noexec'
      Igual 'sin permiso de ejecucion no vale' '' $n.Ruta
      Comprueba 'y el mensaje es el de siempre' ($n.Mensaje -ceq 'No encuentro el programa fulanito-noexec en el PATH.') $n.Mensaje
      Igual 'una carpeta con ese nombre no vale' '' (Get-Lanzable 'fulanito-carpeta').Ruta
      Comprueba 'Get-PowerShellExe sigue dando un PowerShell' ((Get-PowerShellExe) -ne '') ''
    }
  }

  'GIT-01 las lecturas de la lista blanca funcionan en un repo de juguete' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-Juguete $esc
    $a = @(
      @('rev-parse', '--show-toplevel'), @('rev-parse', 'HEAD'), @('status', '--porcelain'), @('log', '--oneline'), @('show', '--stat', 'HEAD'),
      @('diff', '--name-only'), @('for-each-ref', '--format=%(refname)'), @('merge-base', 'HEAD', 'HEAD'), @('ls-files'), @('cat-file', '-t', 'HEAD'),
      @('rev-list', '--count', 'HEAD'), @('symbolic-ref', '-q', 'HEAD'), @('config', '--get', 'user.name'), @('config', '--get-regexp', '^user[.]'),
      @('branch', '--show-current'), @('worktree', 'list'), @('--version'))
    foreach ($args1 in $a) {
      $r = Invoke-Git -Repo $repo -Argumentos $args1
      Igual ('git ' + ($args1 -join ' ') + ' sale con 0') 0 $r.Codigo
    }
    Igual 'branch --show-current' 'main' (Invoke-Git -Repo $repo -Argumentos @('branch', '--show-current')).Salida.Trim()
    Igual 'config --get user.name' 'kit' (Invoke-Git -Repo $repo -Argumentos @('config', '--get', 'user.name')).Salida.Trim()
    Igual 'rev-list --count' '1' (Invoke-Git -Repo $repo -Argumentos @('rev-list', '--count', 'HEAD')).Salida.Trim()
    Igual 'Get-RamaActual' 'main' (Get-RamaActual -Repo $repo)
    Comprueba 'Test-HeadSuelto es falso en una rama' (-not (Test-HeadSuelto -Repo $repo))
    Igual 'Get-RaizRepo desde una subcarpeta' (Resolve-Path -LiteralPath $repo).Path (Resolve-Path -LiteralPath (Get-RaizRepo -Repo (Join-Ruta $repo 'src/main'))).Path
    Igual 'Get-GitComun' (Join-Path (Resolve-Path -LiteralPath $repo).Path '.git') (Resolve-Path -LiteralPath (Get-GitComun -Repo $repo)).Path
    Igual 'un arbol limpio no tiene ficheros sucios' 0 @(Get-FicherosSucios -Repo $repo).Count
    Escribe $repo 'nuevo con espacio.txt' 'x'
    Escribe $repo 'src/main/java/com/ejemplo/Calculadora.java' 'cambiado'
    $sucios = @(Get-FicherosSucios -Repo $repo)
    Igual 'ficheros sucios: 2' 2 $sucios.Count
    Comprueba 'incluye el sin seguimiento con espacios' (@($sucios | Where-Object { $_.Ruta -eq 'nuevo con espacio.txt' }).Count -eq 1) (($sucios | ForEach-Object { $_.Ruta }) -join ',')
    Comprueba 'incluye el modificado' (@($sucios | Where-Object { $_.Ruta -eq 'src/main/java/com/ejemplo/Calculadora.java' }).Count -eq 1)
    # La carpeta del escenario cuelga del kit, que es un repo: la carpeta sin git lleva un .git que no apunta a nada.
    $e = Captura { Get-RaizRepo -Repo (Nuevo-SinRepo $esc) }
    Igual 'una carpeta sin git da 3' 3 (Get-CodigoKit $e)
    Igual 'sin remoto, Get-RemotoGh da vacio' '' (Get-RemotoGh -Repo $repo)
    $config = Lee $repo '.git/config'
    foreach ($url in @('https://github.com/dueno/proyecto.git', ('https://usuario' + '@' + 'github.com/dueno/proyecto'), 'git@github.com:dueno/proyecto.git', 'ssh://git@github.com/dueno/proyecto.git')) {
      Escribe $repo '.git/config' ($config + "[remote `"origin`"]`n`turl = $url`n")
      Igual ("Get-RemotoGh de $url") 'dueno/proyecto' (Get-RemotoGh -Repo $repo)
    }
  }

  'GIT-02 add -A, commit, push, reset, checkout, -c y --force dan 9 sin lanzar git' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-Juguete $esc
    $falsoGit = Nuevo-Falso $esc 'git-falso' @(
      '$linea = ConvertTo-Json -Compress -Depth 3 ([pscustomobject]@{ programa = ''git''; argumentos = @($args | ForEach-Object { "$_" }) })',
      '[System.IO.File]::AppendAllText($env:FALSO_REGISTRO, $linea + "`n")',
      'exit 0')
    Actualiza-Config $esc @{ GitExe = $falsoGit }
    $ok = Invoke-Git -Repo $repo -Argumentos @('status', '--porcelain')
    Igual 'una orden permitida llega al falso' 1 @(Lee-Registro $esc 'git').Count
    $llamada = (Lee-Registro $esc 'git')[0]
    Igual 'con el prefijo fijo de la lista blanca' ('-C ' + $repo + ' -c core.quotepath=off -c color.ui=never -c i18n.logOutputEncoding=UTF-8 -c core.fsmonitor=false status --porcelain') (@($llamada.argumentos) -join ' ')
    $permitidas = @(@('config', '--get', 'user.name'), @('branch', '--show-current'), @('remote', 'get-url', 'origin'), @('worktree', 'list'), @('symbolic-ref', '-q', 'HEAD'), @('--version'))
    foreach ($p in $permitidas) { [void](Invoke-Git -Repo $repo -Argumentos $p) }
    Igual 'las otras permitidas tambien llegan' (1 + $permitidas.Count) @(Lee-Registro $esc 'git').Count
    $antes = @(Lee-Registro $esc 'git').Count
    $prohibidas = @(
      @('add', '-A'), @('add', '.'), @('add', '--', 'a.txt'), @('commit', '-m', 'x'), @('push'), @('reset', '--hard'), @('checkout', '-b', 'x'),
      @('-c', 'x=y', 'status'), @('status', '-c', 'x=y'), @('log', '--force'), @('log', '--force-with-lease'), @('status', '-f'),
      @('worktree', 'add', 'd'), @('worktree', 'prune'), @('branch', '-D', 'x'), @('branch'), @('branch', 'nueva'), @('symbolic-ref', 'HEAD', 'refs/heads/x'),
      @('symbolic-ref', '-d', 'HEAD'), @('config', 'user.name', 'x'), @('config', '--unset', 'user.name'), @('remote', 'add', 'o', 'u'), @('remote'),
      @('remote', 'set-url', 'o', 'u'), @('diff', '--output=x.txt'), @('update-ref', '-d', 'x'), @(), @('fetch'), @('clean', '-fd'), @('stash'),
      @('tag', 'x'), @('--exec-path'), @('-C', '/tmp', 'status'), @('merge', 'x'), @('rebase', 'x'), @('init'), @('clone', 'x'))
    foreach ($p in $prohibidas) {
      $txt = $p -join ' '
      Igual ("git $txt da 9") 9 (Codigo-De { Invoke-Git -Repo $repo -Argumentos $p })
    }
    Igual 'ninguna de las prohibidas llego al falso' $antes @(Lee-Registro $esc 'git').Count
  }

  'GIT-03 Resolve-RamaBase prefiere origin/develop a develop' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-Juguete $esc
    Igual 'sin rama, vacio' '' (Resolve-RamaBase -Repo $repo -Rama '')
    Igual 'una rama que no existe, vacio' '' (Resolve-RamaBase -Repo $repo -Rama 'develop')
    Igual 'una rama local sola' 'main' (Resolve-RamaBase -Repo $repo -Rama 'main')
    [void](Git-J $esc $repo @('branch', 'develop'))
    Igual 'solo la local' 'develop' (Resolve-RamaBase -Repo $repo -Rama 'develop')
    [void](Git-J $esc $repo @('update-ref', 'refs/remotes/origin/develop', 'HEAD'))
    Igual 'con origin/develop, gana origin/develop' 'origin/develop' (Resolve-RamaBase -Repo $repo -Rama 'develop')
    [void](Git-J $esc $repo @('update-ref', 'refs/remotes/origin/solo', 'HEAD'))
    Igual 'solo en origin' 'origin/solo' (Resolve-RamaBase -Repo $repo -Rama 'solo')
    Igual 'un nombre con forma de opcion no vale' '' (Resolve-RamaBase -Repo $repo -Rama '--exec=x')
    Igual 'un nombre con espacios no vale' '' (Resolve-RamaBase -Repo $repo -Rama 'a b')
  }

  'GIT-04 Compare-EstadoRefs detecta HEAD, ref nuevo, remoto movido e indice' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-Juguete $esc
    $a = Get-EstadoRefs -Repo $repo
    $nada = Compare-EstadoRefs -Antes $a -Despues (Get-EstadoRefs -Repo $repo)
    Igual 'sin cambios: ningun ref movido' 0 @($nada.RefsMovidas).Count
    Comprueba 'sin cambios: indice igual' (-not $nada.IndiceCambiado)
    Commit-J $esc $repo 'x.txt' 'uno' 'otro commit'
    $c1 = Compare-EstadoRefs -Antes $a -Despues (Get-EstadoRefs -Repo $repo)
    Comprueba 'un commit mueve HEAD' (@($c1.RefsMovidas) -contains 'HEAD') ($c1.RefsMovidas -join ',')
    Comprueba 'un commit mueve la rama' (@($c1.RefsMovidas) -contains 'refs/heads/main') ($c1.RefsMovidas -join ',')
    Comprueba 'un commit deja el indice igual' (-not $c1.IndiceCambiado)
    $b = Get-EstadoRefs -Repo $repo
    [void](Git-J $esc $repo @('branch', 'nueva'))
    $c2 = Compare-EstadoRefs -Antes $b -Despues (Get-EstadoRefs -Repo $repo)
    Igual 'un ref nuevo, y solo ese' 'refs/heads/nueva' (@($c2.RefsMovidas) -join ',')
    $b = Get-EstadoRefs -Repo $repo
    [void](Git-J $esc $repo @('update-ref', 'refs/remotes/origin/main', 'HEAD'))
    $c3 = Compare-EstadoRefs -Antes $b -Despues (Get-EstadoRefs -Repo $repo)
    Igual 'un refs/remotes nuevo' 'refs/remotes/origin/main' (@($c3.RefsMovidas) -join ',')
    $b = Get-EstadoRefs -Repo $repo
    [void](Git-J $esc $repo @('update-ref', 'refs/remotes/origin/main', 'HEAD~1'))
    $c3b = Compare-EstadoRefs -Antes $b -Despues (Get-EstadoRefs -Repo $repo)
    Igual 'un refs/remotes movido' 'refs/remotes/origin/main' (@($c3b.RefsMovidas) -join ',')
    $b = Get-EstadoRefs -Repo $repo
    Escribe $repo 'y.txt' 'dos'
    [void](Git-J $esc $repo @('add', '--', 'y.txt'))
    $c4 = Compare-EstadoRefs -Antes $b -Despues (Get-EstadoRefs -Repo $repo)
    Comprueba 'un fichero en el indice cambia el indice' $c4.IndiceCambiado
    Igual 'y no mueve ningun ref' 0 @($c4.RefsMovidas).Count
    $b = Get-EstadoRefs -Repo $repo
    [void](Git-J $esc $repo @('checkout', '-q', '-b', 'otra'))
    $c5 = Compare-EstadoRefs -Antes $b -Despues (Get-EstadoRefs -Repo $repo)
    Comprueba 'cambiar de rama mueve HEAD' (@($c5.RefsMovidas) -contains 'HEAD') ($c5.RefsMovidas -join ',')
    $vacio = Join-Path $esc.Raiz 'vacio'
    [void](New-Item -ItemType Directory -Path $vacio -Force)
    [void](Git-J $esc $vacio @('init', '-q'))
    $v = Get-EstadoRefs -Repo $vacio
    Igual 'un repo sin commits guarda HEAD=sin-commits' 'sin-commits' $v.Head
    $v2 = Compare-EstadoRefs -Antes $v -Despues (Get-EstadoRefs -Repo $vacio)
    Igual 'y no se mueve nada' 0 @($v2.RefsMovidas).Count
  }

  'GIT-05 el worktree suelto se crea y se quita sin dejar rastro' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-Juguete $esc
    $antes = (Invoke-Git -Repo $repo -Argumentos @('worktree', 'list')).Salida
    $wt = Join-Path $esc.Trabajo 'wt-a'
    New-WorktreeSuelto -Repo $repo -Commit 'HEAD' -Dir $wt
    Comprueba 'la carpeta existe y es un checkout' (Test-Path -LiteralPath (Join-Ruta $wt 'src/main/java/com/ejemplo/Calculadora.java'))
    Igual 'worktree list tiene 2 lineas' 2 @(Get-Lineas (Invoke-Git -Repo $repo -Argumentos @('worktree', 'list')).Salida).Count
    Igual 'el worktree esta suelto (sin rama)' '' (Get-RamaActual -Repo $wt)
    Remove-WorktreeSuelto -Repo $repo -Dir $wt
    Comprueba 'la carpeta ya no existe' (-not (Test-Path -LiteralPath $wt))
    Igual 'worktree list como estaba' $antes (Invoke-Git -Repo $repo -Argumentos @('worktree', 'list')).Salida
    $fuera = Join-Path $esc.Raiz 'wt-fuera'
    Igual 'New-WorktreeSuelto con -Dir fuera de la carpeta de trabajo da 9' 9 (Codigo-De { New-WorktreeSuelto -Repo $repo -Commit 'HEAD' -Dir $fuera })
    Comprueba 'y no crea la carpeta' (-not (Test-Path -LiteralPath $fuera))
    Igual 'con -Dir igual a la carpeta de trabajo, 9' 9 (Codigo-De { New-WorktreeSuelto -Repo $repo -Commit 'HEAD' -Dir $esc.Trabajo })
    Igual 'con -Dir que sale por ..: 9' 9 (Codigo-De { New-WorktreeSuelto -Repo $repo -Commit 'HEAD' -Dir (Join-Ruta $esc.Trabajo 'x/../../fuera2') })
    Igual 'un commit con forma de opcion da 9' 9 (Codigo-De { New-WorktreeSuelto -Repo $repo -Commit '--orphan' -Dir (Join-Path $esc.Trabajo 'wt-b') })
    New-Item -ItemType Directory -Path $fuera -Force | Out-Null
    Escribe $fuera 'precioso.txt' 'no me borres'
    Igual 'Remove-WorktreeSuelto con -Dir fuera da 9' 9 (Codigo-De { Remove-WorktreeSuelto -Repo $repo -Dir $fuera })
    Comprueba 'y no borra nada' (Test-Path -LiteralPath (Join-Ruta $fuera 'precioso.txt'))
    Igual 'Invoke-Git worktree add da 9' 9 (Codigo-De { Invoke-Git -Repo $repo -Argumentos @('worktree', 'add', '--detach', (Join-Path $esc.Trabajo 'wt-c'), 'HEAD') })
    Comprueba 'y no crea el worktree' (-not (Test-Path -LiteralPath (Join-Path $esc.Trabajo 'wt-c')))
  }

  'GIT-06 las variables GIT_* del entorno no desvian a git: se lee el repo que se pide' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-Juguete $esc 'repo'
    $otro = Nuevo-Juguete $esc 'otro'
    [void](Git-J $esc $otro @('branch', 'solo-en-otro'))
    $esperado = Get-EstadoRefs -Repo $repo
    $hostil = @{
      GIT_DIR = (Join-Ruta $otro '.git'); GIT_WORK_TREE = $otro; GIT_INDEX_FILE = (Join-Ruta $otro '.git/index')
      GIT_OBJECT_DIRECTORY = (Join-Ruta $otro '.git/objects'); GIT_COMMON_DIR = (Join-Ruta $otro '.git'); GIT_NAMESPACE = 'ns'; GIT_PREFIX = 'src/'
    }
    $real = Con-Entorno $hostil { Get-EstadoRefs -Repo $repo }
    Igual 'Get-EstadoRefs lee el repo pedido y no el de GIT_DIR' (@($esperado.Refs) -join '|') (@($real.Refs) -join '|')
    $rama = Con-Entorno $hostil { (Invoke-Git -Repo $repo -Argumentos @('branch', '--show-current')).Salida.Trim() }
    Igual 'Invoke-Git tambien' 'main' $rama
    $raiz = Con-Entorno @{ GIT_CEILING_DIRECTORIES = $repo } { Get-RaizRepo -Repo (Join-Ruta $repo 'src/main') }
    Igual 'GIT_CEILING_DIRECTORIES no corta la busqueda del repo' (Resolve-Path -LiteralPath $repo).Path (Resolve-Path -LiteralPath $raiz).Path
  }

  'GIT-07 Compare-EstadoRefs distingue mayusculas y minusculas en el nombre de un ref' = {
    $a = [pscustomobject]@{ Head = 'h1'; HeadSimbolico = 'refs/heads/main'; Refs = @("refs/heads/Rama`taaa", "refs/heads/rama`tbbb"); Indice = '' }
    $d = [pscustomobject]@{ Head = 'h1'; HeadSimbolico = 'refs/heads/main'; Refs = @("refs/heads/Rama`tccc", "refs/heads/rama`tbbb"); Indice = '' }
    $c = Compare-EstadoRefs -Antes $a -Despues $d
    Igual 'solo se movio Rama' 'refs/heads/Rama' (@($c.RefsMovidas) -join ',')
    $d2 = [pscustomobject]@{ Head = 'h1'; HeadSimbolico = 'refs/heads/main'; Refs = @("refs/heads/Rama`taaa"); Indice = '' }
    $c2 = Compare-EstadoRefs -Antes $a -Despues $d2
    Igual 'se fue rama y no Rama' 'refs/heads/rama' (@($c2.RefsMovidas) -join ',')
  }

  'GIT-08 la foto del indice ve el contenido y no solo los nombres' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-Juguete $esc
    Escribe $repo 'y.txt' 'uno'
    [void](Git-J $esc $repo @('add', '--', 'y.txt'))
    $a = Get-EstadoRefs -Repo $repo
    Igual 'Indice sigue llevando solo los nombres preparados' ('y.txt' + [string][char]0) $a.Indice
    Escribe $repo 'y.txt' 'dos'
    [void](Git-J $esc $repo @('add', '--', 'y.txt'))
    $b = Get-EstadoRefs -Repo $repo
    Comprueba 'cambiar el contenido de un fichero ya preparado cambia el indice' (Compare-EstadoRefs -Antes $a -Despues $b).IndiceCambiado
    [void](Git-J $esc $repo @('add', '--', 'y.txt'))
    Comprueba 'preparar lo mismo otra vez no lo cambia' (-not (Compare-EstadoRefs -Antes $b -Despues (Get-EstadoRefs -Repo $repo)).IndiceCambiado)
  }

  'GIT-09 Get-EstadoRefs fuera de un repo da 3 y no una foto vacia' = {
    $esc = Nuevo-Escenario
    $sin = Nuevo-SinRepo $esc
    Igual 'da 3' 3 (Codigo-De { Get-EstadoRefs -Repo $sin })
  }

  'GIT-10 quitar un worktree suelto no borra el registro de otro worktree del usuario' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-Juguete $esc
    $admin = Join-Ruta (Get-GitComun -Repo $repo) 'worktrees'
    $delUsuario = Join-Path $esc.Trabajo 'wt-usuario'
    New-WorktreeSuelto -Repo $repo -Commit 'HEAD' -Dir $delUsuario
    Remove-Item -LiteralPath $delUsuario -Recurse -Force
    $wt = Join-Path $esc.Trabajo 'wt-kit'
    New-WorktreeSuelto -Repo $repo -Commit 'HEAD' -Dir $wt
    Igual 'antes hay 2 registros' 2 @(Get-ChildItem -LiteralPath $admin -Directory).Count
    Remove-WorktreeSuelto -Repo $repo -Dir $wt
    $quedan = @(Get-ChildItem -LiteralPath $admin -Directory)
    Igual 'queda un registro' 1 $quedan.Count
    if ($quedan.Count -eq 1) { Comprueba 'y es el del usuario' ((Lee $quedan[0].FullName 'gitdir') -match 'wt-usuario') (Lee $quedan[0].FullName 'gitdir') }
    $wt2 = Join-Path $esc.Trabajo 'wt-kit2'
    New-WorktreeSuelto -Repo $repo -Commit 'HEAD' -Dir $wt2
    Remove-Item -LiteralPath $wt2 -Recurse -Force
    Remove-WorktreeSuelto -Repo $repo -Dir $wt2
    Igual 'con su carpeta ya borrada, quita su registro y deja el del usuario' 1 @(Get-ChildItem -LiteralPath $admin -Directory).Count
  }

  'GIT-11 un -Dir que sale de la carpeta de trabajo por un enlace simbolico da 9' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-Juguete $esc
    $real = Join-Path $esc.Raiz 'fuera-real'
    [void](New-Item -ItemType Directory -Path $real -Force)
    Escribe $real 'dato/precioso.txt' 'no me borres'
    Nuevo-Enlace (Join-Path $esc.Trabajo 'enlace') $real
    Igual 'New-WorktreeSuelto por el enlace da 9' 9 (Codigo-De { New-WorktreeSuelto -Repo $repo -Commit 'HEAD' -Dir (Join-Path (Join-Path $esc.Trabajo 'enlace') 'wt') })
    Comprueba 'y no crea nada fuera' (-not (Test-Path -LiteralPath (Join-Path $real 'wt')))
    Igual 'Remove-WorktreeSuelto por el enlace da 9' 9 (Codigo-De { Remove-WorktreeSuelto -Repo $repo -Dir (Join-Path (Join-Path $esc.Trabajo 'enlace') 'dato') })
    Comprueba 'y no borra nada fuera' (Test-Path -LiteralPath (Join-Ruta $real 'dato/precioso.txt'))
  }

  'GIT-12 Get-EstadoRefs ve la ultima entrada del reflog de HEAD, .git/config y los hooks' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-Juguete $esc
    $comun = Get-GitComun -Repo $repo
    $id = @('-c', 'user.name=prueba', '-c', 'user.email=prueba@example.invalid', '-c', 'commit.gpgsign=false')
    $idaYVuelta = {
      [void](Invoke-Proceso -Exe 'git' -Argumentos (@('-C', $repo) + $id + @('commit', '--allow-empty', '-q', '-m', 'ida')) -Dir '' -Segundos 60)
      [void](Invoke-Proceso -Exe 'git' -Argumentos (@('-C', $repo) + $id + @('reset', '--soft', '-q', 'HEAD~1')) -Dir '' -Segundos 60)
    }
    $a = Get-EstadoRefs -Repo $repo
    Comprueba 'la foto lleva el reflog de HEAD' ($null -ne $a.Reflog -and $a.Reflog.Trim() -ne '') "$($a.Reflog)"
    Igual 'sin tocar nada no se mueve nada' 0 @((Compare-EstadoRefs -Antes $a -Despues (Get-EstadoRefs -Repo $repo)).RefsMovidas).Count
    # Un commit y un reset --soft dejan HEAD, las ramas y el indice como estaban: solo el reflog lo cuenta.
    [void](Invoke-Command -ScriptBlock $idaYVuelta)
    $b = Get-EstadoRefs -Repo $repo
    Igual 'HEAD es el mismo' $a.Head $b.Head
    Igual 'las refs son las mismas' (@($a.Refs) -join '|') (@($b.Refs) -join '|')
    $c1 = Compare-EstadoRefs -Antes $a -Despues $b
    Igual 'solo el reflog lo delata' 'HEAD (reflog)' (@($c1.RefsMovidas) -join ',')
    Comprueba 'el indice sigue igual' (-not $c1.IndiceCambiado)
    # Otra ida y vuelta un segundo despues: misma suma y mismo texto, distinta hora.
    Start-Sleep -Milliseconds 1200
    [void](Invoke-Command -ScriptBlock $idaYVuelta)
    Igual 'la segunda tambien se ve, por la hora' 'HEAD (reflog)' (@((Compare-EstadoRefs -Antes $b -Despues (Get-EstadoRefs -Repo $repo)).RefsMovidas) -join ',')
    $c = Get-EstadoRefs -Repo $repo
    Igual 'quieto otra vez, nada' 0 @((Compare-EstadoRefs -Antes $c -Despues (Get-EstadoRefs -Repo $repo)).RefsMovidas).Count
    # .git/config
    [System.IO.File]::AppendAllText((Join-Ruta $comun 'config'), "[alias]`n`tx = status`n")
    Igual '.git/config cambiado' '.git/config' (@((Compare-EstadoRefs -Antes $c -Despues (Get-EstadoRefs -Repo $repo)).RefsMovidas) -join ',')
    $d = Get-EstadoRefs -Repo $repo
    # Los hooks: uno nuevo y, despues, uno cambiado.
    $hook = Join-Ruta $comun 'hooks/pre-commit'
    [System.IO.File]::WriteAllText($hook, "#!/bin/sh`nexit 0`n")
    Igual 'un hook nuevo' '.git/hooks' (@((Compare-EstadoRefs -Antes $d -Despues (Get-EstadoRefs -Repo $repo)).RefsMovidas) -join ',')
    $e = Get-EstadoRefs -Repo $repo
    [System.IO.File]::WriteAllText($hook, "#!/bin/sh`nexit 1`n")
    Igual 'un hook cambiado' '.git/hooks' (@((Compare-EstadoRefs -Antes $e -Despues (Get-EstadoRefs -Repo $repo)).RefsMovidas) -join ',')
    Igual 'quieto otra vez, nada' 0 @((Compare-EstadoRefs -Antes (Get-EstadoRefs -Repo $repo) -Despues (Get-EstadoRefs -Repo $repo)).RefsMovidas).Count
    # Un repo sin commits no rompe la foto.
    $vacio = Join-Ruta $esc.Raiz 'vacio'
    [void](New-Item -ItemType Directory -Path $vacio -Force)
    [void](Git-J $esc $vacio @('init', '-q'))
    $v = Get-EstadoRefs -Repo $vacio
    Igual 'sin commits, el reflog es texto vacio' '' $v.Reflog
  }

  'GIT-13 la huella de git ve config.worktree y .git/info/attributes' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-Juguete $esc
    $comun = Get-GitComun -Repo $repo
    $a = Get-EstadoRefs -Repo $repo
    [System.IO.File]::WriteAllText((Join-Ruta $comun 'config.worktree'), "[alias]`n`tx = status`n")
    $c1 = Compare-EstadoRefs -Antes $a -Despues (Get-EstadoRefs -Repo $repo)
    Igual 'un config.worktree nuevo' 'config.worktree' (@($c1.RefsMovidas) -join ',')
    $b = Get-EstadoRefs -Repo $repo
    [void][System.IO.Directory]::CreateDirectory((Join-Ruta $comun 'info'))
    [System.IO.File]::WriteAllText((Join-Ruta $comun 'info/attributes'), "*.java filter=trampa`n")
    $c2 = Compare-EstadoRefs -Antes $b -Despues (Get-EstadoRefs -Repo $repo)
    Igual 'un .git/info/attributes nuevo' '.git/info/attributes' (@($c2.RefsMovidas) -join ',')
    Igual 'quieto, nada' 0 @((Compare-EstadoRefs -Antes (Get-EstadoRefs -Repo $repo) -Despues (Get-EstadoRefs -Repo $repo)).RefsMovidas).Count
  }

  'GIT-14 Invoke-Git lanza siempre -c core.fsmonitor=false: un fsmonitor del repo no se ejecuta en git status' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-Juguete $esc
    $marca = Join-Ruta $esc.Raiz 'fsmonitor-corrio.txt'
    $gancho = Join-Ruta $esc.Raiz 'fsmonitor.sh'
    [System.IO.File]::WriteAllText($gancho, ("#!/bin/sh`necho si > '" + $marca.Replace('\', '/') + "'`nexit 1`n"))
    if (-not (Test-EsWindows)) { [void](Invoke-Proceso -Exe 'chmod' -Argumentos @('+x', $gancho) -Dir '' -Segundos 30) }
    [void](Invoke-Proceso -Exe 'git' -Argumentos @('-C', $repo, 'config', 'core.fsmonitor', $gancho.Replace('\', '/')) -Dir '' -Segundos 60)
    # Sin el -c del kit, git status si lo lanza: asi se ve que la prueba prueba algo.
    [void](Invoke-Proceso -Exe 'git' -Argumentos @('-C', $repo, 'status', '--porcelain') -Dir '' -Segundos 60)
    Comprueba 'sin el -c, git status lanza el fsmonitor' (Test-Path -LiteralPath $marca) ''
    if (Test-Path -LiteralPath $marca) { Remove-Item -LiteralPath $marca }
    [void](Get-FicherosSucios -Repo $repo)
    [void](Invoke-Git -Repo $repo -Argumentos @('status', '--porcelain'))
    Comprueba 'el fsmonitor no corrio' (-not (Test-Path -LiteralPath $marca)) ''
  }

  'ARB-01 el mismo contenido da la misma huella antes y despues de un commit' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-Juguete $esc
    Escribe $repo 'nuevo.txt' 'contenido'
    $h1 = Get-HuellaArbol -Manifiesto (Get-ManifiestoArbol -Repo $repo)
    Comprueba 'la huella son 64 hex' ($h1 -cmatch '^[0-9a-f]{64}$') $h1
    [void](Git-J $esc $repo @('add', '--', 'nuevo.txt'))
    [void](Git-J $esc $repo @('commit', '-q', '-m', 'lo mismo'))
    $h2 = Get-HuellaArbol -Manifiesto (Get-ManifiestoArbol -Repo $repo)
    Igual 'misma huella tras el commit' $h1 $h2
    Igual 'y es estable al repetir' $h2 (Get-HuellaArbol -Manifiesto (Get-ManifiestoArbol -Repo $repo))
    $m = Get-ManifiestoArbol -Repo $repo
    $claves = @($m.Keys)
    $ordenadas = @($m.Keys)
    [System.Array]::Sort($ordenadas, [System.StringComparer]::Ordinal)
    Igual 'las claves salen en orden ordinal' ($ordenadas -join '|') ($claves -join '|')
    Igual 'el SHA-256 de un fichero es el del contenido' (Get-Sha256 (Join-Ruta $repo 'nuevo.txt')) $m['nuevo.txt']
    Igual 'la huella de un arbol vacio es la del texto vacio' 'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855' (Get-HuellaArbol -Manifiesto (New-Object 'System.Collections.Generic.SortedDictionary[string,string]'))
  }

  'ARB-02 detecta un fichero cambiado, uno nuevo sin seguimiento y uno borrado' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-Juguete $esc
    $antes = Get-ManifiestoArbol -Repo $repo
    Escribe $repo 'src/main/java/com/ejemplo/Calculadora.java' 'cambiado'
    Escribe $repo 'nuevo.txt' 'x'
    Remove-Item -LiteralPath (Join-Ruta $repo 'src/test/java/com/ejemplo/CalculadoraTest.java')
    $despues = Get-ManifiestoArbol -Repo $repo
    $c = Compare-Manifiesto -Antes $antes -Despues $despues
    Igual 'cambiados' 'src/main/java/com/ejemplo/Calculadora.java' (@($c.Cambiados) -join ',')
    Igual 'nuevos' 'nuevo.txt' (@($c.Nuevos) -join ',')
    Igual 'borrados' 'src/test/java/com/ejemplo/CalculadoraTest.java' (@($c.Borrados) -join ',')
    Comprueba 'las huellas difieren' ((Get-HuellaArbol -Manifiesto $antes) -ne (Get-HuellaArbol -Manifiesto $despues))
    $nada = Compare-Manifiesto -Antes $antes -Despues $antes
    Igual 'sin cambios, nada' 0 (@($nada.Cambiados).Count + @($nada.Nuevos).Count + @($nada.Borrados).Count)
  }

  'ARB-03 los ficheros ignorados no entran' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-Juguete $esc
    Escribe $repo '.gitignore' "build/`n"
    Escribe $repo 'build/a.bin' 'x'
    Escribe $repo 'target/classes/B.class' 'x'
    Escribe $repo 'target/surefire-reports/TEST-x.xml' 'x'
    $m = Get-ManifiestoArbol -Repo $repo
    Comprueba 'build/ ignorado por .gitignore' (-not $m.ContainsKey('build/a.bin'))
    Comprueba 'target/ ignorado' (-not $m.ContainsKey('target/classes/B.class') -and -not $m.ContainsKey('target/surefire-reports/TEST-x.xml'))
    Comprueba 'el .gitignore si entra' $m.ContainsKey('.gitignore')
    Comprueba 'los ficheros de .git no entran' (@($m.Keys | Where-Object { $_ -like '.git/*' }).Count -eq 0)
    $e = Get-ManifiestoArbol -Repo $repo -Excluir @('src/test/')
    Comprueba '-Excluir quita una carpeta por prefijo' (@($e.Keys | Where-Object { $_ -like 'src/test/*' }).Count -eq 0 -and $e.ContainsKey('pom.xml'))
  }

  'ARB-04 nombres con espacios, tildes y almohadilla' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-Juguete $esc
    $nombres = @('con espacios.txt', ('tilde-' + [char]0xE1 + [char]0xF1 + '.txt'), 'a#b.txt', 'carpeta con espacio/x y.txt', "comilla'simple.txt")
    foreach ($n in $nombres) { Escribe $repo $n ('contenido de ' + $n) }
    [void](Git-J $esc $repo @('add', '--', $nombres[0]))
    $m = Get-ManifiestoArbol -Repo $repo
    foreach ($n in $nombres) {
      Comprueba ("esta $n") $m.ContainsKey($n) (@($m.Keys) -join ' | ')
      if ($m.ContainsKey($n)) { Igual ("sha de $n") (Get-Sha256 (Join-Ruta $repo $n)) $m[$n] }
    }
    $sucios = @(Get-FicherosSucios -Repo $repo | ForEach-Object { $_.Ruta })
    Comprueba 'Get-FicherosSucios tambien los lee' ($sucios -contains $nombres[1] -and $sucios -contains $nombres[3]) ($sucios -join ' | ')
    Remove-Item -LiteralPath (Join-Ruta $repo $nombres[0])
    $m2 = Get-ManifiestoArbol -Repo $repo
    Comprueba 'un fichero con seguimiento ya borrado se salta' (-not $m2.ContainsKey($nombres[0]))
  }

  'ARB-05 un enlace simbolico roto o a una carpeta se salta en el manifiesto' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-Juguete $esc
    Nuevo-Enlace (Join-Ruta $repo 'enlace-roto') (Join-Ruta $repo 'no-hay-nada')
    Nuevo-Enlace (Join-Ruta $repo 'enlace-carpeta') (Join-Ruta $repo 'src')
    $c = Codigo-De { [void](Get-ManifiestoArbol -Repo $repo) }
    Igual 'el manifiesto no da error' 'sin-error' $c
    if ($c -ne 'sin-error') { return }
    $m = Get-ManifiestoArbol -Repo $repo
    Comprueba 'el enlace roto se salta' (-not $m.ContainsKey('enlace-roto'))
    Comprueba 'el enlace a una carpeta se salta' (-not $m.ContainsKey('enlace-carpeta'))
    Comprueba 'lo demas sigue' ($m.ContainsKey('pom.xml') -and $m.ContainsKey('src/main/java/com/ejemplo/Calculadora.java'))
  }

  'ARB-06 un fichero sin permiso de lectura da 3 y nombra el fichero, no 9' = {
    Omitir-SiLeeTodo
    $esc = Nuevo-Escenario
    $repo = Nuevo-Juguete $esc
    Escribe $repo 'cerrado.txt' 'x'
    Pon-Permisos '000' (Join-Ruta $repo 'cerrado.txt')
    try { $e = Captura { Get-ManifiestoArbol -Repo $repo } }
    finally { Pon-Permisos '644' (Join-Ruta $repo 'cerrado.txt') }
    Igual 'da 3' 3 (Get-CodigoKit $e)
    Comprueba 'el mensaje nombra el fichero' ($null -ne $e -and $e.Exception.Message -match 'cerrado\.txt') "$($e.Exception.Message)"
  }

  'ARB-07 -Omitir deja fuera lo que casa sin leerlo, y Compare-Manifiesto distingue mayusculas en el valor' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-Juguete $esc
    $rutaT = 'src/test/java/com/ejemplo/CalculadoraTest.java'
    $todo = Get-ManifiestoArbol -Repo $repo
    $m = Get-ManifiestoArbol -Repo $repo -Omitir ([regex]'(^|/)src/test/')
    Comprueba 'el manifiesto entero lleva el test' ($todo.ContainsKey($rutaT))
    Comprueba 'con -Omitir ya no lo lleva' (-not $m.ContainsKey($rutaT))
    Comprueba 'lo demas sigue' ($m.ContainsKey('pom.xml') -and $m.ContainsKey('src/main/java/com/ejemplo/Calculadora.java'))
    $a = New-Object 'System.Collections.Generic.SortedDictionary[string,string]' ([System.StringComparer]::Ordinal)
    $b = New-Object 'System.Collections.Generic.SortedDictionary[string,string]' ([System.StringComparer]::Ordinal)
    $a['x'] = 'ABC'
    $b['x'] = 'abc'
    $c = Compare-Manifiesto -Antes $a -Despues $b
    Igual 'una diferencia solo de mayusculas es un cambio' 'x' (@($c.Cambiados) -join ',')
  }

  'ARB-08 -Omitir no lee lo que omite: un fichero omitido sin permiso de lectura no da error' = {
    Omitir-SiLeeTodo
    $esc = Nuevo-Escenario
    $repo = Nuevo-Juguete $esc
    $cerrado = Join-Ruta $repo 'src/test/java/com/ejemplo/CalculadoraTest.java'
    Pon-Permisos '000' $cerrado
    try {
      Igual 'sin -Omitir da 3' 3 (Get-CodigoKit (Captura { Get-ManifiestoArbol -Repo $repo }))
      Igual 'con -Omitir no da error' 'sin-error' (Codigo-De { [void](Get-ManifiestoArbol -Repo $repo -Omitir ([regex]'(^|/)src/test/')) })
    }
    finally { Pon-Permisos '644' $cerrado }
  }

  'ARB-09 Test-EsEnlace reconoce enlaces sin seguirlos; Remove-Enlace y Remove-EntradaSegura los quitan sin tocar el destino' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-Juguete $esc
    $fuera = Join-Ruta $esc.Raiz 'fuera'
    Escribe $fuera 'a.txt' 'a'
    Escribe $fuera 'carpeta/b.txt' 'b'
    Nuevo-Enlace (Join-Ruta $repo 'l-fichero') (Join-Ruta $fuera 'a.txt')
    Nuevo-Enlace (Join-Ruta $repo 'l-carpeta') (Join-Ruta $fuera 'carpeta')
    Nuevo-Enlace (Join-Ruta $repo 'l-roto') (Join-Ruta $fuera 'no-hay')
    foreach ($n in @('l-fichero', 'l-carpeta', 'l-roto')) { Comprueba ($n + ' es un enlace') (Test-EsEnlace (Join-Ruta $repo $n)) }
    Comprueba 'un fichero normal no' (-not (Test-EsEnlace (Join-Ruta $repo 'pom.xml')))
    Comprueba 'una carpeta normal no' (-not (Test-EsEnlace (Join-Ruta $repo 'src')))
    Comprueba 'lo que no existe no' (-not (Test-EsEnlace (Join-Ruta $repo 'no-existe')))
    Remove-Enlace (Join-Ruta $repo 'l-carpeta')
    Remove-Enlace (Join-Ruta $repo 'l-roto')
    Remove-Enlace (Join-Ruta $repo 'l-fichero')
    foreach ($n in @('l-fichero', 'l-carpeta', 'l-roto')) { Comprueba ($n + ' ya no esta') (-not (Test-Path -LiteralPath (Join-Ruta $repo $n)) -and -not (Test-EsEnlace (Join-Ruta $repo $n))) }
    Igual 'el fichero de fuera sigue' 'a' (Lee $fuera 'a.txt')
    Igual 'la carpeta de fuera sigue' 'b' (Lee $fuera 'carpeta/b.txt')
    Escribe $repo 'arbol/x/y.txt' 'y'
    Nuevo-Enlace (Join-Ruta $repo 'arbol/x/salida') (Join-Ruta $fuera 'carpeta')
    Remove-EntradaSegura (Join-Ruta $repo 'arbol')
    Comprueba 'el arbol ya no esta' (-not (Test-Path -LiteralPath (Join-Ruta $repo 'arbol')))
    Igual 'lo de fuera sigue, tambien por el enlace de dentro' 'b' (Lee $fuera 'carpeta/b.txt')
  }

  'MVN-01 una tabla de 10 casos con el falso de mvn' = {
    $esc = Nuevo-Escenario
    $tabla = @(
      @{ Guion = 'juzga'; Repo = 'arreglado'; Estado = 'PASA'; Cat = '' },
      @{ Guion = 'juzga'; Repo = 'roto'; Estado = 'FALLA'; Cat = '' },
      @{ Guion = 'juzga'; Repo = 'no-compila'; Estado = 'NO_COMPILA'; Cat = '' },
      @{ Guion = 'sin-tests'; Repo = 'roto'; Estado = 'SIN_TESTS'; Cat = '' },
      @{ Guion = 'dormido'; Repo = 'roto'; Estado = 'TIEMPO'; Cat = '' },
      @{ Guion = 'certificado'; Repo = 'roto'; Estado = 'FALLO_BUILD'; Cat = 'certificado' },
      @{ Guion = 'proxy'; Repo = 'roto'; Estado = 'FALLO_BUILD'; Cat = 'proxy' },
      @{ Guion = 'sin-red'; Repo = 'roto'; Estado = 'FALLO_BUILD'; Cat = 'sin red' },
      @{ Guion = 'no-esta'; Repo = 'roto'; Estado = 'FALLO_BUILD'; Cat = 'no esta' },
      @{ Guion = 'otro'; Repo = 'roto'; Estado = 'FALLO_BUILD'; Cat = 'otro' })
    $i = 0
    foreach ($fila in $tabla) {
      $i++
      $repo = Nuevo-Juguete $esc ('repo' + $i)
      if ($fila.Repo -eq 'arreglado') { Arregla-Juguete $repo }
      if ($fila.Repo -eq 'no-compila') { Escribe $repo 'src/main/java/com/ejemplo/Calculadora.java' ((Lee $repo 'src/main/java/com/ejemplo/Calculadora.java') + "// ERROR_COMPILA`n") }
      $env:FALSO_MVN = $fila.Guion
      if ($fila.Estado -eq 'TIEMPO') { Actualiza-Config $esc @{ MinutosMaven = 0.04 } }
      $ej = Invoke-Maven -Repo $repo -Argumentos @('-B', 'test') -Log (Join-Ruta $esc.Raiz ('logs/mvn' + $i + '.log'))
      $res = Get-ResultadoMaven -Ejecucion $ej -Repo $repo
      Igual ("fila $i ($($fila.Guion)) estado") $fila.Estado $res.Estado
      Igual ("fila $i ($($fila.Guion)) categoria") $fila.Cat $res.Categoria
      Comprueba ("fila $i trae un resumen") (-not [string]::IsNullOrEmpty($res.Resumen))
      if ($fila.Estado -eq 'TIEMPO') { Comprueba 'el tiempo agota la ejecucion' $ej.Agotado }
      if ($fila.Estado -eq 'PASA' -or $fila.Estado -eq 'FALLA') { Igual ("fila $i casos") 1 $res.Informe.Total }
    }
  }

  'MVN-02 el codigo 0 con solo informes viejos da SIN_TESTS, no PASA' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-Juguete $esc
    $viejo = Join-Ruta $repo 'target/surefire-reports/TEST-viejo.xml'
    Escribe $repo 'target/surefire-reports/TEST-viejo.xml' $informeVerde
    [System.IO.File]::SetLastWriteTimeUtc($viejo, [DateTime]::UtcNow.AddDays(-1))
    $env:FALSO_MVN = 'sin-tests'
    $ej = Invoke-Maven -Repo $repo -Argumentos @('-B', 'test') -Log (Join-Ruta $esc.Raiz 'logs/a.log')
    Igual 'el falso sale con 0' 0 $ej.Codigo
    Igual 'solo un informe viejo: SIN_TESTS' 'SIN_TESTS' (Get-ResultadoMaven -Ejecucion $ej -Repo $repo).Estado
    $rojo = Get-XmlSurefire 'com.ejemplo.OtroTest' @(@{ n = 'x'; e = 'falla'; m = 'boom'; t = 'x.Fallo: boom' })
    Escribe $repo 'target/surefire-reports/TEST-rojo-viejo.xml' $rojo
    [System.IO.File]::SetLastWriteTimeUtc((Join-Ruta $repo 'target/surefire-reports/TEST-rojo-viejo.xml'), [DateTime]::UtcNow.AddDays(-1))
    $ej2 = Invoke-Maven -Repo $repo -Argumentos @('-B', 'test') -Log (Join-Ruta $esc.Raiz 'logs/b.log')
    Igual 'un informe rojo viejo tampoco cuenta como FALLA' 'SIN_TESTS' (Get-ResultadoMaven -Ejecucion $ej2 -Repo $repo).Estado
    Arregla-Juguete $repo
    $env:FALSO_MVN = 'juzga'
    $ej3 = Invoke-Maven -Repo $repo -Argumentos @('-B', 'test') -Log (Join-Ruta $esc.Raiz 'logs/c.log')
    Igual 'con un informe fresco, PASA' 'PASA' (Get-ResultadoMaven -Ejecucion $ej3 -Repo $repo).Estado
  }

  'MVN-03 -Modulo lleva -pl -am, MavenOffline lleva -o y el falso ve los argumentos exactos' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-Juguete $esc
    $base = @('-B', 'test', '-Dtest=A#m,B', '-Dsurefire.failIfNoSpecifiedTests=false', '-DfailIfNoTests=false')
    Igual 'sin modulo ni offline' ($base -join ' ') ((Get-ArgsTest -Test 'A#m,B') -join ' ')
    Actualiza-Config $esc @{ MavenOffline = $true }
    Igual 'con offline va -o detras de los fijos' (($base + @('-o')) -join ' ') ((Get-ArgsTest -Test 'A#m,B') -join ' ')
    Igual 'con modulo' (($base + @('-o', '-pl', 'mod-a', '-am')) -join ' ') ((Get-ArgsTest -Test 'A#m,B' -Modulo 'mod-a') -join ' ')
    Actualiza-Config $esc @{ MavenOffline = $false; MavenArgsExtra = @('-s', 'mi settings.xml') }
    $con = @(Get-ArgsTest -Test 'A#m,B' -Modulo 'mod-a')
    Igual 'los extras van al final y sin tocar' (($base + @('-pl', 'mod-a', '-am', '-s', 'mi settings.xml')) -join '|') ($con -join '|')
    Igual 'un modulo con forma de opcion da 2' 2 (Codigo-De { Get-ArgsTest -Test 'A' -Modulo '--help' })
    Igual 'una especificacion mala da 2' 2 (Codigo-De { Get-ArgsTest -Test 'A;B' })
    $env:FALSO_MVN = 'juzga'
    [void](Invoke-Maven -Repo $repo -Argumentos $con -Log (Join-Ruta $esc.Raiz 'logs/m.log'))
    $llamadas = @(Lee-Registro $esc 'mvn')
    Igual 'el falso recibe una llamada' 1 $llamadas.Count
    Igual 'con los argumentos exactos' ($con -join '|') (@($llamadas[0].argumentos) -join '|')
    Igual 'en la carpeta del repo' (Resolve-Path -LiteralPath $repo).Path (Resolve-Path -LiteralPath $llamadas[0].dir).Path
    Comprueba 'Inicio es una fecha UTC reciente' ((Invoke-Maven -Repo $repo -Argumentos @('--version') -Log (Join-Ruta $esc.Raiz 'logs/v.log')).Inicio -gt [DateTime]::UtcNow.AddMinutes(-5))
  }

  'MVN-04 Test-EspecTest rechaza A;B, A B, "A", $A y 21 elementos' = {
    foreach ($m in @('A;B', 'A B', '"A"', '$A', 'A,', ',A', '', '1A', 'A#', 'A#m#n', "A`nB", "A`n", 'A&B', 'A|B', 'A`B')) {
      Comprueba ("rechaza '" + ($m -replace "`n", '\n') + "'") (-not (Test-EspecTest -Test $m))
    }
    $veintiuno = (1..21 | ForEach-Object { 'C' + $_ }) -join ','
    $veinte = (1..20 | ForEach-Object { 'C' + $_ }) -join ','
    Comprueba 'rechaza 21 elementos' (-not (Test-EspecTest -Test $veintiuno))
    Comprueba 'acepta 20 elementos' (Test-EspecTest -Test $veinte)
    foreach ($b in @('A', 'a.b.C', 'a.b.C#metodo', 'A#m*', 'A,B#x,C_d.E', '_X')) {
      Comprueba ("acepta '$b'") (Test-EspecTest -Test $b)
    }
  }

  'MVN-05 mvnw solo con su .properties; si no, mvn' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-Juguete $esc
    Actualiza-Config $esc @{ MvnExe = '' }
    $mvnw = Join-Path $repo 'mvnw'
    if (Test-EsWindows) { $mvnw = Join-Path $repo 'mvnw.cmd' }
    Igual 'sin mvnw, mvn' 'mvn' (Get-Mvn -Repo $repo)
    Escribe $repo ([System.IO.Path]::GetFileName($mvnw)) 'x'
    Igual 'mvnw sin .properties, mvn' 'mvn' (Get-Mvn -Repo $repo)
    Escribe $repo '.mvn/wrapper/maven-wrapper.properties' 'distributionUrl=x'
    Igual 'mvnw con su .properties, mvnw' $mvnw (Get-Mvn -Repo $repo)
    Actualiza-Config $esc @{ MvnExe = 'mi-maven' }
    Igual 'MvnExe manda sobre todo' 'mi-maven' (Get-Mvn -Repo $repo)
  }

  'MVN-06 la categoria proxy solo sale de un 407 de proxy' = {
    foreach ($t in @('Tests run: 407, Failures: 0, Errors: 0', 'Time elapsed: 407 ms', 'Downloaded 407 kB in 2 s', 'class Lote407 failed')) {
      Igual ("'$t' no es proxy") 'otro' (Get-CategoriaMaven $t)
    }
    foreach ($t in @('Return code is: 407, ReasonPhrase: Proxy Authentication Required.', 'status code: 407, reason phrase: x', 'Proxy Authentication Required')) {
      Igual ("'$t' es proxy") 'proxy' (Get-CategoriaMaven $t)
    }
  }

  'MVN-07 NO_COMPILA solo sale de las lineas de Maven de error de compilacion' = {
    $esc = Nuevo-Escenario
    $r = Join-Ruta $esc.Raiz 'repo-m'
    Escribe $r 'target/surefire-reports/TEST-p.A.xml' (Get-XmlSurefire 'p.A' @(@{ n = 'roto'; e = 'falla'; m = 'compilation failure en el mensaje'; t = 'x' }))
    $inicio = [DateTime]::UtcNow.AddSeconds(-30)
    foreach ($t in @("[ERROR] Failures:`n[ERROR]   A.roto:3 compilation failure en el mensaje", "[ERROR] Failures:`n[ERROR]   A.roto:3 COMPILATION ERROR en el mensaje", "Fallo el test: Compilation failure`n[INFO] BUILD FAILURE")) {
      $res = Get-ResultadoMaven -Ejecucion ([pscustomobject]@{ Codigo = 1; Texto = $t; Agotado = $false; Inicio = $inicio }) -Repo $r
      Igual ('un test rojo con ese texto es FALLA: ' + ($t -replace "`n", ' / ')) 'FALLA' $res.Estado
    }
    $reales = @(
      "[ERROR] COMPILATION ERROR : `n[ERROR] /x/A.java:[3,5] cannot find symbol",
      "[ERROR] Failed to execute goal org.apache.maven.plugins:maven-compiler-plugin:3.11.0:compile (default-compile) on project x: Compilation failure",
      "[ERROR] /x/src/A.java:[3,5] cannot find symbol",
      "[ERROR] Failed to execute goal x: Compilation failure")
    foreach ($t in $reales) {
      $res = Get-ResultadoMaven -Ejecucion ([pscustomobject]@{ Codigo = 1; Texto = $t; Agotado = $false; Inicio = $inicio }) -Repo $r
      Igual ('un error de compilacion de Maven es NO_COMPILA: ' + ($t -replace "`n", ' / ')) 'NO_COMPILA' $res.Estado
    }
  }

  'MVN-08 un informe de Surefire ilegible o vacio impide el veredicto PASA' = {
    $esc = Nuevo-Escenario
    $r = Join-Ruta $esc.Raiz 'repo-i'
    Escribe $r 'target/surefire-reports/TEST-p.A.xml' $informeVerde
    [System.IO.File]::WriteAllBytes((Join-Ruta $r 'target/surefire-reports/TEST-p.B.xml'), (New-Object 'byte[]' 0))
    $ej = [pscustomobject]@{ Codigo = 0; Texto = 'BUILD SUCCESS'; Agotado = $false; Inicio = [DateTime]::UtcNow.AddSeconds(-30) }
    $res = Get-ResultadoMaven -Ejecucion $ej -Repo $r
    Comprueba 'con un informe vacio no hay PASA' ($res.Estado -ne 'PASA') $res.Estado
    Comprueba 'el informe vacio se nombra en el resumen' ($res.Resumen -match 'TEST-p\.B\.xml') $res.Resumen
    $r2 = Join-Ruta $esc.Raiz 'repo-i2'
    Escribe $r2 'target/surefire-reports/TEST-p.A.xml' $informeVerde
    $res2 = Get-ResultadoMaven -Ejecucion $ej -Repo $r2
    Igual 'y con todos los informes legibles, PASA' 'PASA' $res2.Estado
    Escribe $r2 'target/surefire-reports/TEST-p.C.xml' '<testsuite><testcase'
    Comprueba 'un XML roto tampoco da PASA' ((Get-ResultadoMaven -Ejecucion $ej -Repo $r2).Estado -ne 'PASA')
  }

  'SUR-01 cuenta pasa, falla, error y saltado, con mensaje y traza' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-Juguete $esc
    $traza = (@('x.Fallo: boom') + (1..29 | ForEach-Object { '    at paquete.Clase.metodo' + $_ + '(Clase.java:' + $_ + ')' })) -join "`n"
    $xml = Get-XmlSurefire 'pa.CuentaTest' @(
      @{ n = 'a'; e = 'pasa' }, @{ n = 'b'; e = 'pasa' }, @{ n = 'c'; e = 'falla'; m = 'boom'; t = $traza },
      @{ n = 'd'; e = 'error'; m = 'java.lang.IllegalStateException: mal'; t = 'java.lang.IllegalStateException: mal' }, @{ n = 'e'; e = 'saltado' })
    Escribe $repo 'target/surefire-reports/TEST-pa.CuentaTest.xml' $xml
    $r = Read-Surefire -Repo $repo
    Igual 'Total' 5 $r.Total
    Igual 'Ejecutados' 4 $r.Ejecutados
    Igual 'Fallos' 1 $r.Fallos
    Igual 'Errores' 1 $r.Errores
    Igual 'Saltados' 1 $r.Saltados
    Igual 'Ilegibles' 0 @($r.Ilegibles).Count
    $c = @($r.Casos | Where-Object { $_.Nombre -eq 'c' })[0]
    Igual 'estado falla' 'falla' $c.Estado
    Igual 'clase' 'pa.CuentaTest' $c.Clase
    Igual 'mensaje' 'boom' $c.Mensaje
    Igual 'la traza se corta en 20 lineas' 20 @(Get-Lineas $c.Traza).Count
    Comprueba 'la traza empieza por la excepcion' ($c.Traza -match '^x.Fallo: boom')
    Igual 'estado error' 'error' (@($r.Casos | Where-Object { $_.Nombre -eq 'd' })[0]).Estado
    Igual 'estado saltado' 'saltado' (@($r.Casos | Where-Object { $_.Nombre -eq 'e' })[0]).Estado
    Igual 'estado pasa' 'pasa' (@($r.Casos | Where-Object { $_.Nombre -eq 'a' })[0]).Estado
    $vacio = Read-Surefire -Repo (Nuevo-Juguete $esc 'repo2')
    Igual 'sin informes, Total 0' 0 $vacio.Total
  }

  'SUR-02 con -Desde un informe anterior no cuenta' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-Juguete $esc
    Escribe $repo 'target/surefire-reports/TEST-viejo.xml' (Get-XmlSurefire 'pa.ViejoTest' @(@{ n = 'a'; e = 'falla'; m = 'x'; t = 'x' }))
    Escribe $repo 'target/surefire-reports/TEST-nuevo.xml' (Get-XmlSurefire 'pa.NuevoTest' @(@{ n = 'b'; e = 'pasa' }))
    [System.IO.File]::SetLastWriteTimeUtc((Join-Ruta $repo 'target/surefire-reports/TEST-viejo.xml'), [DateTime]::UtcNow.AddHours(-2))
    $corte = [DateTime]::UtcNow.AddHours(-1)
    $r = Read-Surefire -Repo $repo -Desde $corte
    Igual 'solo cuenta el nuevo' 1 $r.Total
    Igual 'y no hay fallos' 0 $r.Fallos
    Igual 'sin -Desde cuentan los dos' 2 (Read-Surefire -Repo $repo).Total
    $justo = Join-Ruta $repo 'target/surefire-reports/TEST-justo.xml'
    Escribe $repo 'target/surefire-reports/TEST-justo.xml' (Get-XmlSurefire 'pa.JustoTest' @(@{ n = 'c'; e = 'pasa' }))
    [System.IO.File]::SetLastWriteTimeUtc($justo, $corte.AddSeconds(-1))
    Igual 'un informe 1 s anterior entra por la tolerancia de 2 s' 2 (Read-Surefire -Repo $repo -Desde $corte).Total
    [System.IO.File]::SetLastWriteTimeUtc($justo, $corte.AddSeconds(-5))
    Igual 'uno 5 s anterior no entra' 1 (Read-Surefire -Repo $repo -Desde $corte).Total
  }

  'SUR-03 un XML roto o vacio va a Ilegibles y una DTD externa no se resuelve' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-Juguete $esc
    Escribe $esc.Raiz 'secreto.txt' 'SECRETO-XXE-12345'
    $url = ([System.Uri](Join-Path $esc.Raiz 'secreto.txt')).AbsoluteUri
    $dtd = '<?xml version="1.0"?><!DOCTYPE testsuite [<!ENTITY xxe SYSTEM "' + $url + '">]><testsuite name="x"><testcase name="&xxe;" classname="X"/></testsuite>'
    Escribe $repo 'target/surefire-reports/TEST-roto.xml' '<testsuite name="x"><testcase name="a" classname="X">'
    Escribe $repo 'target/surefire-reports/TEST-vacio.xml' ''
    Escribe $repo 'target/surefire-reports/TEST-dtd.xml' $dtd
    Escribe $repo 'target/surefire-reports/TEST-bueno.xml' (Get-XmlSurefire 'pa.BuenoTest' @(@{ n = 'a'; e = 'pasa' }))
    $r = Read-Surefire -Repo $repo
    Igual 'tres ilegibles' 3 @($r.Ilegibles).Count
    Comprueba 'los nombra' ((@($r.Ilegibles) -join ' ') -match 'TEST-roto.xml' -and (@($r.Ilegibles) -join ' ') -match 'TEST-vacio.xml' -and (@($r.Ilegibles) -join ' ') -match 'TEST-dtd.xml') (@($r.Ilegibles) -join ' ')
    Igual 'y el bueno se lee igual' 1 $r.Total
    Comprueba 'el contenido del fichero externo no sale en ninguna parte' ((ConvertTo-Json -Depth 5 $r) -notmatch 'SECRETO-XXE')
  }

  'SUR-04 un repo multimodulo con informes de surefire y de failsafe' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-Juguete $esc
    Escribe $repo 'mod-a/target/surefire-reports/TEST-pa.ATest.xml' (Get-XmlSurefire 'pa.ATest' @(@{ n = 'a1'; e = 'pasa' }, @{ n = 'a2'; e = 'pasa' }))
    Escribe $repo 'mod-b/sub/target/failsafe-reports/TEST-pb.BIT.xml' (Get-XmlSurefire 'pb.BIT' @(@{ n = 'b1'; e = 'falla'; m = 'x'; t = 'x' }))
    Escribe $repo 'mod-a/target/surefire-reports/otro.xml' 'no es un informe'
    Escribe $repo 'node_modules/p/target/surefire-reports/TEST-no.xml' (Get-XmlSurefire 'no.NoTest' @(@{ n = 'n'; e = 'pasa' }))
    Escribe $repo '.git/target/surefire-reports/TEST-git.xml' (Get-XmlSurefire 'no.GitTest' @(@{ n = 'n'; e = 'pasa' }))
    Actualiza-Config $esc @{ DirTrabajo = (Join-Ruta $repo '.trabajo') }
    Escribe $repo '.trabajo/run/target/surefire-reports/TEST-w.xml' (Get-XmlSurefire 'no.WorkTest' @(@{ n = 'n'; e = 'pasa' }))
    $r = Read-Surefire -Repo $repo
    Igual 'cuenta los dos modulos' 3 $r.Total
    Igual 'y el fallo de failsafe' 1 $r.Fallos
    Igual 'sin ilegibles (solo lee TEST-*.xml)' 0 @($r.Ilegibles).Count
    Comprueba 'salta node_modules, .git y la carpeta de trabajo' (@($r.Casos | Where-Object { $_.Clase -like 'no.*' }).Count -eq 0)
  }

  'SUR-05 los recorridos no siguen enlaces simbolicos a carpetas' = {
    $esc = Nuevo-Escenario
    $r = Join-Ruta $esc.Raiz 'repo-s'
    Escribe $r 'target/surefire-reports/TEST-a.xml' (Get-XmlSurefire 'p.A' @(@{ n = 't'; e = 'pasa' }))
    Nuevo-Enlace (Join-Ruta $r 'lazo') $r
    $i = Read-Surefire -Repo $r
    Igual 'el informe se cuenta una sola vez' 1 $i.Total
  }

  'SUR-06 una carpeta que no se puede listar va a Ilegibles y no da 9' = {
    Omitir-SiLeeTodo
    $esc = Nuevo-Escenario
    $r = Join-Ruta $esc.Raiz 'repo-c'
    Escribe $r 'target/surefire-reports/TEST-a.xml' (Get-XmlSurefire 'p.A' @(@{ n = 't'; e = 'pasa' }))
    $cerrada = Join-Ruta $r 'cerrada'
    [void](New-Item -ItemType Directory -Path $cerrada -Force)
    Pon-Permisos '000' $cerrada
    try {
      $c = Codigo-De { [void](Read-Surefire -Repo $r) }
      $i = $null
      if ($c -eq 'sin-error') { $i = Read-Surefire -Repo $r }
    }
    finally { Pon-Permisos '755' $cerrada }
    Igual 'no da error' 'sin-error' $c
    if ($null -ne $i) {
      Igual 'el informe bueno se lee' 1 $i.Total
      Comprueba 'la carpeta cerrada va a Ilegibles' (@($i.Ilegibles | Where-Object { $_ -match 'cerrada' }).Count -eq 1) (@($i.Ilegibles) -join ' | ')
    }
  }

  'SUR-07 Read-Surefire da los errors y failures de cada suite, tambien de las anidadas' = {
    $esc = Nuevo-Escenario
    $r = Join-Ruta $esc.Raiz 'repo-s'
    $roja = '<?xml version="1.0" encoding="UTF-8"?>' + "`n" + '<testsuite name="p.Roja" tests="1" errors="1" failures="2"><testcase name="a" classname="p.Roja"/></testsuite>' + "`n"
    $anidada = '<?xml version="1.0" encoding="UTF-8"?>' + "`n" + '<testsuites><testsuite name="p.Dentro" tests="1" errors="0" failures="3"><testcase name="b" classname="p.Dentro"/></testsuite></testsuites>' + "`n"
    Escribe $r 'target/surefire-reports/TEST-p.Roja.xml' $roja
    Escribe $r 'target/surefire-reports/TEST-p.Dentro.xml' $anidada
    Escribe $r 'target/surefire-reports/TEST-p.A.xml' $informeVerde
    $s = Read-Surefire -Repo $r
    $suites = @($s.Suites | Sort-Object Clase)
    Igual 'tres suites' 3 $suites.Count
    Igual 'las clases' 'com.ejemplo.CalculadoraTest|p.Dentro|p.Roja' ((@($suites | ForEach-Object { $_.Clase })) -join '|')
    $roj = @($suites | Where-Object { $_.Clase -eq 'p.Roja' })[0]
    Igual 'errors de p.Roja' 1 $roj.Errores
    Igual 'failures de p.Roja' 2 $roj.Fallos
    $den = @($suites | Where-Object { $_.Clase -eq 'p.Dentro' })[0]
    Igual 'failures de la suite anidada' 3 $den.Fallos
    $verde = @($suites | Where-Object { $_.Clase -eq 'com.ejemplo.CalculadoraTest' })[0]
    Igual 'una suite sin atributos: errors 0' 0 $verde.Errores
    Igual 'una suite sin atributos: failures 0' 0 $verde.Fallos
    Igual 'los casos verdes siguen sin fallos' 0 ($s.Fallos + $s.Errores)
    [System.IO.File]::SetLastWriteTimeUtc((Join-Ruta $r 'target/surefire-reports/TEST-p.Roja.xml'), [DateTime]::UtcNow.AddHours(-2))
    $recientes = Read-Surefire -Repo $r -Desde ([DateTime]::UtcNow.AddMinutes(-5))
    Igual 'con -Desde, la suite de un informe viejo no esta' 0 @($recientes.Suites | Where-Object { $_.Clase -eq 'p.Roja' }).Count
  }

  'MVN-09 Get-ResultadoMaven da los informes ilegibles en Ilegibles' = {
    $esc = Nuevo-Escenario
    $r = Join-Ruta $esc.Raiz 'repo-il'
    Escribe $r 'target/surefire-reports/TEST-p.A.xml' $informeVerde
    [System.IO.File]::WriteAllBytes((Join-Ruta $r 'target/surefire-reports/TEST-p.B.xml'), (New-Object 'byte[]' 0))
    $ej = [pscustomobject]@{ Codigo = 0; Texto = 'BUILD SUCCESS'; Agotado = $false; Inicio = [DateTime]::UtcNow.AddSeconds(-30) }
    $res = Get-ResultadoMaven -Ejecucion $ej -Repo $r
    Igual 'SIN_TESTS' 'SIN_TESTS' $res.Estado
    Igual 'Ilegibles nombra el informe vacio' 'target/surefire-reports/TEST-p.B.xml' (@($res.Ilegibles) -join '|')
    $r2 = Join-Ruta $esc.Raiz 'repo-il2'
    [void][System.IO.Directory]::CreateDirectory($r2)
    $res2 = Get-ResultadoMaven -Ejecucion $ej -Repo $r2
    Igual 'sin informes: SIN_TESTS' 'SIN_TESTS' $res2.Estado
    Igual 'sin informes: Ilegibles vacio' 0 @($res2.Ilegibles).Count
  }

  'FIR-01 el mismo fallo con otra linea, otra ruta y otra hora da la misma firma' = {
    $esc = Nuevo-Escenario
    $r1 = Join-Ruta $esc.Raiz 'uno/repo'
    $r2 = Join-Ruta $esc.Raiz 'otro/distinto/repo'
    $a = @(
      "[ERROR] $r1/src/main/java/pa/Clase.java:[10,5] cannot find symbol", '[ERROR]   symbol:   method foo()',
      'pa.ClaseTest#prueba: expected 5 but was -1 at 2026-01-01T10:00:00Z', 'at pa.ClaseTest.prueba(ClaseTest.java:12)',
      'Time elapsed: 0.5 s', ('objeto@1a2b3c4d5 y 0x7f00aa y ' + $r1))
    $b = @(
      "[ERROR] $r2/src/main/java/pa/Clase.java:[77,19] cannot find symbol", '[ERROR]   symbol:   method foo()',
      'pa.ClaseTest#prueba: expected 5 but was -1 at 2027-12-31 23:59:59', 'at pa.ClaseTest.prueba(ClaseTest.java:99)',
      'Time elapsed: 12.75 sec', ('objeto@99ffeeaa y 0x1234 y ' + $r2))
    $fa = Get-FirmaFallo -Lineas $a -Repo $r1
    $fb = Get-FirmaFallo -Lineas $b -Repo $r2
    Comprueba 'son 64 hex en minusculas' ($fa -cmatch '^[0-9a-f]{64}$') $fa
    Igual 'misma firma' $fa $fb
    Igual 'el orden y los duplicados no cuentan' $fa (Get-FirmaFallo -Lineas (@($a[3], $a[0], $a[5], $a[1], $a[2], $a[4], $a[0])) -Repo $r1)
    Igual 'los espacios repetidos no cuentan' $fa (Get-FirmaFallo -Lineas @($a | ForEach-Object { '  ' + ($_ -replace ' ', '   ') + ' ' }) -Repo $r1)
  }

  'FIR-02 otra excepcion u otro test da otra firma' = {
    $esc = Nuevo-Escenario
    $r = Join-Ruta $esc.Raiz 'repo'
    $base = @('pa.ClaseTest#prueba: expected 5 but was -1', 'at pa.ClaseTest.prueba(ClaseTest.java:12)')
    $f0 = Get-FirmaFallo -Lineas $base -Repo $r
    Comprueba 'otro mensaje' ($f0 -ne (Get-FirmaFallo -Lineas @('pa.ClaseTest#prueba: expected 6 but was -1', $base[1]) -Repo $r))
    Comprueba 'otro test' ($f0 -ne (Get-FirmaFallo -Lineas @('pa.ClaseTest#otra: expected 5 but was -1', $base[1]) -Repo $r))
    Comprueba 'otra clase en la traza' ($f0 -ne (Get-FirmaFallo -Lineas @($base[0], 'at pa.OtraTest.prueba(OtraTest.java:12)') -Repo $r))
    Comprueba 'otra linea de mas' ($f0 -ne (Get-FirmaFallo -Lineas ($base + 'at pa.Mas.x(Mas.java:1)') -Repo $r))
    Comprueba 'otro simbolo de compilacion' ((Get-FirmaFallo -Lineas @('[ERROR] A.java:[1,2] cannot find symbol', '[ERROR]   symbol:   method a()') -Repo $r) -ne (Get-FirmaFallo -Lineas @('[ERROR] A.java:[1,2] cannot find symbol', '[ERROR]   symbol:   method b()') -Repo $r))
  }

  'FIR-03 la letra de unidad de Windows no cambia la firma: c:\ y C:\ dan lo mismo' = {
    Igual 'raiz con c: y linea con C:' '<repo>\src\A.java:[3,5]' (ConvertTo-LineaSinRaiz -Linea 'C:\work\repo\src\A.java:[3,5]' -Raiz 'c:\work\repo')
    Igual 'raiz con C: y linea con c: y /' '<repo>/src/A.java' (ConvertTo-LineaSinRaiz -Linea 'c:/work/repo/src/A.java' -Raiz 'C:\work\repo')
    Igual 'una raiz de Linux sigue distinguiendo mayusculas' '/Work/repo/src/A.java' (ConvertTo-LineaSinRaiz -Linea '/Work/repo/src/A.java' -Raiz '/work/repo')
    Igual 'y la quita cuando coincide' '<repo>/src/A.java' (ConvertTo-LineaSinRaiz -Linea '/work/repo/src/A.java' -Raiz '/work/repo')
  }

  'LCL-01 las lineas clave de FALLA y NO_COMPILA: relativas, filtradas y como mucho 40' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-Juguete $esc
    $env:FALSO_MVN = 'juzga'
    $ej = Invoke-Maven -Repo $repo -Argumentos @('-B', 'test') -Log (Join-Ruta $esc.Raiz 'logs/r.log')
    $res = Get-ResultadoMaven -Ejecucion $ej -Repo $repo
    Igual 'el juguete roto es FALLA' 'FALLA' $res.Estado
    $l = @(Get-LineasClave -Resultado $res -Repo $repo)
    Igual 'FALLA: la linea del caso' 'com.ejemplo.CalculadoraTest#sumaDosNumeros: expected: <5> but was: <-1>' $l[0]
    Comprueba 'FALLA: el marco de la clase del usuario' ($l -contains 'at com.ejemplo.CalculadoraTest.sumaDosNumeros(CalculadoraTest.java:9)') ($l -join ' / ')
    Comprueba 'FALLA: sin marcos de junit ni de java' (@($l | Where-Object { $_ -match 'org\.junit|java\.base|opentest4j' }).Count -eq 0) ($l -join ' / ')
    # 60 casos rojos: como mucho 40 lineas, o las de -Max
    $casos = @(1..60 | ForEach-Object { @{ n = 'prueba' + $_; e = 'falla'; m = ('mensaje largo ' + ('x' * 500)); t = ('x.Fallo: ' + $_ + "`n    at pa.Clase.m(Clase.java:" + $_ + ')') } })
    $repo2 = Nuevo-Juguete $esc 'repo2'
    Escribe $repo2 'target/surefire-reports/TEST-pa.Muchos.xml' (Get-XmlSurefire 'pa.Muchos' $casos)
    $falsa = [pscustomobject]@{ Codigo = 1; Texto = ''; Agotado = $false; Inicio = [DateTime]::UtcNow.AddMinutes(-1) }
    $res2 = Get-ResultadoMaven -Ejecucion $falsa -Repo $repo2
    $m = @(Get-LineasClave -Resultado $res2 -Repo $repo2)
    Igual '60 rojos: 40 lineas' 40 $m.Count
    Igual 'con -Max 5: 5' 5 @(Get-LineasClave -Resultado $res2 -Repo $repo2 -Max 5).Count
    Comprueba 'el mensaje se corta a 300 caracteres' ($m[0].Length -le ('pa.Muchos#prueba1: ').Length + 300) "$($m[0].Length)"
    # NO_COMPILA
    $repo3 = Nuevo-Juguete $esc 'repo3'
    Escribe $repo3 'src/main/java/com/ejemplo/Calculadora.java' ((Lee $repo3 'src/main/java/com/ejemplo/Calculadora.java') + "// ERROR_COMPILA`n")
    $ej3 = Invoke-Maven -Repo $repo3 -Argumentos @('-B', 'test') -Log (Join-Ruta $esc.Raiz 'logs/c.log')
    $res3 = Get-ResultadoMaven -Ejecucion $ej3 -Repo $repo3
    Igual 'NO_COMPILA' 'NO_COMPILA' $res3.Estado
    $n = @(Get-LineasClave -Resultado $res3 -Repo $repo3)
    Igual 'NO_COMPILA: la ruta es relativa' '[ERROR] src/main/java/com/ejemplo/Calculadora.java:[5,9] cannot find symbol' $n[0]
    Comprueba 'NO_COMPILA: lleva symbol y location' (($n -join "`n") -match 'symbol:' -and ($n -join "`n") -match 'location:')
    Comprueba 'NO_COMPILA: ninguna ruta absoluta' (@($n | Where-Object { $_ -like "*$repo3*" }).Count -eq 0)
    # FALLO_BUILD y TIEMPO
    # El informe de la primera ejecucion es de hace pocos segundos y entra por la tolerancia de 2 s: se borra para que no cuente.
    Remove-Item -LiteralPath (Join-Ruta $repo 'target') -Recurse -Force
    $env:FALSO_MVN = 'certificado'
    $ej4 = Invoke-Maven -Repo $repo -Argumentos @('-B', 'test') -Log (Join-Ruta $esc.Raiz 'logs/f.log')
    $res4 = Get-ResultadoMaven -Ejecucion $ej4 -Repo $repo
    $f = @(Get-LineasClave -Resultado $res4 -Repo $repo)
    Comprueba 'FALLO_BUILD: dice la categoria' ($f[0] -match 'certificado') ($f -join ' / ')
    Comprueba 'FALLO_BUILD: como mucho la categoria y 10 lineas de error' ($f.Count -le 11 -and $f.Count -ge 2) "$($f.Count)"
    $env:FALSO_MVN = 'dormido'
    Actualiza-Config $esc @{ MinutosMaven = 0.04 }
    $ej5 = Invoke-Maven -Repo $repo -Argumentos @('-B', 'test') -Log (Join-Ruta $esc.Raiz 'logs/t.log')
    $res5 = Get-ResultadoMaven -Ejecucion $ej5 -Repo $repo
    Igual 'TIEMPO' 'TIEMPO' $res5.Estado
    Igual 'TIEMPO: el texto' 'Maven no termino en 0.04 min' (@(Get-LineasClave -Resultado $res5 -Repo $repo))[0]
    Igual 'un build que pasa no tiene lineas clave' 0 @(Get-LineasClave -Resultado ([pscustomobject]@{ Estado = 'PASA'; Categoria = ''; Informe = $null; Resumen = ''; Texto = '' }) -Repo $repo).Count
  }

  'JUG-01 el repo de juguete tiene 1 commit, la rama main, el arbol limpio y la marca' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-Juguete $esc
    Igual 'un commit' '1' (Invoke-Git -Repo $repo -Argumentos @('rev-list', '--count', 'HEAD')).Salida.Trim()
    Igual 'rama main' 'main' (Get-RamaActual -Repo $repo)
    Igual 'arbol limpio' '' (Invoke-Git -Repo $repo -Argumentos @('status', '--porcelain')).Salida.Trim()
    Comprueba 'la marca' (Test-Path -LiteralPath (Join-Ruta $repo '.git/kit-juguete'))
    Igual 'autor' 'kit' (Invoke-Git -Repo $repo -Argumentos @('log', '-1', '--format=%an')).Salida.Trim()
    Igual 'correo' 'kit@example.invalid' (Invoke-Git -Repo $repo -Argumentos @('log', '-1', '--format=%ae')).Salida.Trim()
    Igual 'sin firma' 'false' (Invoke-Git -Repo $repo -Argumentos @('config', '--get', 'commit.gpgsign')).Salida.Trim()
    Igual 'mensaje' 'inicial' (Invoke-Git -Repo $repo -Argumentos @('log', '-1', '--format=%s')).Salida.Trim()
    Comprueba 'lleva el fallo a - b' ((Lee $repo 'src/main/java/com/ejemplo/Calculadora.java') -match 'return a - b;')
    Comprueba 'lleva el test' (Test-Path -LiteralPath (Join-Ruta $repo 'src/test/java/com/ejemplo/CalculadoraTest.java'))
    Comprueba 'la version de Java por defecto en el pom' ((Lee $repo 'pom.xml') -match '>17<')
    Comprueba 'el pom no deja marcas sin sustituir' ((Lee $repo 'pom.xml') -notmatch '\{\{')
    $r21 = Nuevo-Juguete $esc 'repo21' 21
    Comprueba 'con -Java 21 el pom dice 21' ((Lee $r21 'pom.xml') -match '>21<')
    $ficheros = @((Invoke-Git -Repo $repo -Argumentos @('ls-files')).Salida -split "`n" | Where-Object { $_ })
    Igual 'comitea solo pom.xml y src' 'pom.xml|src/main/java/com/ejemplo/Calculadora.java|src/test/java/com/ejemplo/CalculadoraTest.java' ($ficheros -join '|')
    Escribe $repo 'target/x.class' 'x'
    Igual 'target/ no ensucia el arbol' '' (Invoke-Git -Repo $repo -Argumentos @('status', '--porcelain')).Salida.Trim()
  }

  'JUG-02 una carpeta con ficheros o fuera de -Raiz da 9; add -A da 9' = {
    $esc = Nuevo-Escenario
    $ocupada = Join-Path $esc.Raiz 'ocupada'
    [void](New-Item -ItemType Directory -Path $ocupada -Force)
    Escribe $ocupada 'a.txt' 'x'
    Igual 'una carpeta con ficheros da 9' 9 (Codigo-De { New-RepoJuguete -Dir $ocupada -Raiz $esc.Raiz })
    Comprueba 'y no deja un .git' (-not (Test-Path -LiteralPath (Join-Ruta $ocupada '.git')))
    Igual 'una carpeta fuera de -Raiz da 9' 9 (Codigo-De { New-RepoJuguete -Dir (Join-Path $esc.Raiz 'fuera') -Raiz $esc.Trabajo })
    Comprueba 'y no la crea' (-not (Test-Path -LiteralPath (Join-Path $esc.Raiz 'fuera')))
    Igual 'una carpeta vacia ya existente vale' 'sin-error' (Codigo-De { $vacia = Join-Path $esc.Raiz 'vacia'; [void](New-Item -ItemType Directory -Path $vacia -Force); New-RepoJuguete -Dir $vacia -Raiz $esc.Raiz })
    $repo = Nuevo-Juguete $esc
    Escribe $repo 'a.txt' 'x'
    $prohibidas = @(
      @('add', '-A'), @('add', '.'), @('add', '--', '.'), @('add', '--', '*'), @('add', '--', '-A'), @('add', '--', '../fuera.txt'), @('add', '--'), @('add', 'a.txt'),
      @('commit'), @('commit', '-m', 'x', '--amend'), @('commit', '-m', 'x', '--no-verify'), @('commit', '-a', '-m', 'x'), @('push'), @('reset', '--hard'),
      @('checkout', '--', 'a.txt'), @('checkout', '-f', 'main'), @('config', 'core.hooksPath', 'x'), @('config', 'user.name'), @('branch', '-D', 'main'),
      @('update-ref', '-d', 'refs/heads/main'), @('update-ref', 'HEAD', 'HEAD'), @('remote', 'add', 'o', 'u'), @('fetch'), @('stash'), @())
    foreach ($p in $prohibidas) {
      Igual ('Invoke-GitJuguete ' + ($p -join ' ') + ' da 9') 9 (Codigo-De { Invoke-GitJuguete -Repo $repo -Raiz $esc.Raiz -Argumentos $p })
    }
    Igual 'el juguete sigue con 1 commit' '1' (Invoke-Git -Repo $repo -Argumentos @('rev-list', '--count', 'HEAD')).Salida.Trim()
    Igual 'y a.txt sin seguimiento' '?? a.txt' (Invoke-Git -Repo $repo -Argumentos @('status', '--porcelain')).Salida.Trim()
    $plano = Join-Path $esc.Raiz 'plano'
    [void](New-Item -ItemType Directory -Path $plano -Force)
    [void](Invoke-GitJuguete -Repo $plano -Raiz $esc.Raiz -Argumentos @('init', '-q'))
    Igual 'un repo sin la marca no se toca' 9 (Codigo-De { Invoke-GitJuguete -Repo $plano -Raiz $esc.Raiz -Argumentos @('commit', '-q', '-m', 'x') })
    Igual 'un repo fuera de -Raiz no se toca' 9 (Codigo-De { Invoke-GitJuguete -Repo $repo -Raiz $esc.Trabajo -Argumentos @('checkout', '-q', 'main') })
    Igual 'las ordenes permitidas funcionan' 'sin-error' (Codigo-De {
        [void](Invoke-GitJuguete -Repo $repo -Raiz $esc.Raiz -Argumentos @('add', '--', 'a.txt'))
        [void](Invoke-GitJuguete -Repo $repo -Raiz $esc.Raiz -Argumentos @('commit', '-q', '-m', 'a'))
        [void](Invoke-GitJuguete -Repo $repo -Raiz $esc.Raiz -Argumentos @('checkout', '-q', '-b', 'otra'))
        [void](Invoke-GitJuguete -Repo $repo -Raiz $esc.Raiz -Argumentos @('checkout', '-q', 'main'))
        [void](Invoke-GitJuguete -Repo $repo -Raiz $esc.Raiz -Argumentos @('branch', 'tercera'))
        [void](Invoke-GitJuguete -Repo $repo -Raiz $esc.Raiz -Argumentos @('update-ref', 'refs/remotes/origin/main', 'HEAD'))
      })
  }

  'JUG-03 con GIT_DIR y la identidad de otro en el entorno, el juguete no toca ese repo y firma como kit' = {
    $esc = Nuevo-Escenario
    $otro = Nuevo-Juguete $esc 'otro'
    $refsAntes = Get-EstadoRefs -Repo $otro
    $configAntes = Lee $otro '.git/config'
    $listaAntes = (Invoke-Git -Repo $otro -Argumentos @('ls-files', '-s')).Salida
    $nuevo = Join-Path $esc.Raiz 'nuevo'
    $hostil = @{
      GIT_DIR = (Join-Ruta $otro '.git'); GIT_WORK_TREE = $otro
      GIT_AUTHOR_NAME = 'Ajeno Usuario'; GIT_AUTHOR_EMAIL = 'ajeno@example.invalid'; GIT_COMMITTER_NAME = 'Ajeno Usuario'; GIT_COMMITTER_EMAIL = 'ajeno@example.invalid'
    }
    $codigo = Con-Entorno $hostil { Codigo-De { New-RepoJuguete -Dir $nuevo -Raiz $esc.Raiz } }
    Igual 'New-RepoJuguete no da error' 'sin-error' $codigo
    $c = Compare-EstadoRefs -Antes $refsAntes -Despues (Get-EstadoRefs -Repo $otro)
    Igual 'el otro repo no mueve ningun ref' 0 @($c.RefsMovidas).Count
    Comprueba 'ni su indice' (-not $c.IndiceCambiado)
    Igual 'ni su config' $configAntes (Lee $otro '.git/config')
    Igual 'ni sus ficheros' $listaAntes (Invoke-Git -Repo $otro -Argumentos @('ls-files', '-s')).Salida
    Igual 'el otro repo sigue con 1 commit' '1' (Invoke-Git -Repo $otro -Argumentos @('rev-list', '--count', 'HEAD')).Salida.Trim()
    Comprueba 'el juguete nuevo tiene su .git' (Test-Path -LiteralPath (Join-Ruta $nuevo '.git/kit-juguete'))
    if (Test-Path -LiteralPath (Join-Ruta $nuevo '.git/kit-juguete')) {
      Igual 'autor y commiter del juguete' 'kit|kit|kit@example.invalid|kit@example.invalid' ((Invoke-Git -Repo $nuevo -Argumentos @('log', '-1', '--format=%an|%cn|%ae|%ce')).Salida.Trim())
      Igual 'el juguete tiene su commit' '1' (Invoke-Git -Repo $nuevo -Argumentos @('rev-list', '--count', 'HEAD')).Salida.Trim()
    }
  }

  'JUG-04 la configuracion global del usuario (hooks y excludes) no entra en el juguete' = {
    $esc = Nuevo-Escenario
    $hooks = Join-Ruta $esc.Raiz 'hooks-hostiles'
    $marca = Join-Ruta $esc.Raiz 'hook-marca.txt'
    Escribe $hooks 'post-commit' ("#!/bin/sh`necho hook > '" + $marca.Replace('\', '/') + "'`n")
    if (-not (Test-EsWindows)) { Pon-Permisos '+x' (Join-Ruta $hooks 'post-commit') }
    Escribe $esc.Raiz 'ignora-todo' "src/`n*.xml`n"
    Escribe $esc.Raiz 'gitconfig-hostil' ("[core]`n`thooksPath = " + $hooks.Replace('\', '/') + "`n`texcludesFile = " + (Join-Ruta $esc.Raiz 'ignora-todo').Replace('\', '/') + "`n[user]`n`tname = Ajeno Usuario`n`temail = ajeno@example.invalid`n")
    $nuevo = Join-Path $esc.Raiz 'nuevo'
    $codigo = Con-Entorno @{ GIT_CONFIG_GLOBAL = (Join-Ruta $esc.Raiz 'gitconfig-hostil'); GIT_CONFIG_NOSYSTEM = '1' } { Codigo-De { New-RepoJuguete -Dir $nuevo -Raiz $esc.Raiz } }
    Igual 'New-RepoJuguete no da error' 'sin-error' $codigo
    Comprueba 'el hook global no se ejecuto' (-not (Test-Path -LiteralPath $marca))
    if (Test-Path -LiteralPath (Join-Ruta $nuevo '.git/kit-juguete')) {
      $ficheros = @((Invoke-Git -Repo $nuevo -Argumentos @('ls-files')).Salida -split "`n" | Where-Object { $_ })
      Igual 'el excludes global no quito src del commit' 'pom.xml|src/main/java/com/ejemplo/Calculadora.java|src/test/java/com/ejemplo/CalculadoraTest.java' ($ficheros -join '|')
    }
    else { Comprueba 'el juguete existe' $false }
  }

  'TOD-01 con todo en verde sale con 0 y la linea PRUEBAS exacta' = {
    $esc = Nuevo-Escenario -ConTests
    $todo = Nuevo-KitTodo $esc @('verde')
    $r = Lanzar $todo @('-Dir', (Join-Ruta $esc.Raiz 'todo')) 120
    Igual 'sale con 0' 0 $r.Codigo
    $ultima = @(Get-Lineas $r.Texto)[-1]
    Igual 'la linea PRUEBAS' ('PRUEBAS: 2 bien, 0 mal, 0 omitidas (PowerShell ' + $PSVersionTable.PSVersion.ToString() + ' ' + $PSVersionTable.PSEdition + ')') $ultima
    Comprueba 'la tabla nombra el banco' ($r.Texto -match 'probar-verde.ps1')
    Comprueba 'no se corre a si mismo' ($r.Texto -notmatch 'probar-todo.ps1:')
  }

  'TOD-02 un banco con un caso rojo: sale con 1 y dice el ID' = {
    $esc = Nuevo-Escenario -ConTests
    $todo = Nuevo-KitTodo $esc @('verde', 'rojo')
    $r = Lanzar $todo @('-Dir', (Join-Ruta $esc.Raiz 'todo')) 120
    Igual 'sale con 1' 1 $r.Codigo
    Comprueba 'dice el ID del caso rojo' ($r.Texto -match 'FALLA ROJ-02') $r.Texto
    Comprueba 'cuenta 3 bien y 1 mal' ($r.Texto -match 'PRUEBAS: 3 bien, 1 mal, 0 omitidas') $r.Texto
    $solo = Lanzar $todo @('-Dir', (Join-Ruta $esc.Raiz 'todo2'), '-Solo', 'AAA-01') 120
    Igual '-Solo deja fuera el banco rojo' 0 $solo.Codigo
    Comprueba '-Solo corre solo ese caso' ($solo.Texto -match 'PRUEBAS: 1 bien, 0 mal, 0 omitidas') $solo.Texto
  }

  'TOD-03 una llamada a copilot por nombre llega a la cuna con 97' = {
    $esc = Nuevo-Escenario -ConTests
    $todo = Nuevo-KitTodo $esc @('cuna')
    $r = Lanzar $todo @('-Dir', (Join-Ruta $esc.Raiz 'todo')) 120
    Igual 'el banco de la cuna sale con 0' 0 $r.Codigo
    Comprueba 'las tres cunas contestan' ($r.Texto -match 'PRUEBAS: 1 bien, 0 mal, 0 omitidas') $r.Texto
  }
  'TOD-04 un banco con un caso rojo cuyo detalle trae un RESUMEN ajeno: cuenta su mal y sale con 1' = {
    $esc = Nuevo-Escenario -ConTests
    $todo = Nuevo-KitTodo $esc @()
    Escribe $esc.Kit 'tests/probar-detalle.ps1' (@(
        'param([string]$Dir = '''', [string]$Solo = '''', [switch]$Conservar)',
        '. (Join-Path $PSScriptRoot ''comun-pruebas.ps1'')',
        '$casos = [ordered]@{',
        '  ''DET-01 falla con un RESUMEN ajeno en su detalle'' = { Comprueba ''ajeno'' $false ''RESUMEN otro.ps1: 9 bien, 0 mal, 0 omitidas'' }',
        '}',
        'Invoke-Banco $casos') -join "`n")
    $r = Lanzar $todo @('-Dir', (Join-Ruta $esc.Raiz 'todo')) 120
    Igual 'sale con 1' 1 $r.Codigo
    Comprueba 'cuenta 0 bien y 1 mal' ($r.Texto -match 'PRUEBAS: 0 bien, 1 mal, 0 omitidas') $r.Texto
  }

  'TOD-05 un banco que sale con un codigo distinto de 0 cuenta como mal aunque su RESUMEN diga 0 mal' = {
    $esc = Nuevo-Escenario -ConTests
    $todo = Nuevo-KitTodo $esc @()
    Escribe $esc.Kit 'tests/probar-cae.ps1' (@('Write-Host ''RESUMEN probar-cae.ps1: 3 bien, 0 mal, 0 omitidas''', 'exit 7') -join "`n")
    $r = Lanzar $todo @('-Dir', (Join-Ruta $esc.Raiz 'todo')) 120
    Igual 'sale con 1' 1 $r.Codigo
    Comprueba 'cuenta 3 bien y 1 mal' ($r.Texto -match 'PRUEBAS: 3 bien, 1 mal, 0 omitidas') $r.Texto
    Comprueba 'dice que salio con el codigo 7' ($r.Texto -match 'FALLA probar-cae\.ps1[^\r\n]*7') $r.Texto
  }

  'TOD-06 -Dir sobre una carpeta que ya existe no borra lo que habia' = {
    $esc = Nuevo-Escenario -ConTests
    $todo = Nuevo-KitTodo $esc @('verde')
    $mio = Join-Ruta $esc.Raiz 'mio'
    [void](New-Item -ItemType Directory -Path $mio -Force)
    Escribe $mio 'mio.txt' 'del usuario'
    $r = Lanzar $todo @('-Dir', $mio) 120
    Igual 'probar-todo sale con 0' 0 $r.Codigo
    Comprueba 'el fichero del usuario sigue' (Test-Path -LiteralPath (Join-Ruta $mio 'mio.txt'))
    Igual 'y no deja nada mas' 1 @(Get-ChildItem -LiteralPath $mio -Force).Count
    $r2 = Lanzar (Join-Ruta $esc.Kit 'tests/probar-verde.ps1') @('-Dir', $mio) 120
    Igual 'un banco suelto sale con 0' 0 $r2.Codigo
    Comprueba 'y tampoco borra el fichero del usuario' (Test-Path -LiteralPath (Join-Ruta $mio 'mio.txt'))
    Igual 'ni deja nada mas' 1 @(Get-ChildItem -LiteralPath $mio -Force).Count
    $r3 = Lanzar $todo @('-Dir', $mio, '-Conservar') 120
    Igual 'con -Conservar sale con 0' 0 $r3.Codigo
    Comprueba 'con -Conservar el fichero sigue' (Test-Path -LiteralPath (Join-Ruta $mio 'mio.txt'))
    Comprueba 'y los ficheros de la tanda estan en una subcarpeta propia' (@(Get-ChildItem -LiteralPath $mio -Directory -Filter 'pruebas-*').Count -eq 1) (@(Get-ChildItem -LiteralPath $mio -Force | ForEach-Object { $_.Name }) -join ',')
    $nuevo = Join-Ruta $esc.Raiz 'nuevo'
    $r4 = Lanzar $todo @('-Dir', $nuevo, '-Conservar') 120
    Comprueba 'un -Dir que no existia se usa tal cual' ((Test-Path -LiteralPath (Join-Ruta $nuevo 'cunas')) -and (Test-Path -LiteralPath (Join-Ruta $nuevo 'probar-verde.log'))) (@(Get-ChildItem -LiteralPath $nuevo -Force | ForEach-Object { $_.Name }) -join ',')
  }

  'TOD-07 -Solo sin ningun caso que coincida sale con 1, lo dice y deja la linea PRUEBAS la ultima' = {
    $esc = Nuevo-Escenario -ConTests
    $todo = Nuevo-KitTodo $esc @('verde')
    $r = Lanzar $todo @('-Dir', (Join-Ruta $esc.Raiz 'todo'), '-Solo', 'ZZZ-99') 120
    Igual 'sale con 1' 1 $r.Codigo
    Comprueba 'dice el filtro que no coincide' ($r.Texto -match 'ZZZ-99') $r.Texto
    Comprueba 'la ultima linea es PRUEBAS con 0 casos' (@(Get-Lineas $r.Texto)[-1] -match '^PRUEBAS: 0 bien, 0 mal, 0 omitidas') (@(Get-Lineas $r.Texto)[-1])
  }
}

Invoke-Banco $casos
