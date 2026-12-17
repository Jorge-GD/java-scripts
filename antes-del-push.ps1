<#
.SYNOPSIS
Pasa sin IA las comprobaciones de antes del push y dice, de cada una, si esta BIEN, MAL o SIN MEDIR.

.DESCRIPTION
Hace nueve comprobaciones, siempre en este orden: veredicto del build, rama, tests, cobertura, puertas (que la rama no quite tests
ni asserts ni anada @Disabled), saltos del build (skipTests y parecidos), marcadores prohibidos, version del parent del pom y titulo.
Solo lee: no hace commit, push, fetch ni cambia nada del repo. Maven corre solo con -Construir.
Los umbrales y las expresiones salen de los ajustes del repo (.git/info/java-scripts.psd1). Lo que no se puede medir, por falta de un ajuste o
de un informe, sale SIN MEDIR y nombra la clave que falta. La base de la rama es la del ultimo fetch: aqui no se hace fetch.
Escribe la ruta de su carpeta de trabajo al terminar.

.PARAMETER Repo
Ruta del repo (o de una carpeta dentro de el). Por defecto, la carpeta actual.

.PARAMETER Titulo
Titulo de la PR que se va a abrir. Si falta, se usa el asunto del commit propio mas viejo de la rama.

.PARAMETER Construir
Corre Maven con ArgsConstruir (por defecto -B verify) y guarda el veredicto con la huella del arbol. Sin este parametro, el veredicto solo se reutiliza si el arbol no cambio.

.PARAMETER Estricto
Trata un SIN MEDIR como un fallo: sale con 1.

.PARAMETER Resto
No se usa: recoge lo que no es un parametro de esta orden (una errata como -Estrito) para parar con el codigo 2 antes de hacer nada.

.EXAMPLE
./antes-del-push.ps1 -Repo ~/proyectos/mi-servicio

.EXAMPLE
./antes-del-push.ps1 -Repo . -Construir -Estricto -Titulo "TK-123 corrige el redondeo"

.NOTES
Codigos de salida:
  0  ningun MAL (con -Estricto, tampoco ningun SIN MEDIR).
  1  algun MAL (o algun SIN MEDIR con -Estricto).
  2  los ajustes del repo no se pueden leer o no valen (una cobertura minima fuera de 0..100, un PomParentMinimo que no es una
     version numerica), o se pasa un parametro que esta orden no tiene.
  3  no es un repo de git, o se usa -Construir sin Maven.
  9  defecto del kit: el mensaje dice donde esta el log.
#>
[CmdletBinding()]
param(
  [string]$Repo = '.',
  [string]$Titulo = '',
  [switch]$Construir,
  [switch]$Estricto,
  [Parameter(ValueFromRemainingArguments = $true)][string[]]$Resto = @()
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'lib/comun.ps1')

