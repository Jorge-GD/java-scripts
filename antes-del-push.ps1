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

.EXAMPLE
./antes-del-push.ps1 -Repo ~/proyectos/mi-servicio

.EXAMPLE
./antes-del-push.ps1 -Repo . -Construir -Estricto -Titulo "TK-123 corrige el redondeo"

.NOTES
Codigos de salida:
  0  ningun MAL (con -Estricto, tampoco ningun SIN MEDIR).
  1  algun MAL (o algun SIN MEDIR con -Estricto).
  2  los ajustes del repo no se pueden leer.
  3  no es un repo de git, o se usa -Construir sin Maven.
  9  defecto del kit: el mensaje dice donde esta el log.
#>
param(
  [string]$Repo = '.',
  [string]$Titulo = '',
  [switch]$Construir,
  [switch]$Estricto
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'lib/comun.ps1')

$dirOrden = ''
try {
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

  # Los pares antes/despues de los cambios cuya ruta cumple el filtro (un bloque que recibe la ruta y dice si vale).
  function Get-ParesCambio($Contexto, [scriptblock]$Filtro) {
    $pares = @()
    foreach ($c in @(Get-CambiosRama $Contexto)) {
      $ruta = $c.Nueva
      if ($null -eq $ruta) { $ruta = $c.Vieja }
      if (-not (Invoke-Command -ScriptBlock $Filtro -ArgumentList $ruta)) { continue }
      $antes = $null
      $despues = $null
      if ($null -ne $c.Vieja) { $antes = Get-TextoGit $Contexto ($Contexto.MergeBase + ':' + $c.Vieja) }
      if ($null -ne $c.Nueva) { $despues = Get-TextoGit $Contexto ('HEAD:' + $c.Nueva) }
      $pares += @{ Ruta = $ruta; Antes = $antes; Despues = $despues }
    }
    return $pares
  }

  # ------------------------------ las nueve comprobaciones ------------------------------

  function Get-CheckVeredicto($Contexto, [bool]$Construye, [string]$Carpeta) {
    $raiz = $Contexto.Raiz
    if (-not $Construye) {
      $guardado = Get-Veredicto -Repo $raiz
      if ($null -eq $guardado) { return (New-Check 'veredicto' 'SIN MEDIR' 'sin veredicto: usa -Construir') }
      $huella = Get-HuellaArbol (Get-ManifiestoArbol -Repo $raiz)
      if ($guardado.Huella -ne $huella) { return (New-Check 'veredicto' 'SIN MEDIR' 'el arbol cambio: usa -Construir') }
      $estado = 'MAL'
      if ($guardado.Estado -eq 'BIEN') { $estado = 'BIEN' }
      return (New-Check 'veredicto' $estado ($guardado.Resumen + ' (vigente)'))
    }
    $cfgKit = Get-ConfigActiva
    $manifiestoAntes = Get-ManifiestoArbol -Repo $raiz
    $huellaAntes = Get-HuellaArbol $manifiestoAntes
    $argumentos = @($Contexto.Cfg.ArgsConstruir)
    if ($cfgKit.MavenOffline) { $argumentos += '-o' }
    foreach ($extra in @($cfgKit.MavenArgsExtra)) { $argumentos += $extra }
    $ejecucion = Invoke-Maven -Repo $raiz -Argumentos $argumentos -Log (Join-Ruta $Carpeta 'maven.log')
    $resultado = Get-ResultadoMaven -Ejecucion $ejecucion -Repo $raiz
    $manifiestoDespues = Get-ManifiestoArbol -Repo $raiz
    $estado = 'MAL'
    $resumen = ''
    if ((Get-HuellaArbol $manifiestoDespues) -ne $huellaAntes) {
      $cambio = Compare-Manifiesto $manifiestoAntes $manifiestoDespues
      $quien = @($cambio.Nuevos) + @($cambio.Cambiados) + @($cambio.Borrados)
      $resumen = 'el build cambio ficheros del arbol: ' + (Join-Lista $quien 3)
    }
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
    if (@($todos.Ilegibles).Count -gt 0) {
      return (New-Check 'tests' 'SIN MEDIR' ('informes ilegibles: ' + (Join-Lista @($todos.Ilegibles) 3)))
    }
    if ($recientes.Total -lt $todos.Total -or $recientes.Total -eq 0) {
      return (New-Check 'tests' 'SIN MEDIR' 'informes viejos: son anteriores al ultimo cambio en src; usa -Construir')
    }
    return (New-Check 'tests' 'BIEN' ([string]$recientes.Total + ' tests (' + $recientes.Ejecutados + ' ejecutados, ' + $recientes.Saltados + ' saltados)'))
  }

  function Get-CheckCobertura($Contexto) {
    $j = Read-Jacoco -Repo $Contexto.Raiz
    if (-not $j.Presente) { return (New-Check 'cobertura' 'SIN MEDIR' 'sin informe de JaCoCo (target/site/jacoco/jacoco.csv)') }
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
    $pares = @(Get-ParesCambio $Contexto { param($ruta) ($ruta -cmatch '\.java$') -and ($ruta -cmatch '(^|/)tests?/') })
    $r = Compare-Antisabotaje -Pares $pares
    $sufijo = Get-SufijoBase $Contexto
    $avisos = ''
    if (@($r.Avisos).Count -gt 0) { $avisos = '; aviso: ' + ($r.Avisos -join '; ') }
    if ($r.Estado -eq 'MAL') { return (New-Check 'puertas' 'MAL' (($r.Problemas -join '; ') + $avisos + ' ' + $sufijo) $r.Ubicacion) }
    if ($pares.Count -eq 0) { return (New-Check 'puertas' 'BIEN' ('sin cambios en ficheros de test ' + $sufijo)) }
    return (New-Check 'puertas' 'BIEN' ('sin tests ni asserts menos ni @Disabled nuevos en ' + $pares.Count + ' fichero(s) de test ' + $sufijo + $avisos))
  }

  function Get-CheckSaltos($Contexto) {
    $extra = ''
    $opciones = [string]$env:MAVEN_OPTS
    $encontrados = @([regex]::Matches($opciones, 'skipTests|maven\.test\.skip') | ForEach-Object { $_.Value } | Select-Object -Unique)
    if ($encontrados.Count -gt 0) { $extra = '; MAVEN_OPTS lleva ' + ($encontrados -join ', ') }
    if ($Contexto.BaseMotivo -ne '') { return (New-Check 'saltos' 'SIN MEDIR' ($Contexto.BaseMotivo + $extra)) }
    $pares = @(Get-ParesCambio $Contexto { param($ruta) ($ruta -cmatch '(^|/)pom\.xml$') -or ($ruta -cmatch '(^|/)\.mvn/(maven|jvm)\.config$') })
    $r = Compare-SaltosBuild -Pares $pares
    $sufijo = Get-SufijoBase $Contexto
    if ($r.Estado -eq 'MAL') { return (New-Check 'saltos' 'MAL' (($r.Problemas -join '; ') + ' ' + $sufijo + $extra) $r.Ubicacion) }
    return (New-Check 'saltos' 'BIEN' ('sin saltos nuevos del build en ' + $pares.Count + ' fichero(s) de build ' + $sufijo + $extra))
  }

  function Get-CheckMarcadores($Contexto) {
    $patron = [string]$Contexto.Cfg.MarcadoresProhibidos
    if ($patron -eq '') { return (New-Check 'marcadores' 'SIN MEDIR' 'sin MarcadoresProhibidos en los ajustes del repo') }
    $carpetas = @($Contexto.Cfg.MarcadoresCarpetas)
    if ($carpetas.Count -eq 0) { return (New-Check 'marcadores' 'SIN MEDIR' 'sin MarcadoresCarpetas en los ajustes del repo') }
    $regex = $null
    try { $regex = New-Object System.Text.RegularExpressions.Regex($patron) }
    catch { return (New-Check 'marcadores' 'MAL' ('MarcadoresProhibidos no es una expresion regular valida: ' + (Limit-Texto $_.Exception.Message 120))) }
    $existen = @()
    $faltan = @()
    foreach ($c in $carpetas) {
      $limpia = (([string]$c).Replace('\', '/')).Trim('/')
      $fuera = ($limpia -eq '' -or [System.IO.Path]::IsPathRooted([string]$c) -or $limpia -cmatch '(^|/)\.\.(/|$)')
      if (-not $fuera -and (Test-Path -LiteralPath (Join-Ruta $Contexto.Raiz $limpia) -PathType Container)) { $existen += $limpia } else { $faltan += [string]$c }
    }
    if ($existen.Count -eq 0) { return (New-Check 'marcadores' 'SIN MEDIR' ('ninguna carpeta de MarcadoresCarpetas existe: ' + ($faltan -join ', '))) }
    $hallazgos = @()
    foreach ($archivo in $Contexto.Archivos) {
      $dentro = $false
      foreach ($e in $existen) { if ($archivo.StartsWith($e + '/', [System.StringComparison]::Ordinal)) { $dentro = $true; break } }
      if (-not $dentro) { continue }
      $abs = Join-Ruta $Contexto.Raiz $archivo
      if (-not (Test-Path -LiteralPath $abs -PathType Leaf)) { continue }
      if ((New-Object System.IO.FileInfo($abs)).Length -gt 2097152) { continue }
      $texto = Read-TextoFichero -Ruta $abs
      if ($texto.IndexOf([char]0) -ge 0) { continue }
      $lineas = @($texto -split '\r?\n')
      for ($i = 0; $i -lt $lineas.Count; $i++) {
        if ($regex.IsMatch($lineas[$i])) { $hallazgos += ($archivo + ':' + ($i + 1)) }
      }
    }
    $donde = Join-Lista $existen 5
    if ($hallazgos.Count -gt 0) {
      return (New-Check 'marcadores' 'MAL' ($hallazgos.Count.ToString() + " coincidencia(s) de '" + $patron + "' en " + $donde) $hallazgos[0])
    }
    $nota = ''
    if ($faltan.Count -gt 0) { $nota = '; sin carpeta, ignorada: ' + ($faltan -join ', ') }
    return (New-Check 'marcadores' 'BIEN' ("sin coincidencias de '" + $patron + "' en " + $donde + $nota))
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
      $log = Invoke-Git -Repo $Contexto.Raiz -Argumentos @('log', '--reverse', '--format=%s', ($Contexto.Base + '..HEAD'))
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
