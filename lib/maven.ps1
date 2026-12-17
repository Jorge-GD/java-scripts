# maven.ps1 - Maven: que ejecutable usar, los argumentos de un test, lanzarlo y juzgar el resultado. Solo ASCII.
# Maven siempre sale por Invoke-Proceso (con tope de tiempo y limpieza del arbol de procesos).

# El Maven del repo: MvnExe si esta puesto; si no mvnw (mvnw.cmd en Windows) solo si el repo tiene su
# .mvn/wrapper/maven-wrapper.properties; si no, mvn del PATH.
function Get-Mvn([string]$Repo) {
  $cfg = Get-ConfigActiva
  if ($cfg.MvnExe -ne '') { return $cfg.MvnExe }
  $nombre = 'mvnw'
  if (Test-EsWindows) { $nombre = 'mvnw.cmd' }
  $wrapper = Join-Path $Repo $nombre
  $propiedades = Join-Ruta $Repo '.mvn/wrapper/maven-wrapper.properties'
  if ((Test-Path -LiteralPath $wrapper -PathType Leaf) -and (Test-Path -LiteralPath $propiedades -PathType Leaf)) { return $wrapper }
  return 'mvn'
}

# Una especificacion de -Dtest valida: Clase, Clase#metodo (con * en el metodo) o una lista de hasta 20 separada por comas.
# Sin espacios, comillas, ; ni $, que un .cmd o un shell leerian como otra cosa.
function Test-EspecTest([string]$Test) {
  return ($Test -cmatch '^[A-Za-z_][\w.]*(#[\w*]+)?(,[A-Za-z_][\w.]*(#[\w*]+)?){0,19}\z')
}

# Los argumentos de Maven para correr unos tests: -B test -Dtest=<spec> y las dos opciones de no fallar si no hay tests,
# despues -o (MavenOffline), -pl <modulo> -am y por ultimo MavenArgsExtra. Una especificacion o un modulo malos dan el codigo 2.
function Get-ArgsTest([string]$Test, [string]$Modulo = '') {
  $cfg = Get-ConfigActiva
  if (-not (Test-EspecTest -Test $Test)) {
    New-ErrorKit -Codigo 2 -Mensaje ('La especificacion de test no vale: ' + $Test + '. Usa Clase, Clase#metodo o una lista separada por comas, sin espacios ni comillas.')
  }
  $lista = @('-B', 'test', ('-Dtest=' + $Test), '-Dsurefire.failIfNoSpecifiedTests=false', '-DfailIfNoTests=false')
  if ($cfg.MavenOffline) { $lista += '-o' }
  if ($Modulo -ne '') {
    if ($Modulo -cnotmatch '^[A-Za-z0-9_][A-Za-z0-9_./:-]*\z' -or $Modulo.Contains('..')) {
      New-ErrorKit -Codigo 2 -Mensaje ('El modulo no vale: ' + $Modulo + '. Usa el nombre o la ruta del modulo, sin espacios ni opciones.')
    }
    $lista += @('-pl', $Modulo, '-am')
  }
  foreach ($extra in @($cfg.MavenArgsExtra)) { $lista += $extra }
  return $lista
}

# Lanza Maven en -Repo con el tope MinutosMaven y guarda la salida en -Log. Devuelve { Codigo; Texto; Agotado; Inicio (UTC) }.
function Invoke-Maven([string]$Repo, [string[]]$Argumentos, [string]$Log) {
  $cfg = Get-ConfigActiva
  $inicio = [DateTime]::UtcNow
  $r = Invoke-Proceso -Exe (Get-Mvn -Repo $Repo) -Argumentos $Argumentos -Dir $Repo -Segundos ([double]$cfg.MinutosMaven * 60) -Log $Log
  return [pscustomobject]@{ Codigo = $r.Codigo; Texto = $r.Texto; Agotado = $r.Agotado; Inicio = $inicio }
}

# La categoria de un build que fallo: certificado, proxy, sin red, no esta u otro. Mismos patrones que clasifica IdeS.
function Get-CategoriaMaven([string]$Texto) {
  if ($Texto -match '(?i)PKIX path building failed|unable to find valid certification path|SSLHandshakeException') { return 'certificado' }
  if ($Texto -match '(?i)(?<![\w.])407(?![\w.])|Proxy Authentication Required') { return 'proxy' }
  if ($Texto -match '(?i)UnknownHostException|connect timed out|Connection timed out|Network is unreachable|No route to host|Connection refused') { return 'sin red' }
  if ($Texto -match '(?i)Could not find artifact|Failure to find|Couldn''t resolve artifact|Could not resolve (?:artifact|dependencies)|The following artifacts could not be resolved|Could not transfer artifact|(?:status code|Return code is):\s*404\b') { return 'no esta' }
  return 'otro'
}

# Juzga una ejecucion de Maven: { Estado; Categoria; Informe; Resumen; Texto }.
# Estados, en este orden: TIEMPO, NO_COMPILA, FALLA, PASA, SIN_TESTS y FALLO_BUILD (con su categoria).
# Solo cuentan los informes de Surefire escritos desde que empezo la ejecucion.
function Get-ResultadoMaven($Ejecucion, [string]$Repo) {
  $cfg = Get-ConfigActiva
  $texto = [string]$Ejecucion.Texto
  $informe = Read-Surefire -Repo $Repo -Desde $Ejecucion.Inicio
  $estado = ''
  $categoria = ''
  $resumen = ''
  if ($Ejecucion.Agotado) {
    $estado = 'TIEMPO'
    $resumen = 'Maven no termino en ' + (Format-Num $cfg.MinutosMaven) + ' min'
  }
  elseif ($texto -match 'COMPILATION ERROR|Compilation failure|\[ERROR\][^\r\n]*\.java:\[\d+,\d+\]') {
    $estado = 'NO_COMPILA'
    $resumen = 'El codigo no compila'
  }
  elseif (($informe.Fallos + $informe.Errores) -gt 0) {
    $estado = 'FALLA'
    $resumen = [string]$informe.Fallos + ' fallo(s) y ' + [string]$informe.Errores + ' error(es) de ' + [string]$informe.Ejecutados + ' casos ejecutados'
  }
  elseif ($Ejecucion.Codigo -eq 0 -and $informe.Ejecutados -gt 0) {
    $estado = 'PASA'
    $resumen = [string]$informe.Ejecutados + ' casos ejecutados, todos en verde'
  }
  elseif ($Ejecucion.Codigo -eq 0) {
    $estado = 'SIN_TESTS'
    $resumen = 'Maven termino bien pero no ejecuto ningun test'
  }
  else {
    $estado = 'FALLO_BUILD'
    $categoria = Get-CategoriaMaven $texto
    $resumen = 'El build fallo (categoria: ' + $categoria + ')'
  }
  return [pscustomobject]@{ Estado = $estado; Categoria = $categoria; Informe = $informe; Resumen = $resumen; Texto = $texto }
}