$dirOrden = ''
try {
  if (@($Resto).Count -gt 0) {
    New-ErrorKit -Codigo 2 -Mensaje ('Parametro que esta orden no tiene: ' + (@($Resto) -join ' ') + '. Mira Get-Help ./antes-del-push.ps1 para ver los parametros.')
  }

  # ------------------------------ ayudas ------------------------------

  function New-Check([string]$Nombre, [string]$Estado, [string]$Detalle, [string]$Ubicacion = '') {
    return [pscustomobject]@{ Nombre = $Nombre; Estado = $Estado; Detalle = $Detalle; Ubicacion = $Ubicacion }
  }

  function Limit-Texto([string]$Texto, [int]$Maximo) {
    $uno = ($Texto -replace '\s+', ' ').Trim()
    if ($uno.Length -gt $Maximo) { return ($uno.Substring(0, $Maximo - 3) + '...') }
    return $uno
  }

  function Format-Porc([double]$Valor) { return $Valor.ToString('0.0#', [System.Globalization.CultureInfo]::InvariantCulture) }

  # Hasta -Maximo elementos, con 'y N mas' si hay mas.
  function Join-Lista([string[]]$Lista, [int]$Maximo) {
    $todos = @($Lista)
    if ($todos.Count -le $Maximo) { return ($todos -join ', ') }
    return ((@($todos | Select-Object -First $Maximo) -join ', ') + ' y ' + ($todos.Count - $Maximo) + ' mas')
  }

  # Un texto de git sobre un objeto, o $null si git no lo da (el fichero no existe en esa version).
  function Get-TextoGit($Contexto, [string]$Objeto) {
    $r = Invoke-Git -Repo $Contexto.Raiz -Argumentos @('show', $Objeto)
    if ($r.Codigo -ne 0) { return $null }
    return $r.Salida
  }

  # Los ajustes numericos y de version, antes de gastar nada: una cobertura minima fuera de 0..100 o un PomParentMinimo que no es una
  # version numerica no se pueden medir, y dan el codigo 2 con el nombre de la clave.
  function Assert-AjustesPush($Cfg) {
    foreach ($clave in @('CoberturaMinimaLineas', 'CoberturaMinimaRamas')) {
      $valor = $Cfg[$clave]
      if ($null -eq $valor) { continue }
      if (-not ([double]$valor -ge 0 -and [double]$valor -le 100)) {
        New-ErrorKit -Codigo 2 -Mensaje ($clave + ' debe estar entre 0 y 100 y vale ' + $valor + '. Corrige los ajustes del repo (.git/info/java-scripts.psd1).')
      }
    }
    $minimo = [string]$Cfg.PomParentMinimo
    if ($minimo.Trim() -ne '' -and -not (Test-VersionNumerica $minimo)) {
      New-ErrorKit -Codigo 2 -Mensaje ("PomParentMinimo ('" + $minimo + "') no es una version numerica como 2.7.0. Corrige los ajustes del repo (.git/info/java-scripts.psd1).")
    }
  }

  # ------------------------------ contexto ------------------------------

  # Lo que comparten las comprobaciones: rama, base, merge-base y la lista de ficheros que git ve.
  function New-Contexto([string]$Raiz, $Cfg) {
    $ctx = @{ Raiz = $Raiz; Cfg = $Cfg; Cambios = $null }
    $ctx.Rama = Get-RamaActual -Repo $Raiz
    $ctx.Suelto = Test-HeadSuelto -Repo $Raiz
    $ctx.HayCommits = ((Invoke-Git -Repo $Raiz -Argumentos @('rev-parse', '--verify', '-q', 'HEAD')).Codigo -eq 0)
    $lista = Invoke-Git -Repo $Raiz -Argumentos @('ls-files', '-co', '--exclude-standard', '-z')
    if ($lista.Codigo -ne 0) { New-ErrorKit -Codigo 3 -Mensaje ('git no pudo listar los ficheros de ' + $Raiz + ': ' + $lista.Errores.Trim()) }
    $ctx.Archivos = @($lista.Salida -split [string][char]0 | Where-Object { $_ -ne '' })
    $ctx.Base = ''
    $ctx.BaseLocal = $false
    $ctx.MergeBase = ''
    $ctx.BaseMotivo = ''
    $rama = [string]$Cfg.RamaBase
    if ($rama -eq '') { $ctx.BaseMotivo = 'sin RamaBase en los ajustes del repo' }
    elseif (-not $ctx.HayCommits) { $ctx.BaseMotivo = 'el repo no tiene commits' }
    else {
      $base = Resolve-RamaBase -Repo $Raiz -Rama $rama
      if ($base -eq '') { $ctx.BaseMotivo = "la base '" + $rama + "' no existe, ni origin/" + $rama + ' ni local (RamaBase)' }
      else {
        $ctx.Base = $base
        $ctx.BaseLocal = (-not $base.StartsWith('origin/'))
        $mb = Invoke-Git -Repo $Raiz -Argumentos @('merge-base', $base, 'HEAD')
        if ($mb.Codigo -eq 0 -and $mb.Salida.Trim() -ne '') { $ctx.MergeBase = $mb.Salida.Trim() }
        else { $ctx.BaseMotivo = 'la rama y la base ' + $base + ' no comparten historia' }
      }
    }
    return $ctx
  }

  # La base como se dice en el encabezado y en el detalle de las comprobaciones.
  function Get-TextoBase($Contexto) {
    if ($Contexto.Base -eq '') { return '(sin base)' }
    if ($Contexto.BaseLocal) { return ($Contexto.Base + ' (local: no hay origin/' + $Contexto.Base + ')') }
    return $Contexto.Base
  }

  function Get-SufijoBase($Contexto) {
    if ($Contexto.BaseLocal) { return ('(base local ' + $Contexto.Base + ')') }
    return ('(base ' + $Contexto.Base + ')')
  }

  # Los ficheros cambiados de merge-base a HEAD: { Vieja; Nueva }, con $null en el lado que no existe. Un renombrado trae las dos rutas.
  function Get-CambiosRama($Contexto) {
    if ($null -ne $Contexto.Cambios) { return $Contexto.Cambios }
    $r = Invoke-Git -Repo $Contexto.Raiz -Argumentos @('diff', '--name-status', '-z', '-M', $Contexto.MergeBase, 'HEAD')
    if ($r.Codigo -ne 0) { New-ErrorKit -Codigo 3 -Mensaje ('git diff fallo en ' + $Contexto.Raiz + ': ' + $r.Errores.Trim()) }
    $t = @($r.Salida -split [string][char]0)
    $lista = @()
    $i = 0
    while ($i -lt $t.Count) {
      $estado = $t[$i]
      if ($estado -eq '') { $i++; continue }
      $letra = $estado.Substring(0, 1)
      if ($letra -ceq 'R' -and ($i + 2) -lt $t.Count) {
        $lista += [pscustomobject]@{ Vieja = $t[$i + 1]; Nueva = $t[$i + 2] }
        $i += 3
        continue
      }
      if (($i + 1) -ge $t.Count) { break }
      $ruta = $t[$i + 1]
      if ($letra -ceq 'A' -or $letra -ceq 'C') { $lista += [pscustomobject]@{ Vieja = $null; Nueva = $ruta } }
      elseif ($letra -ceq 'D') { $lista += [pscustomobject]@{ Vieja = $ruta; Nueva = $null } }
      else { $lista += [pscustomobject]@{ Vieja = $ruta; Nueva = $ruta } }
      $i += 2
    }
    $Contexto.Cambios = $lista
    return $lista
  }

  # Los pares antes/despues de los cambios en que alguna de las dos rutas (la vieja o la nueva) cumple el filtro (un bloque que recibe
  # la ruta y dice si vale). El lado que no lo cumple es $null: un test que se renombra fuera de los tests es un test borrado, y un
  # fichero que entra en los tests con un renombrado es uno nuevo. Ruta es la nueva si cumple el filtro y si no, la vieja.
  function Get-ParesCambio($Contexto, [scriptblock]$Filtro) {
    $pares = @()
    foreach ($c in @(Get-CambiosRama $Contexto)) {
      $vieja = $c.Vieja
      $nueva = $c.Nueva
      if ($null -ne $vieja -and -not (Invoke-Command -ScriptBlock $Filtro -ArgumentList $vieja)) { $vieja = $null }
      if ($null -ne $nueva -and -not (Invoke-Command -ScriptBlock $Filtro -ArgumentList $nueva)) { $nueva = $null }
      if ($null -eq $vieja -and $null -eq $nueva) { continue }
      $ruta = $nueva
      if ($null -eq $ruta) { $ruta = $vieja }
      $antes = $null
      $despues = $null
      if ($null -ne $vieja) { $antes = Get-TextoGit $Contexto ($Contexto.MergeBase + ':' + $vieja) }
      if ($null -ne $nueva) { $despues = Get-TextoGit $Contexto ('HEAD:' + $nueva) }
      $pares += @{ Ruta = $ruta; Antes = $antes; Despues = $despues }
    }
    return $pares
  }

  # ------------------------------ las nueve comprobaciones ------------------------------

  # Los argumentos con que se lanza Maven: ArgsConstruir, -o si MavenOffline y los extras del kit.
  function Get-ArgumentosBuild($Contexto) {
    $cfgKit = Get-ConfigActiva
    $argumentos = @($Contexto.Cfg.ArgsConstruir)
    if ($cfgKit.MavenOffline) { $argumentos += '-o' }
    foreach ($extra in @($cfgKit.MavenArgsExtra)) { $argumentos += $extra }
    return $argumentos
  }

  function Get-CheckVeredicto($Contexto, [bool]$Construye, [string]$Carpeta) {
    $raiz = $Contexto.Raiz
    $argumentos = @(Get-ArgumentosBuild $Contexto)
    $opciones = [string]$env:MAVEN_OPTS
    if (-not $Construye) {
      $guardado = Get-Veredicto -Repo $raiz
      if ($null -eq $guardado) { return (New-Check 'veredicto' 'SIN MEDIR' 'sin veredicto: usa -Construir') }
      $huella = Get-HuellaVeredicto -Manifiesto (Get-ManifiestoBuild -Repo $raiz) -ArgsMaven $argumentos -MavenOpts $opciones
      if ($guardado.Huella -ne $huella) {
        if (($guardado.Huella -split ':')[0] -ceq ($huella -split ':')[0]) {
          return (New-Check 'veredicto' 'SIN MEDIR' 'los argumentos de Maven o MAVEN_OPTS cambiaron desde el ultimo build: usa -Construir')
        }
        return (New-Check 'veredicto' 'SIN MEDIR' 'el arbol cambio: usa -Construir')
      }
      $estado = 'MAL'
      if ($guardado.Estado -eq 'BIEN') { $estado = 'BIEN' }
      return (New-Check 'veredicto' $estado ($guardado.Resumen + ' (vigente)'))
    }
    $manifiestoAntes = Get-ManifiestoBuild -Repo $raiz
    $refsAntes = Get-EstadoRefs -Repo $raiz
    $huellaAntes = Get-HuellaVeredicto -Manifiesto $manifiestoAntes -ArgsMaven $argumentos -MavenOpts $opciones
    $ejecucion = Invoke-Maven -Repo $raiz -Argumentos $argumentos -Log (Join-Ruta $Carpeta 'maven.log')
    $resultado = Get-ResultadoMaven -Ejecucion $ejecucion -Repo $raiz
    $manifiestoDespues = Get-ManifiestoBuild -Repo $raiz
    $movido = Compare-EstadoRefs $refsAntes (Get-EstadoRefs -Repo $raiz)
    $estado = 'MAL'
    $resumen = ''
    $cambios = @()
    if ((Get-HuellaArbol $manifiestoDespues) -ne (Get-HuellaArbol $manifiestoAntes)) {
      $cambio = Compare-Manifiesto $manifiestoAntes $manifiestoDespues
      $quien = @($cambio.Nuevos) + @($cambio.Cambiados) + @($cambio.Borrados)
      $cambios += ('el build cambio ficheros del arbol: ' + (Join-Lista $quien 3))
    }
    if (@($movido.RefsMovidas).Count -gt 0) { $cambios += ('el build movio refs: ' + (Join-Lista @($movido.RefsMovidas) 3)) }
    if ($movido.IndiceCambiado) { $cambios += 'el build cambio el indice de git' }
    if ($cambios.Count -gt 0) { $resumen = $cambios -join '; ' }
    elseif ($resultado.Estado -eq 'PASA') { $estado = 'BIEN'; $resumen = 'build verde sobre este arbol' }
    elseif ($resultado.Estado -eq 'SIN_TESTS') { $estado = 'BIEN'; $resumen = 'build verde sobre este arbol, pero sin tests que correr' }
    else {
      $clave = $resultado.Resumen
      $lineas = @(Get-LineasClave -Resultado $resultado -Repo $raiz)
      if ($lineas.Count -gt 0) { $clave = [string]$lineas[0] }
      $resumen = $resultado.Estado + ' ' + $clave
    }
    $resumen = Limit-Texto $resumen 220
    Save-Veredicto -Repo $raiz -Huella $huellaAntes -Estado $estado -Resumen $resumen
    return (New-Check 'veredicto' $estado $resumen)
  }

  function Get-CheckRama($Contexto) {
    $problemas = @()
    $sucios = @(Get-FicherosSucios -Repo $Contexto.Raiz)
    if ($sucios.Count -gt 0) {
      $nombres = @()
      foreach ($s in $sucios) {
        if ($s.Estado -eq '??') { $nombres += ($s.Ruta + ' (nuevo)') } else { $nombres += $s.Ruta }
      }
      $problemas += ('arbol sucio, ' + $sucios.Count + ' fichero(s): ' + (Join-Lista $nombres 5))
    }
    if ($Contexto.Suelto) { $problemas += 'HEAD suelto' }
    $protegidas = @('main', 'master', 'develop', 'development') + @($Contexto.Cfg.RamasProtegidas)
    foreach ($p in $protegidas) {
      if ($Contexto.Rama -ne '' -and $p -ieq $Contexto.Rama) { $problemas += ('rama protegida: ' + $Contexto.Rama); break }
    }
    if ($problemas.Count -gt 0) { return (New-Check 'rama' 'MAL' ($problemas -join '; ')) }
    return (New-Check 'rama' 'BIEN' ("rama '" + $Contexto.Rama + "' limpia"))
  }

  # El fichero y la linea de un caso rojo: el .java del test y la linea de su primer marco en la traza.
  function Get-UbicacionCaso($Contexto, $Caso) {
    $clase = (([string]$Caso.Clase) -split '\$')[0]
    $simple = ($clase -split '\.')[-1]
    $relativa = ($clase -replace '\.', '/') + '.java'
    $ruta = ''
    foreach ($a in $Contexto.Archivos) { if ($a -ceq $relativa -or $a.EndsWith('/' + $relativa, [System.StringComparison]::Ordinal)) { $ruta = $a; break } }
    if ($ruta -eq '') {
      foreach ($a in $Contexto.Archivos) { if ($a -ceq ($simple + '.java') -or $a.EndsWith('/' + $simple + '.java', [System.StringComparison]::Ordinal)) { $ruta = $a; break } }
    }
    if ($ruta -eq '') { return $clase }
    $marco = [regex]::Match([string]$Caso.Traza, '\(' + [regex]::Escape($simple) + '\.java:(\d+)\)')
    if ($marco.Success) { return ($ruta + ':' + $marco.Groups[1].Value) }
    return $ruta
  }

  # Las suites de los informes TEST-*.xml (desde -Desde, con la misma tolerancia que Read-Surefire) cuyo <testsuite> dice errors o
  # failures mayores que 0, aunque sus testcases parezcan verdes (un @BeforeAll o un @AfterAll que falla no sale como caso rojo).
  # Devuelve { Clase; Errores; Fallos } de cada una. Un informe que no se lee ya lo cuenta Read-Surefire como ilegible.
  function Get-SuitesRojas($Contexto, [DateTime]$Desde) {
    $raizAbs = Get-RutaAbsoluta $Contexto.Raiz
    $trabajo = ''
    $cfgKit = Get-ConfigActiva
    if ($cfgKit.DirTrabajo -ne '') { $trabajo = (Get-RutaAbsoluta $cfgKit.DirTrabajo).TrimEnd('/', '\') }
    $corte = [DateTime]::MinValue
    if ($Desde -ne [DateTime]::MinValue) { $corte = $Desde.ToUniversalTime().AddSeconds(-2) }
    $rojas = @()
    foreach ($carpeta in @(Find-CarpetasInforme -Carpeta $raizAbs -Nivel 1 -Trabajo $trabajo)) {
      $ficheros = @()
      try { $ficheros = @([System.IO.Directory]::GetFiles($carpeta, 'TEST-*.xml')) } catch { continue }
      foreach ($fichero in $ficheros) {
        if ($corte -ne [DateTime]::MinValue -and [System.IO.File]::GetLastWriteTimeUtc($fichero) -lt $corte) { continue }
        $ajustes = New-Object System.Xml.XmlReaderSettings
        $ajustes.DtdProcessing = [System.Xml.DtdProcessing]::Prohibit
        $ajustes.XmlResolver = $null
        $flujo = [System.IO.File]::OpenRead($fichero)
        try {
          $lector = [System.Xml.XmlReader]::Create($flujo, $ajustes)
          try {
            while ($lector.Read()) {
              if ($lector.NodeType -ne [System.Xml.XmlNodeType]::Element -or $lector.LocalName -cne 'testsuite') { continue }
              $errores = 0
              $fallos = 0
              [void][int]::TryParse([string]$lector.GetAttribute('errors'), [ref]$errores)
              [void][int]::TryParse([string]$lector.GetAttribute('failures'), [ref]$fallos)
              if ($errores -gt 0 -or $fallos -gt 0) { $rojas += [pscustomobject]@{ Clase = [string]$lector.GetAttribute('name'); Errores = $errores; Fallos = $fallos } }
            }
          }
          catch { $null = $_ }
          finally { $lector.Dispose() }
        }
        finally { $flujo.Dispose() }
      }
    }
    return $rojas
  }

  function Get-CheckTests($Contexto) {
    $raiz = $Contexto.Raiz
    $todos = Read-Surefire -Repo $raiz
    if ($todos.Total -eq 0 -and @($todos.Ilegibles).Count -eq 0) {
      $hayPom = $false
      foreach ($a in $Contexto.Archivos) { if ($a -ceq 'pom.xml' -or $a.EndsWith('/pom.xml', [System.StringComparison]::Ordinal)) { $hayPom = $true; break } }
      if ($hayPom) { return (New-Check 'tests' 'MAL' 'hay pom.xml pero ningun informe de Surefire: corre los tests o usa -Construir') }
      return (New-Check 'tests' 'SIN MEDIR' 'sin informes de Surefire ni pom.xml')
    }
    $recientes = $todos
    $ultimo = Get-UltimoCambioSrc -Repo $raiz -Prefijo 'src'
    if ($ultimo -ne [DateTime]::MinValue) { $recientes = Read-Surefire -Repo $raiz -Desde $ultimo }
    $rojos = @($recientes.Casos | Where-Object { $_.Estado -eq 'falla' -or $_.Estado -eq 'error' })
    if ($rojos.Count -gt 0) {
      $primero = $rojos[0]
      $detalle = 'fallaron ' + $rojos.Count + ' test(s) de ' + $recientes.Ejecutados + ' (' + $primero.Clase + '#' + $primero.Nombre + ')'
      return (New-Check 'tests' 'MAL' $detalle (Get-UbicacionCaso $Contexto $primero))
    }
    $suites = @(Get-SuitesRojas $Contexto $ultimo)
    if ($suites.Count -gt 0) {
      $primera = $suites[0]
      $detalle = 'la suite ' + $primera.Clase + ' dice errors=' + $primera.Errores + ' failures=' + $primera.Fallos + ' aunque sus casos parezcan verdes'
      if ($suites.Count -gt 1) { $detalle += ' (y ' + ($suites.Count - 1) + ' suite(s) mas)' }
      return (New-Check 'tests' 'MAL' $detalle (Get-UbicacionCaso $Contexto ([pscustomobject]@{ Clase = $primera.Clase; Traza = '' })))
    }
    if (@($todos.Ilegibles).Count -gt 0) {
      return (New-Check 'tests' 'SIN MEDIR' ('informes ilegibles: ' + (Join-Lista @($todos.Ilegibles) 3)))
    }
    if ($recientes.Total -lt $todos.Total -or $recientes.Total -eq 0) {
      return (New-Check 'tests' 'SIN MEDIR' 'informes viejos: son anteriores al ultimo cambio en src; usa -Construir')
    }
    if ($recientes.Ejecutados -eq 0) {
      return (New-Check 'tests' 'SIN MEDIR' ([string]$recientes.Total + ' tests (0 ejecutados, ' + $recientes.Saltados + ' saltados): no se ha probado nada'))
    }
    return (New-Check 'tests' 'BIEN' ([string]$recientes.Total + ' tests (' + $recientes.Ejecutados + ' ejecutados, ' + $recientes.Saltados + ' saltados)'))
  }

  function Get-CheckCobertura($Contexto) {
    $j = Read-Jacoco -Repo $Contexto.Raiz
    if (-not $j.Presente) {
      if ($j.SinDatos) { return (New-Check 'cobertura' 'SIN MEDIR' 'el informe de JaCoCo no tiene filas con numeros o mide 0 lineas: sin lineas medidas') }
      return (New-Check 'cobertura' 'SIN MEDIR' 'sin informe de JaCoCo (target/site/jacoco/jacoco.csv)')
    }
    if ($j.Viejo) { return (New-Check 'cobertura' 'SIN MEDIR' 'informe de JaCoCo viejo: es anterior al ultimo cambio en src/main; usa -Construir') }
    $minLineas = $Contexto.Cfg.CoberturaMinimaLineas
    $minRamas = $Contexto.Cfg.CoberturaMinimaRamas
    $medido = 'lineas ' + (Format-Porc $j.PorcLineas) + ' %, ramas ' + (Format-Porc $j.PorcRamas) + ' %'
    if ($null -eq $minLineas -and $null -eq $minRamas) {
      return (New-Check 'cobertura' 'SIN MEDIR' ('sin minimos: pon CoberturaMinimaLineas o CoberturaMinimaRamas; ' + $medido))
    }
    $mal = @()
    $bien = @()
    if ($null -ne $minLineas) {
      if ($j.PorcLineas -lt [double]$minLineas) { $mal += ('lineas ' + (Format-Porc $j.PorcLineas) + ' % < ' + (Format-Porc ([double]$minLineas)) + ' %') }
      else { $bien += ('lineas ' + (Format-Porc $j.PorcLineas) + ' % >= ' + (Format-Porc ([double]$minLineas)) + ' %') }
    }
    if ($null -ne $minRamas) {
      if ($j.PorcRamas -lt [double]$minRamas) { $mal += ('ramas ' + (Format-Porc $j.PorcRamas) + ' % < ' + (Format-Porc ([double]$minRamas)) + ' %') }
      else { $bien += ('ramas ' + (Format-Porc $j.PorcRamas) + ' % >= ' + (Format-Porc ([double]$minRamas)) + ' %') }
    }
    if ($mal.Count -gt 0) { return (New-Check 'cobertura' 'MAL' ($mal -join '; ')) }
    return (New-Check 'cobertura' 'BIEN' ($bien -join '; '))
  }

  function Get-CheckPuertas($Contexto) {
    if ($Contexto.BaseMotivo -ne '') { return (New-Check 'puertas' 'SIN MEDIR' $Contexto.BaseMotivo) }
    $pares = @(Get-ParesCambio $Contexto { param($ruta) Test-RutaTest $ruta })
    $r = Compare-Antisabotaje -Pares $pares
    $sufijo = Get-SufijoBase $Contexto
    $avisos = ''
    if (@($r.Avisos).Count -gt 0) { $avisos = '; aviso: ' + ($r.Avisos -join '; ') }
    if ($r.Estado -eq 'MAL') { return (New-Check 'puertas' 'MAL' (($r.Problemas -join '; ') + $avisos + ' ' + $sufijo) $r.Ubicacion) }
    if ($pares.Count -eq 0) { return (New-Check 'puertas' 'BIEN' ('sin cambios en ficheros de test ' + $sufijo)) }
    return (New-Check 'puertas' 'BIEN' ('sin tests ni asserts menos ni @Disabled nuevos en ' + $pares.Count + ' fichero(s) de test ' + $sufijo + $avisos))
  }

  # Los ficheros de .mvn/ que Maven lee aunque git los ignore se leen del disco: el cambio frente a la base es lo que hay ahora
  # frente a lo que habia en el merge-base ($null si no existia). Pisan al par del diff con la misma ruta.
  function Add-ParesMvnDisco($Contexto, $Pares) {
    $resultado = @($Pares)
    foreach ($rel in @('.mvn/maven.config', '.mvn/jvm.config')) {
      $abs = Join-Ruta $Contexto.Raiz $rel
      if (-not (Test-Path -LiteralPath $abs -PathType Leaf)) { continue }
      $restantes = @()
      foreach ($p in $resultado) { if ($p.Ruta -cne $rel) { $restantes += $p } }
      $restantes += @{ Ruta = $rel; Antes = (Get-TextoGit $Contexto ($Contexto.MergeBase + ':' + $rel)); Despues = (Read-TextoFichero -Ruta $abs) }
      $resultado = $restantes
    }
    return $resultado
  }

  function Get-CheckSaltos($Contexto) {
    $extra = ''
    $encontrados = @(Get-NombresSaltos ([string]$env:MAVEN_OPTS))
    if ($encontrados.Count -gt 0) { $extra = '; MAVEN_OPTS lleva ' + ($encontrados -join ', ') }
    if ($Contexto.BaseMotivo -ne '') { return (New-Check 'saltos' 'SIN MEDIR' ($Contexto.BaseMotivo + $extra)) }
    $pares = @(Get-ParesCambio $Contexto { param($ruta) ($ruta -cmatch '(^|/)pom\.xml$') -or ($ruta -cmatch '(^|/)\.mvn/(maven|jvm)\.config$') })
    $pares = @(Add-ParesMvnDisco $Contexto $pares)
    $r = Compare-SaltosBuild -Pares $pares
    $sufijo = Get-SufijoBase $Contexto
    $avisos = ''
    if (@($r.Avisos).Count -gt 0) { $avisos = '; aviso: ' + ($r.Avisos -join '; ') }
    if ($r.Estado -eq 'MAL') { return (New-Check 'saltos' 'MAL' (($r.Problemas -join '; ') + ' ' + $sufijo + $avisos + $extra) $r.Ubicacion) }
    return (New-Check 'saltos' 'BIEN' ('sin saltos nuevos del build en ' + $pares.Count + ' fichero(s) de build ' + $sufijo + $avisos + $extra))
  }

  # Una carpeta de MarcadoresCarpetas como carpeta del repo: con / y sin segmentos vacios ni '.', asi que '.', './src', 'src//main' y
  # 'src/./main' valen. '' es el repo entero. $null si no vale: vacia, absoluta o con '..'.
  function ConvertTo-CarpetaRepo([string]$Carpeta) {
    $texto = $Carpeta.Trim()
    if ($texto -eq '' -or [System.IO.Path]::IsPathRooted($texto) -or $texto.StartsWith('/', [System.StringComparison]::Ordinal) -or $texto.StartsWith('\', [System.StringComparison]::Ordinal)) { return $null }
    $partes = @()
    foreach ($parte in @($texto.Replace('\', '/') -split '/')) {
      if ($parte -eq '' -or $parte -eq '.') { continue }
      if ($parte -eq '..') { return $null }
      $partes += $parte
    }
    return ($partes -join '/')
  }

  # Las lineas de un fichero que cumplen la expresion, leido linea a linea (sin tope de tamano). Con un NUL en los primeros 8000 bytes
  # es binario y no se lee. Se lee como UTF-8 estricto y, si no lo es, como Latin-1 desde el principio. Devuelve { Binario; Lineas }.
  function Find-MarcadoresFichero([string]$Ruta, $Regex) {
    $flujo = [System.IO.File]::OpenRead($Ruta)
    try {
      $cabeza = New-Object 'byte[]' 8000
      $leidos = $flujo.Read($cabeza, 0, $cabeza.Length)
      for ($i = 0; $i -lt $leidos; $i++) {
        if ($cabeza[$i] -eq 0) { return [pscustomobject]@{ Binario = $true; Lineas = @() } }
      }
      $codificaciones = @((New-Object System.Text.UTF8Encoding($false, $true)), [System.Text.Encoding]::GetEncoding(28591))
      foreach ($codificacion in $codificaciones) {
        [void]$flujo.Seek(0, [System.IO.SeekOrigin]::Begin)
        $lector = New-Object System.IO.StreamReader($flujo, $codificacion, ($codificacion -is [System.Text.UTF8Encoding]), 65536, $true)
        $lineas = New-Object 'System.Collections.Generic.List[int]'
        $mal = $false
        try {
          $n = 0
          while ($null -ne ($linea = $lector.ReadLine())) {
            $n++
            if ($Regex.IsMatch($linea)) { $lineas.Add($n) }
          }
        }
        catch {
          if ($_.Exception -is [System.Text.DecoderFallbackException] -or $_.Exception.InnerException -is [System.Text.DecoderFallbackException]) { $mal = $true }
          else { throw }
        }
        finally { $lector.Dispose() }
        if (-not $mal) { return [pscustomobject]@{ Binario = $false; Lineas = @($lineas) } }
      }
      return [pscustomobject]@{ Binario = $false; Lineas = @() }
    }
    finally { $flujo.Dispose() }
  }

  function Get-CheckMarcadores($Contexto) {
    $patron = [string]$Contexto.Cfg.MarcadoresProhibidos
    if ($patron -eq '') { return (New-Check 'marcadores' 'SIN MEDIR' 'sin MarcadoresProhibidos en los ajustes del repo') }
    $carpetas = @($Contexto.Cfg.MarcadoresCarpetas)
    if ($carpetas.Count -eq 0) { return (New-Check 'marcadores' 'SIN MEDIR' 'sin MarcadoresCarpetas en los ajustes del repo') }
    $regex = $null
    try { $regex = New-Object System.Text.RegularExpressions.Regex($patron) }
    catch { return (New-Check 'marcadores' 'MAL' ('MarcadoresProhibidos no es una expresion regular valida: ' + (Limit-Texto $_.Exception.Message 120))) }
    $modo = [System.StringComparison]::Ordinal
    if (Test-EsWindows) { $modo = [System.StringComparison]::OrdinalIgnoreCase }
    $existen = @()
    $faltan = @()
    foreach ($c in $carpetas) {
      $limpia = ConvertTo-CarpetaRepo ([string]$c)
      if ($null -ne $limpia -and ($limpia -eq '' -or (Test-Path -LiteralPath (Join-Ruta $Contexto.Raiz $limpia) -PathType Container))) { $existen += $limpia } else { $faltan += [string]$c }
    }
    if ($existen.Count -eq 0) { return (New-Check 'marcadores' 'SIN MEDIR' ('ninguna carpeta de MarcadoresCarpetas existe: ' + ($faltan -join ', '))) }
    $total = 0
    $primero = ''
    $binarios = 0
    foreach ($archivo in $Contexto.Archivos) {
      $dentro = $false
      foreach ($e in $existen) { if ($e -eq '' -or $archivo.StartsWith($e + '/', $modo)) { $dentro = $true; break } }
      if (-not $dentro) { continue }
      $abs = Join-Ruta $Contexto.Raiz $archivo
      if (-not (Test-Path -LiteralPath $abs -PathType Leaf)) { continue }
      $f = Find-MarcadoresFichero $abs $regex
      if ($f.Binario) { $binarios++; continue }
      foreach ($n in $f.Lineas) {
        $total++
        if ($primero -eq '') { $primero = $archivo + ':' + $n }
      }
    }
    $nombres = @()
    foreach ($e in $existen) { if ($e -eq '') { $nombres += '.' } else { $nombres += $e } }
    $donde = Join-Lista $nombres 5
    $notaBinarios = ''
    if ($binarios -gt 0) { $notaBinarios = '; ' + $binarios + ' binario(s) saltado(s)' }
    if ($total -gt 0) {
      return (New-Check 'marcadores' 'MAL' ($total.ToString() + " coincidencia(s) de '" + $patron + "' en " + $donde + $notaBinarios) $primero)
    }
    $nota = ''
    if ($faltan.Count -gt 0) { $nota = '; sin carpeta, ignorada: ' + ($faltan -join ', ') }
    return (New-Check 'marcadores' 'BIEN' ("sin coincidencias de '" + $patron + "' en " + $donde + $notaBinarios + $nota))
  }

  function Get-CheckParent($Contexto) {
    $artefacto = [string]$Contexto.Cfg.PomParentArtefacto
    $minimo = [string]$Contexto.Cfg.PomParentMinimo
    if ($artefacto -eq '') { return (New-Check 'parent' 'SIN MEDIR' 'sin PomParentArtefacto en los ajustes del repo') }
    if ($minimo -eq '') { return (New-Check 'parent' 'SIN MEDIR' 'sin PomParentMinimo en los ajustes del repo') }
    $rutaPom = Join-Ruta $Contexto.Raiz 'pom.xml'
    if (-not (Test-Path -LiteralPath $rutaPom -PathType Leaf)) { return (New-Check 'parent' 'SIN MEDIR' 'no hay pom.xml en la raiz del repo') }
    $parent = Get-ParentPom -Texto (Read-TextoFichero -Ruta $rutaPom)
    if ($null -eq $parent -or $parent.ArtifactId -cne $artefacto) {
      return (New-Check 'parent' 'SIN MEDIR' ("el pom.xml no tiene el parent '" + $artefacto + "'"))
    }
    $donde = 'pom.xml:' + $parent.LineaVersion
    if ($parent.Version -cnotmatch '^\d') { return (New-Check 'parent' 'SIN MEDIR' ('la version del parent no es un numero: ' + $parent.Version) $donde) }
    if ((Compare-Version $parent.Version $minimo) -lt 0) {
      return (New-Check 'parent' 'MAL' ('parent ' + $artefacto + ' ' + $parent.Version + ' < minimo ' + $minimo) $donde)
    }
    return (New-Check 'parent' 'BIEN' ('parent ' + $artefacto + ' ' + $parent.Version + ' (minimo ' + $minimo + ')') $donde)
  }

  function Get-CheckTitulo($Contexto, [string]$TituloDado) {
    $patron = [string]$Contexto.Cfg.TituloPatron
    if ($patron -eq '') { return (New-Check 'titulo' 'SIN MEDIR' 'sin TituloPatron en los ajustes del repo') }
    $regex = $null
    try { $regex = New-Object System.Text.RegularExpressions.Regex($patron) }
    catch { return (New-Check 'titulo' 'MAL' ('TituloPatron no es una expresion regular valida: ' + (Limit-Texto $_.Exception.Message 120))) }
    $titulo = $TituloDado.Trim()
    if ($titulo -eq '' -and $Contexto.BaseMotivo -eq '') {
      $log = Invoke-Git -Repo $Contexto.Raiz -Argumentos @('log', '--reverse', '--encoding=UTF-8', '--format=%s', ($Contexto.Base + '..HEAD'))
      if ($log.Codigo -eq 0) {
        $primera = @($log.Salida -split '\r?\n' | Where-Object { $_.Trim() -ne '' })
        if ($primera.Count -gt 0) { $titulo = $primera[0].Trim() }
      }
    }
    if ($titulo -eq '') {
      $motivo = 'sin commits propios ni -Titulo'
      if ($Contexto.BaseMotivo -ne '') { $motivo += ' (' + $Contexto.BaseMotivo + ')' }
      return (New-Check 'titulo' 'SIN MEDIR' $motivo)
    }
    if ($regex.IsMatch($titulo)) { return (New-Check 'titulo' 'BIEN' ("titulo '" + (Limit-Texto $titulo 100) + "' cumple " + $patron)) }
    return (New-Check 'titulo' 'MAL' ("titulo '" + (Limit-Texto $titulo 100) + "' no cumple " + $patron))
  }

  # ------------------------------ orden ------------------------------

  $raiz = Get-RaizRepo -Repo $Repo
  $cfgRepo = Get-ConfigRepo -Repo $raiz
  Assert-AjustesPush $cfgRepo
  if ($Construir) {
    $mvn = Get-Lanzable (Get-Mvn -Repo $raiz)
    if ($mvn.Ruta -eq '') { New-ErrorKit -Codigo 3 -Mensaje ($mvn.Mensaje + ' -Construir necesita Maven: pon MvnExe en config.local.psd1.') }
  }
  $dirOrden = New-DirOrden 'antes-del-push'
  $ctx = New-Contexto -Raiz $raiz -Cfg $cfgRepo

  $rama = $ctx.Rama
  if ($ctx.Suelto -or $rama -eq '') { $rama = '(HEAD suelto)' }
  Write-Info ('Antes del push: rama ' + $rama + ' contra ' + (Get-TextoBase $ctx) + '. No se hace fetch: la base es la del ultimo fetch.')

  $resultados = @()
  $resultados += (Get-CheckVeredicto $ctx ([bool]$Construir) $dirOrden)
  $resultados += (Get-CheckRama $ctx)
  $resultados += (Get-CheckTests $ctx)
  $resultados += (Get-CheckCobertura $ctx)
  $resultados += (Get-CheckPuertas $ctx)
  $resultados += (Get-CheckSaltos $ctx)
  $resultados += (Get-CheckMarcadores $ctx)
  $resultados += (Get-CheckParent $ctx)
  $resultados += (Get-CheckTitulo $ctx $Titulo)

  $cuenta = @{ 'BIEN' = 0; 'MAL' = 0; 'SIN MEDIR' = 0 }
  foreach ($c in $resultados) {
    $cuenta[$c.Estado]++
    $linea = ('[' + $c.Estado + ']').PadRight(11) + ' ' + $c.Nombre.PadRight(12) + $c.Detalle
    if ($c.Ubicacion -ne '') { $linea += '   ' + $c.Ubicacion }
    $color = 'Green'
    if ($c.Estado -eq 'MAL') { $color = 'Red' }
    elseif ($c.Estado -eq 'SIN MEDIR') { $color = 'Yellow' }
    Write-Host $linea.TrimEnd() -ForegroundColor $color
  }
  Write-Info ('Resumen: ' + $cuenta['BIEN'] + ' BIEN, ' + $cuenta['MAL'] + ' MAL, ' + $cuenta['SIN MEDIR'] + ' SIN MEDIR')
  Write-Info ('Carpeta de esta orden: ' + $dirOrden)

  $salida = 0
  if ($cuenta['MAL'] -gt 0) { $salida = 1 }
  if ($Estricto -and $cuenta['SIN MEDIR'] -gt 0) { $salida = 1 }
  exit $salida
}
catch {
  $codigo = Get-CodigoKit $_
  Write-Fallo $_.Exception.Message
  if ($codigo -eq 9) {
    try {
      if ($dirOrden -eq '') { $dirOrden = New-DirOrden 'antes-del-push' }
      $log = Join-Path $dirOrden 'error.log'
      Write-TextoUtf8 -Ruta $log -Texto (($_ | Out-String) + "`n" + $_.ScriptStackTrace + "`n")
      Write-Fallo ('Defecto del kit. El detalle esta en ' + $log)
    }
    catch { Write-Fallo 'Defecto del kit. No pude escribir el log.' }
  }
  exit $codigo
}
