# probar-guias.ps1 - Pruebas de las guias, de los prompts y del README (contrato 5.12, 5.13 y 5.14). Solo ASCII.
# Los textos de estas carpetas van en UTF-8 con acentos: las pruebas los comparan sin acentos y sin mayusculas.
param([string]$Dir = '', [string]$Solo = '', [switch]$Conservar)
. (Join-Path $PSScriptRoot 'comun-pruebas.ps1')

$raiz = $script:KitRaiz
$patronModelo = '(?i)\b(?:gpt|claude|gemini|mai|grok|llama|o[1-9])-[a-z0-9.]+'
$patronRutaPersonal = '(?i)/home/[^/\s]+/|/Users/[^/\s]+/|[A-Za-z]:\\Users\\|%USERPROFILE%\\'

# El texto de un fichero del kit (UTF-8, sin BOM).
function Lee-Kit([string]$Rel) { return (Lee $raiz $Rel) }

function Existe-Kit([string]$Rel) { return (Test-Path -LiteralPath (Join-Ruta $raiz $Rel) -PathType Leaf) }

# Sin acentos y en minusculas, para comparar textos en castellano.
function Sin-Acentos([string]$Texto) {
  $d = $Texto.Normalize([System.Text.NormalizationForm]::FormD)
  $sb = New-Object System.Text.StringBuilder
  foreach ($c in $d.ToCharArray()) {
    if ([System.Globalization.CharUnicodeInfo]::GetUnicodeCategory($c) -ne [System.Globalization.UnicodeCategory]::NonSpacingMark) { [void]$sb.Append($c) }
  }
  return $sb.ToString().Normalize([System.Text.NormalizationForm]::FormC).ToLowerInvariant()
}

# Los titulos de nivel 2 ('## ...') de un texto, sin acentos y en minusculas.
function Get-Titulos([string]$Texto) {
  return @(($Texto -split "`r?`n") | Where-Object { $_ -match '^## ' } | ForEach-Object { (Sin-Acentos $_.Substring(3)).Trim() })
}

# Cuantas lineas lleva un texto (las vacias tambien cuentan).
function Cuenta-Lineas([string]$Texto) { return @($Texto.TrimEnd("`r", "`n") -split "`r?`n").Count }

# Comprueba que cada titulo esperado esta, empezando por esa palabra, y que van en ese orden.
function Comprueba-Titulos([string]$Que, [string]$Texto, [string[]]$Esperados) {
  $titulos = @(Get-Titulos $Texto)
  $pos = -1
  foreach ($e in $Esperados) {
    $i = -1
    for ($k = 0; $k -lt $titulos.Count; $k++) { if ($titulos[$k].StartsWith($e)) { $i = $k; break } }
    Comprueba ($Que + ': titulo ' + $e) ($i -ge 0) ($titulos -join ' | ')
    if ($i -ge 0) {
      Comprueba ($Que + ': ' + $e + ' va despues del anterior') ($i -gt $pos) ($titulos -join ' | ')
      $pos = $i
    }
  }
}

# Los -Parametros de los ejemplos de un texto que no existen en el param de su script. Un ejemplo es una linea de un bloque de codigo
# o un trozo entre comillas invertidas con '<script>.ps1' y despues sus argumentos. Devuelve textos 'script: -Parametro' o 'script: no existe'.
function Get-ParametrosInventados([string]$Texto, [string]$Kit) {
  $fragmentos = @()
  $dentro = $false
  foreach ($linea in @($Texto -split "`r?`n")) {
    if ($linea -match '^\s*```') { $dentro = -not $dentro; continue }
    if ($dentro) { $fragmentos += $linea }
    else { foreach ($m in [regex]::Matches($linea, '`([^`]+)`')) { $fragmentos += $m.Groups[1].Value } }
  }
  $malos = @()
  foreach ($f in $fragmentos) {
    $ocurrencias = @([regex]::Matches($f, '(?<![\w-])([A-Za-z][\w-]*)\.ps1\b'))
    for ($i = 0; $i -lt $ocurrencias.Count; $i++) {
      $m = $ocurrencias[$i]
      $fin = $f.Length
      if ($i + 1 -lt $ocurrencias.Count) { $fin = $ocurrencias[$i + 1].Index }
      $resto = $f.Substring($m.Index + $m.Length, $fin - $m.Index - $m.Length)
      $resto = [regex]::Replace($resto, '"[^"]*"|''[^'']*''', ' ')
      $nombres = @([regex]::Matches($resto, '(?<![\w-])-([A-Za-z][A-Za-z0-9]*)') | ForEach-Object { $_.Groups[1].Value })
      if ($nombres.Count -eq 0) { continue }
      $script = $null
      foreach ($rel in @(($m.Groups[1].Value + '.ps1'), ('tests/' + $m.Groups[1].Value + '.ps1'))) {
        $ruta = Join-Ruta $Kit $rel
        if (Test-Path -LiteralPath $ruta -PathType Leaf) { $script = $ruta; break }
      }
      if ($null -eq $script) { $malos += ($m.Groups[1].Value + '.ps1: no existe'); continue }
      $validos = @((Get-Command -Name $script).Parameters.Keys)
      foreach ($n in $nombres) {
        if ($validos -notcontains $n) { $malos += ($m.Groups[1].Value + '.ps1: -' + $n) }
      }
    }
  }
  return @($malos)
}

# Los huecos '<...>' de un texto que no se explican al principio. Un hueco esta explicado si su primera aparicion es una linea de lista
# '- <hueco>: lo que va ahi' y esa linea esta entre las primeras 20. Devuelve los huecos que no cumplen.
function Get-HuecosSinExplicar([string]$Texto) {
  $lineas = @($Texto -split "`r?`n")
  $huecos = @([regex]::Matches($Texto, '<[^<>\r\n`|]{2,40}>') | ForEach-Object { $_.Value } | Select-Object -Unique)
  $malos = @()
  foreach ($h in $huecos) {
    $primera = -1
    for ($i = 0; $i -lt $lineas.Count; $i++) { if ($lineas[$i].Contains($h)) { $primera = $i; break } }
    $explica = '^\s*[-*]\s+' + [regex]::Escape($h) + '\s*:\s*\S'
    if ($primera -lt 0 -or $primera -ge 20 -or $lineas[$primera] -notmatch $explica) { $malos += $h }
  }
  return @($malos)
}

# El cuerpo de la seccion '## <titulo>' del README: el titulo se busca sin acentos y empezando por esas palabras.
function Get-SeccionReadme([string]$Texto, [string]$Titulo) {
  $dentro = $false
  $cuerpo = @()
  foreach ($linea in @($Texto -split "`r?`n")) {
    if ($linea -match '^## ') { $dentro = (Sin-Acentos $linea.Substring(3)).Trim().StartsWith($Titulo); continue }
    if ($dentro) { $cuerpo += $linea }
  }
  return ($cuerpo -join "`n")
}

# Las primeras celdas (sin comillas invertidas ni espacios) de las filas de tabla de un texto.
function Get-PrimerasCeldas([string]$Texto) {
  $celdas = @()
  foreach ($linea in @($Texto -split "`r?`n")) {
    if ($linea -notmatch '^\|.*\|\s*$') { continue }
    $partes = @($linea.Trim().Trim('|') -split '\|')
    $celdas += $partes[0].Replace('`', '').Trim()
  }
  return @($celdas)
}

$casos = [ordered]@{
  'GUI-02 revisar.md tiene R1 a R8 con la forma exacta, los dos marcadores y un JSON de ejemplo que se lee' = {
    Comprueba 'existe guias/revisar.md' (Existe-Kit 'guias/revisar.md')
    $t = Lee-Kit 'guias/revisar.md'
    Comprueba-Titulos 'revisar.md' $t @('que buscar', 'reglas', 'que no debes decir', 'formato de la respuesta')
    Comprueba 'el titulo del documento' ((Sin-Acentos $t).StartsWith('# revisar una rama antes del push'))
    $nombres = @('Configuracion', 'Bean o arranque', 'Test que no puede fallar', 'Borrar o mover', 'Logica sin explicar', 'Error que se pierde', 'Transaccion o Batch', 'Otro fallo')
    $lineas = @(($t -split "`r?`n") | ForEach-Object { [regex]::Match($_, '^- R([1-9]) ([^:]+): (\S.*)$') } | Where-Object { $_.Success })
    Igual 'ocho reglas' 8 $lineas.Count
    for ($i = 0; $i -lt $lineas.Count; $i++) {
      Igual ('la regla R' + ($i + 1) + ' va en su sitio') ('R' + ($i + 1)) ('R' + $lineas[$i].Groups[1].Value)
      Igual ('el nombre de R' + ($i + 1)) (Sin-Acentos $nombres[$i]) (Sin-Acentos $lineas[$i].Groups[2].Value)
    }
    $bloque = [regex]::Match($t, '(?ms)^<<<REVISION[ \t]*\r?\n(.*?)\r?\n[ \t]*REVISION>>>[ \t]*$')
    Comprueba 'los dos marcadores, cada uno en su linea' $bloque.Success
    Igual 'el marcador de apertura sale una vez' 1 @([regex]::Matches($t, '(?m)^<<<REVISION[ \t]*$')).Count
    Igual 'el marcador de cierre sale una vez' 1 @([regex]::Matches($t, '(?m)^[ \t]*REVISION>>>[ \t]*$')).Count
    if ($bloque.Success) {
      $j = $null
      try { $j = $bloque.Groups[1].Value | ConvertFrom-Json } catch { $j = $null }
      Comprueba 'el JSON de ejemplo se lee' ($null -ne $j) $bloque.Groups[1].Value
      if ($null -ne $j) {
        Comprueba 'lleva la clave falta' ($null -ne $j.PSObject.Properties['falta'])
        $h = @($j.hallazgos)
        Comprueba 'lleva al menos un hallazgo' ($h.Count -ge 1)
        foreach ($x in $h) {
          Comprueba 'la regla es R1 a R8' ([string]$x.regla -cmatch '^R[1-8]$') ([string]$x.regla)
          Comprueba 'el lado es nuevo o antes' (@('nuevo', 'antes') -ccontains [string]$x.lado) ([string]$x.lado)
          Comprueba 'la linea es un entero desde 1' ((($x.linea -is [int]) -or ($x.linea -is [long])) -and [int64]$x.linea -ge 1) ([string]$x.linea)
          $cita = [string]$x.cita
          Comprueba 'la cita tiene 6 a 120 caracteres sin espacios' (($cita -replace '\s', '').Length -ge 6 -and $cita.Length -le 120) $cita
          Comprueba 'que_pasa tiene 1 a 300 caracteres' (([string]$x.que_pasa).Length -ge 1 -and ([string]$x.que_pasa).Length -le 300)
          Comprueba 'el fichero es una ruta relativa' (-not [string]::IsNullOrEmpty([string]$x.fichero) -and -not ([string]$x.fichero).StartsWith('/'))
        }
      }
    }
    Comprueba 'dice como mucho 10 hallazgos' ((Sin-Acentos $t) -match 'como mucho 10 hallazgos')
    Comprueba 'dice que ante la duda no lo pongas' ((Sin-Acentos $t) -match 'ante la duda')
    Comprueba 'dice que solo lee' ((Sin-Acentos $t) -match 'solo lees')
  }

  'GUI-03 ninguna guia pasa de su tope de lineas ni lleva un id de modelo' = {
    $topes = [ordered]@{ 'guias/minimalista.md' = 60; 'guias/copilot-instructions.md' = 30; 'guias/revisar.md' = 100; 'guias/memoria-repo.md' = 100 }
    foreach ($rel in $topes.Keys) {
      Comprueba ('existe ' + $rel) (Existe-Kit $rel)
      if (-not (Existe-Kit $rel)) { continue }
      $t = Lee-Kit $rel
      $n = Cuenta-Lineas $t
      Comprueba ($rel + ' tiene ' + $n + ' lineas, el tope es ' + $topes[$rel]) ($n -le $topes[$rel]) "$n"
      Comprueba ($rel + ' no lleva un id de modelo') (-not [regex]::IsMatch($t, $patronModelo)) ([regex]::Match($t, $patronModelo).Value)
      Comprueba ($rel + ' no lleva rutas personales') (-not [regex]::IsMatch($t, $patronRutaPersonal)) ([regex]::Match($t, $patronRutaPersonal).Value)
    }
    foreach ($f in @(Get-ChildItem -LiteralPath (Join-Ruta $raiz 'guias') -File -Filter '*.md')) {
      $t = [System.IO.File]::ReadAllText($f.FullName, (New-Object System.Text.UTF8Encoding($false)))
      Comprueba ($f.Name + ' no lleva un id de modelo') (-not [regex]::IsMatch($t, $patronModelo)) ([regex]::Match($t, $patronModelo).Value)
    }
  }

  'GUI-04 el prompt de arreglar.ps1 hecho con el juguete lleva java-arreglar.md entera, sin cambios' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-Juguete $esc
    $env:FALSO_COPILOT = 'nada'
    $r = Lanzar (Join-Path $esc.Kit 'arreglar.ps1') @('-Test', 'CalculadoraTest', '-Repo', $repo, '-Intentos', '1') 120
    $prompts = @(Lee-Registro $esc 'copilot' | ForEach-Object { [string]$_.prompt } | Where-Object { $_ -ne '' })
    Comprueba 'Copilot recibio un prompt' ($prompts.Count -ge 1) $r.Texto
    $guia = [System.IO.File]::ReadAllText((Join-Ruta $raiz 'guias/java-arreglar.md'), (New-Object System.Text.UTF8Encoding($false)))
    Comprueba 'el prompt lleva la guia entera' ($prompts.Count -ge 1 -and $prompts[0].Replace("`r`n", "`n").Contains($guia.Replace("`r`n", "`n"))) ($prompts -join '|')
    Comprueba 'y la lleva al principio' ($prompts.Count -ge 1 -and $prompts[0].StartsWith($guia))
    Comprueba 'la guia que va en el kit es la medida (ver GUI-01)' (Existe-Kit 'guias/java-arreglar.md')
  }

  'GUI-05 minimalista.md, memoria-repo.md y copilot-instructions.md llevan lo que dice el contrato' = {
    foreach ($rel in @('guias/minimalista.md', 'guias/memoria-repo.md', 'guias/copilot-instructions.md')) { Comprueba ('existe ' + $rel) (Existe-Kit $rel) }
    $m = Sin-Acentos (Lee-Kit 'guias/minimalista.md')
    $escalera = @('no hace falta', 'ya esta en el repo', 'el jdk lo hace', 'spring lo hace', 'dependencia del pom', 'una linea', 'lo minimo')
    $pos = -1
    foreach ($paso in $escalera) {
      $i = $m.IndexOf($paso)
      Comprueba ('la escalera tiene: ' + $paso) ($i -ge 0)
      if ($i -ge 0) { Comprueba ('la escalera va en orden: ' + $paso) ($i -gt $pos); $pos = $i }
    }
    foreach ($regla in @('dependencias', 'interfaz', 'helper', 'causa', 'tests')) { Comprueba ('las reglas hablan de ' + $regla) ($m.Contains($regla)) }
    foreach ($limite in @('cuando no recortar', 'frontera', 'transaccion', 'perdida de datos', 'seguridad')) { Comprueba ('el limite: ' + $limite) ($m.Contains($limite)) }
    $ultima = @((Lee-Kit 'guias/minimalista.md') -split "`r?`n" | Where-Object { $_.Trim() -ne '' })[-1]
    Igual 'la ultima linea da el credito' 'Adaptado de minimalist y ponytail (MIT)' $ultima.Trim()

    $r = Lee-Kit 'guias/memoria-repo.md'
    Comprueba-Titulos 'memoria-repo.md' $r @('que es', 'estado actual', 'decisiones', 'trampas', 'siguiente paso', 'registro')
    $rs = Sin-Acentos $r
    Comprueba 'memoria-repo.md: solo practicas no estandar y decisiones' ($rs -match 'no estandar' -and $rs -match 'decisiones')
    Comprueba 'memoria-repo.md: no resume el repo' ($rs -match 'resum')

    $c = Lee-Kit 'guias/copilot-instructions.md'
    $cs = Sin-Acentos $c
    Comprueba 'copilot-instructions.md: comandos con marcadores' ($c -match '<[a-z][^>\r\n]*>')
    foreach ($palabra in @('commit', 'push', 'tests', 'spring boot', 'maven')) { Comprueba ('copilot-instructions.md habla de ' + $palabra) ($cs.Contains($palabra)) }
    Comprueba 'copilot-instructions.md: lo que no se deduce del codigo' ($cs -match 'no se deduc')
  }

  'PRM-01 estan los 6 ficheros de prompts, con sus secciones obligatorias' = {
    foreach ($rel in @('plantilla-contrato.md', 'escritor-tdd.md', 'verificador.md', 'quien-decide.md', 'plan.ejemplo.json', 'que-funciona.md')) {
      Comprueba ('existe prompts/' + $rel) (Existe-Kit ('prompts/' + $rel))
    }
    $p = Lee-Kit 'prompts/plantilla-contrato.md'
    Comprueba-Titulos 'plantilla-contrato.md' $p @('para que', 'quien ya lo hizo', 'nunca', 'interfaz', 'comportamiento', 'entradas raras', 'terminado cuando', 'sin probar')
    $ps = Sin-Acentos $p
    foreach ($w in @('adoptar', 'adaptar', 'construir', 'fuente', 'motivo')) { Comprueba ('la plantilla habla de ' + $w) ($ps.Contains($w)) }
    Comprueba 'la plantilla pide IDs de tipo P, N e I' ($p -cmatch '\bP\b' -and $p -cmatch '\bN\b' -and $p -cmatch '\bI\b')

    $e = Lee-Kit 'prompts/escritor-tdd.md'
    Comprueba-Titulos 'escritor-tdd.md' $e @('ficheros que lees y que tocas', 'primero el test en rojo', 'despues el codigo', 'lo que no tocas', 'informe')
    $es = Sin-Acentos $e
    foreach ($w in @('lista cerrada', 'rojo', '40 lineas', 'tabla')) { Comprueba ('el escritor habla de ' + $w) ($es.Contains($w)) }

    $v = Lee-Kit 'prompts/verificador.md'
    Comprueba-Titulos 'verificador.md' $v @('quien eres', 'como verificas', 'hallazgos', 'informe')
    $vs = Sin-Acentos $v
    foreach ($w in @('no eres el autor', 'casos propios', 'reproduccion', 'refut', 'defecto', 'observacion', 'repite.ps1', '40 lineas')) { Comprueba ('el verificador habla de ' + $w) ($vs.Contains($w)) }

    $q = Lee-Kit 'prompts/quien-decide.md'
    Comprueba-Titulos 'quien-decide.md' $q @('quien eres', 'como decides', 'que le llega al usuario')
    $qs = Sin-Acentos $q
    foreach ($w in @('unico que edita el contrato', 'datos', 'refut', 'decisiones')) { Comprueba ('quien-decide habla de ' + $w) ($qs.Contains($w)) }

    $f = Lee-Kit 'prompts/que-funciona.md'
    Comprueba-Titulos 'que-funciona.md' $f @('que funciona', 'que no')
    $fs = Sin-Acentos $f
    foreach ($cifra in @('45/45', '35/45', '36/39', '20/39', '14[,.]7', '27[,.]5', '0/97', '5/10', '95/97', '97/97')) {
      Comprueba ('que-funciona.md lleva ' + $cifra) ($fs -match $cifra)
    }
    foreach ($w in @('auto-complacientes', 'negativo', 'integracion', 'puerta', 'mapa', 'fuente')) { Comprueba ('que-funciona.md habla de ' + $w) ($fs.Contains($w)) }
    Comprueba 'que-funciona.md: tablas' (@(($f -split "`r?`n") | Where-Object { $_ -match '^\|.*\|\s*$' }).Count -ge 10)
  }

  'PRM-02 plan.ejemplo.json se lee con ConvertFrom-Json, tiene las claves del plan y cumple las reglas de Test-Plan' = {
    $ruta = Join-Ruta $raiz 'prompts/plan.ejemplo.json'
    Comprueba 'existe' (Test-Path -LiteralPath $ruta -PathType Leaf)
    $plan = [System.IO.File]::ReadAllText($ruta, (New-Object System.Text.UTF8Encoding($false))) | ConvertFrom-Json
    Igual 'version' 1 $plan.version
    Comprueba 'args_tests es una lista con -B' (@($plan.args_tests).Count -ge 1 -and @($plan.args_tests) -contains '-B')
    $tareas = @($plan.tareas)
    Igual 'dos tareas' 2 $tareas.Count
    $vistos = @()
    foreach ($t in $tareas) {
      foreach ($clave in @('id', 'titulo', 'prompt', 'escribe', 'ids', 'exige_casos', 'depende')) {
        Comprueba ('la tarea ' + $t.id + ' lleva ' + $clave) ($null -ne $t.PSObject.Properties[$clave])
      }
      Comprueba ('el id ' + $t.id + ' no se repite') ($vistos -notcontains [string]$t.id)
      foreach ($d in @($t.depende)) { Comprueba ('depende de una tarea anterior: ' + $d) ($vistos -contains [string]$d) }
      $vistos += [string]$t.id
      Comprueba ('escribe de ' + $t.id + ' no esta vacio') (@($t.escribe).Count -ge 1)
      foreach ($e in @($t.escribe)) {
        Comprueba ('escribe relativo y sin ..: ' + $e) (-not [string]::IsNullOrWhiteSpace([string]$e) -and -not ([string]$e).StartsWith('/') -and -not ([string]$e).Contains('..') -and ([string]$e) -notmatch '^[A-Za-z]:' -and -not ([string]$e).StartsWith('\'))
      }
      Comprueba ('ids de ' + $t.id + ' tienen la forma ABC-01') (@($t.ids | Where-Object { [string]$_ -cnotmatch '^[A-Z]{3}-\d{2}$' }).Count -eq 0)
      Comprueba ('exige_casos de ' + $t.id + ' es booleano') ($t.exige_casos -is [bool])
      Comprueba ('el prompt de ' + $t.id + ' no esta vacio') (([string]$t.prompt).Trim().Length -gt 20)
    }
    Igual 'la primera no depende de nadie' 0 @($tareas[0].depende).Count
    Comprueba 'la segunda depende de la primera' (@($tareas[1].depende) -contains [string]$tareas[0].id)
    Comprueba 'alguna tarea lleva IDs' (@($tareas | ForEach-Object { @($_.ids) }).Count -ge 1)
    $texto = [System.IO.File]::ReadAllText($ruta, (New-Object System.Text.UTF8Encoding($false)))
    Comprueba 'ninguna clave empieza por modelo' (-not [regex]::IsMatch($texto, '(?i)"modelo[^"]*"\s*:'))
    if (Get-Command -Name Test-Plan -ErrorAction SilentlyContinue) {
      $errores = @(Test-Plan -Ruta $ruta)
      Igual 'Test-Plan no da errores' 0 $errores.Count
    }
  }

  'PRM-03 ningun prompt lleva rutas personales, ids de modelo ni nombres de fichero de los scripts anteriores' = {
    $permitidos = @('arreglar.ps1', 'antes-del-push.ps1', 'probar-en-vdi.ps1', 'probar-todo.ps1', 'medir.ps1', 'revisar.ps1', 'sonar.ps1', 'checks-pr.ps1', 'bucle.ps1', 'repite.ps1')
    foreach ($f in @(Get-ChildItem -LiteralPath (Join-Ruta $raiz 'prompts') -File)) {
      $t = [System.IO.File]::ReadAllText($f.FullName, (New-Object System.Text.UTF8Encoding($false)))
      Comprueba ($f.Name + ' no lleva rutas personales') (-not [regex]::IsMatch($t, $patronRutaPersonal)) ([regex]::Match($t, $patronRutaPersonal).Value)
      Comprueba ($f.Name + ' no lleva un id de modelo') (-not [regex]::IsMatch($t, $patronModelo)) ([regex]::Match($t, $patronModelo).Value)
      $nombres = @([regex]::Matches($t, '(?<![\w.-])([A-Za-z][\w-]*\.(?:ps1|sh|bat|cmd))\b') | ForEach-Object { $_.Groups[1].Value })
      foreach ($n in $nombres) {
        $conocido = ($permitidos -contains $n) -or (Existe-Kit $n) -or (Existe-Kit ('tests/' + $n)) -or (Existe-Kit ('lib/' + $n))
        Comprueba ($f.Name + ' nombra ' + $n + ', que no es un script del kit') $conocido
      }
      $octetos = [System.IO.File]::ReadAllBytes($f.FullName)
      Comprueba ($f.Name + ' no es un fichero con BOM') (-not ($octetos.Length -ge 3 -and $octetos[0] -eq 0xEF -and $octetos[1] -eq 0xBB -and $octetos[2] -eq 0xBF))
    }
  }

  'PRM-04 medidas/probado.tsv solo lleva la cabecera de 8 columnas, separada por tabuladores' = {
    Comprueba 'existe' (Existe-Kit 'medidas/probado.tsv')
    $t = Lee-Kit 'medidas/probado.tsv'
    $lineas = @(($t -split "`r?`n") | Where-Object { $_ -ne '' })
    Igual 'una sola linea' 1 $lineas.Count
    Igual 'la cabecera' "fecha`tcomponente`thipotesis`tantes`tdespues`tcoste`tveredicto`tfuente" $lineas[0]
  }

  'PRM-05 que-funciona.md y el README dicen lo mismo de quien midio; 35/45 y 36/45 son dos medidas, cada una con su fuente' = {
    $f = Lee-Kit 'prompts/que-funciona.md'
    $fs = Sin-Acentos $f
    Comprueba 'lleva la cifra de tokens medida: 19,8 %' ($fs -match '19[,.]8\s*%')
    Comprueba 'no lleva la cifra de tokens vieja: -27 %' ($fs -notmatch '[-\u2212]\s*27\s*%')
    $filas = @(($f -split "`r?`n") | Where-Object { $_ -match '^\|.*\|\s*$' })
    $filaRef = @($filas | Where-Object { $_.Contains('45/45') })
    $filaRep = @($filas | Where-Object { $_.Contains('36/45') })
    Igual 'una fila con 45/45' 1 $filaRef.Count
    Igual 'una fila con 36/45' 1 $filaRep.Count
    if ($filaRef.Count -eq 1 -and $filaRep.Count -eq 1) {
      $r = Sin-Acentos $filaRef[0]
      $p = Sin-Acentos $filaRep[0]
      Comprueba 'la fila de 45/45 lleva tambien 35/45' ($r.Contains('35/45')) $filaRef[0]
      Comprueba 'la fila de 45/45 dice que es la medida de referencia' ($r.Contains('referencia')) $filaRef[0]
      Comprueba 'la fila de 45/45 dice sobre cuantas ejecuciones' ($r -match '\d+ tareas.*\d+ veces') $filaRef[0]
      Comprueba 'la fila de 36/45 dice que es la repeticion' ($p.Contains('repeticion')) $filaRep[0]
      Comprueba 'la fila de 36/45 dice que son dos medidas distintas' ($p.Contains('dos medidas distintas')) $filaRep[0]
      Comprueba 'la fila de 36/45 dice sobre cuantas ejecuciones' ($p -match '45 ejecuciones') $filaRep[0]
      Comprueba 'cada fila lleva su fuente con fecha' (([regex]::Matches($r, '\d\d-12')).Count -ge 1 -and ([regex]::Matches($p, '\d\d-12')).Count -ge 1) ($filaRef[0] + ' / ' + $filaRep[0])
      $fechaRef = [regex]::Match($r, '\d\d-12').Value
      $fechaRep = [regex]::Match($p, '\d\d-12').Value
      Comprueba 'las dos fuentes son de dias distintos' ($fechaRef -ne $fechaRep) ($fechaRef + ' / ' + $fechaRep)
    }
    $patron = 'Estas cifras se midieron con[^.\r\n]*\.'
    $enFunciona = [regex]::Match($f, $patron).Value
    $enReadme = [regex]::Match((Lee-Kit 'README.md'), $patron).Value
    Comprueba 'que-funciona.md lleva la frase de quien midio' ($enFunciona -ne '')
    Comprueba 'el README lleva la frase de quien midio' ($enReadme -ne '')
    Igual 'la frase es la misma en los dos' $enFunciona $enReadme
    Comprueba 'la frase dice que no fue con Copilot' ((Sin-Acentos $enFunciona) -match 'no con copilot') $enFunciona
  }

  'PRM-06 escritor-tdd.md y verificador.md: sin commit del agente, sin jaula, orden de tests del proyecto y cada hueco explicado' = {
    foreach ($nombre in @('escritor-tdd.md', 'verificador.md')) {
      $t = Lee-Kit ('prompts/' + $nombre)
      $s = Sin-Acentos $t
      Comprueba ($nombre + ' no habla de la jaula') (-not $s.Contains('jaula')) ([regex]::Match($s, '.{20}jaula.{20}').Value)
      Comprueba ($nombre + ' no manda probar-todo.ps1') (-not $s.Contains('probar-todo')) ''
      Comprueba ($nombre + ' llama a la bateria la orden de tests del proyecto') ($s.Contains('la orden de tests de tu proyecto (por ejemplo, `mvn test`)')) ''
      Comprueba ($nombre + ' dice que no hace commit') ($s -match 'no hag(?:as|o) commit|sin hacer commit|no haces commit') ''
      Comprueba ($nombre + ' no manda git add ni git commit') ($s -notmatch 'git add|git commit') ([regex]::Match($s, '.{20}git (?:add|commit).{20}').Value)
      $sinExplicar = @(Get-HuecosSinExplicar $t)
      Igual ($nombre + ': huecos sin explicar al principio') '' ($sinExplicar -join ', ')
    }
    $e = Sin-Acentos (Lee-Kit 'prompts/escritor-tdd.md')
    Comprueba 'el escritor dice que la persona hace dos commits' ($e -match 'persona.{0,40}dos commits')
    Comprueba 'el escritor dice que uno lleva las pruebas en rojo y otro el codigo' ($e -match 'pruebas en rojo' -and $e -match 'otro con el codigo')
    Comprueba 'el escritor no entrega una lista de commits' (-not $e.Contains('los commits, uno por linea'))
    $mal = Get-HuecosSinExplicar "# T`n`nTrabajas en <pieza>.`n`n- <pieza>: la pieza`n"
    Igual 'un hueco usado antes de explicarlo se marca' '<pieza>' ($mal -join ', ')
    $bien = Get-HuecosSinExplicar "# T`n`n- <pieza>: la pieza que escribes`n`nTrabajas en <pieza>.`n"
    Igual 'un hueco explicado primero no se marca' '' ($bien -join ', ')
  }

  'PRM-07 plan.ejemplo.json usa el paquete y los metodos reales del juguete' = {
    $ruta = Join-Ruta $raiz 'prompts/plan.ejemplo.json'
    $texto = [System.IO.File]::ReadAllText($ruta, (New-Object System.Text.UTF8Encoding($false)))
    $plan = $texto | ConvertFrom-Json
    $fuente = Lee-Kit 'lib/juguete/Calculadora.java'
    $paquete = [regex]::Match($fuente, 'package\s+([\w.]+)\s*;').Groups[1].Value
    $carpeta = $paquete.Replace('.', '/')
    $metodos = @([regex]::Matches($fuente, 'public\s+[\w<>\[\]]+\s+(\w+)\s*\(') | ForEach-Object { $_.Groups[1].Value })
    Igual 'el paquete del juguete' 'com.ejemplo' $paquete
    Comprueba 'el juguete tiene sumar' ($metodos -contains 'sumar') ($metodos -join ',')
    $tareas = @($plan.tareas)
    Igual 'dos tareas' 2 $tareas.Count
    Comprueba 'la primera escribe en la carpeta de codigo del paquete real' (@($tareas[0].escribe) -contains ('src/main/java/' + $carpeta + '/**')) (@($tareas[0].escribe) -join ',')
    Comprueba 'la segunda escribe en la carpeta de tests del paquete real' (@($tareas[1].escribe) -contains ('src/test/java/' + $carpeta + '/**')) (@($tareas[1].escribe) -join ',')
    Comprueba 'ninguna ruta usa un paquete que no existe' (-not [regex]::IsMatch($texto, 'java/ejemplo/')) ''
    Comprueba 'los prompts nombran la clase del juguete' ($texto.Contains('Calculadora') -and $texto.Contains($paquete)) ''
    foreach ($m in $metodos) { Comprueba ('los prompts nombran el metodo real ' + $m) ($texto.Contains($m)) '' }
    foreach ($inventado in @('dividir', 'restar', 'multiplicar')) {
      if ($texto.Contains($inventado)) {
        $crea = ([string]$tareas[1].prompt) -match ('(?i)crea[^.]*' + $inventado) -and ([string]$tareas[0].prompt).Contains($inventado)
        Comprueba ('el metodo ' + $inventado + ' no existe: una tarea lo crea con su test antes') $crea ''
      }
    }
  }

  'PRM-08 plan.ejemplo.json encaja con el juguete tal como es: T1 arregla sumar, que esta roto, y T2 anade un test y simplifica en verde' = {
    $texto = [System.IO.File]::ReadAllText((Join-Ruta $raiz 'prompts/plan.ejemplo.json'), (New-Object System.Text.UTF8Encoding($false)))
    $tareas = @(($texto | ConvertFrom-Json).tareas)
    $fuente = Lee-Kit 'lib/juguete/Calculadora.java'
    $test = Lee-Kit 'lib/juguete/CalculadoraTest.java'
    Comprueba 'el juguete trae sumar roto a proposito' ($fuente.Contains('return a - b;')) $fuente
    $t1 = $tareas[0]
    $p1 = Sin-Acentos ([string]$t1.prompt)
    Comprueba 'T1 dice que sumar esta roto' ($p1 -match 'sumar' -and $p1 -match 'roto') $p1
    Comprueba 'T1 pide que CalculadoraTest pase' ($p1 -match 'calculadoratest' -and $p1 -match 'pase') $p1
    Comprueba 'T1 solo escribe codigo' (@($t1.escribe | Where-Object { ([string]$_) -match 'src/test/' }).Count -eq 0) (@($t1.escribe) -join ',')
    foreach ($id in @($t1.ids)) { Comprueba ('T1 no escribe tests: su ID ' + $id + ' tiene que estar ya en el test del juguete') ($test.Contains([string]$id) -or $test.Contains(([string]$id).Replace('-', '_'))) $test }
    Comprueba 'T1 sin IDs no exige casos' ((@($t1.ids).Count -gt 0) -or ($t1.exige_casos -eq $false)) ''
    $t2 = $tareas[1]
    $p2 = Sin-Acentos ([string]$t2.prompt)
    Comprueba 'T2 depende de T1' (@($t2.depende) -contains [string]$t1.id) ''
    Comprueba 'T2 escribe tests y codigo' ((@($t2.escribe | Where-Object { ([string]$_) -match 'src/test/' }).Count -ge 1) -and (@($t2.escribe | Where-Object { ([string]$_) -match 'src/main/' }).Count -ge 1)) (@($t2.escribe) -join ',')
    Comprueba 'T2 lleva IDs nuevos' (@($t2.ids).Count -ge 1) ''
    Comprueba 'T2 anade un test y simplifica, todo en verde' ($p2 -match 'test' -and $p2 -match 'simplifica' -and $p2 -match 'verde') $p2
    foreach ($falso in @('lo que sumar hace hoy', 'da la vuelta', 'Integer.MAX_VALUE')) { Comprueba ('ninguna tarea dice algo falso del juguete: ' + $falso) (-not $texto.Contains($falso)) $texto }
  }

  'RDM-06 el README define cada palabra la primera vez que sale' = {
    $lineas = @((Lee-Kit 'README.md') -split "`r?`n" | ForEach-Object { Sin-Acentos $_ })
    $terminos = @(
      @{ Que = 'credito'; Busca = 'credito'; Debe = 'unidad' },
      @{ Que = 'ejecucion'; Busca = 'ejecucion'; Debe = 'una tarea que el agente intento una vez' },
      @{ Que = 'guia'; Busca = '\bguia\b'; Debe = 'texto' },
      @{ Que = 'especificacion'; Busca = 'especificacion'; Debe = 'texto que dice' },
      @{ Que = '.psd1'; Busca = '\.psd1'; Debe = 'fichero de texto' },
      @{ Que = 'JSKIT_CONFIG'; Busca = 'jskit_config'; Debe = 'java-scripts kit' },
      @{ Que = 'VDI'; Busca = '\bvdi\b'; Debe = 'escritorio virtual' },
      @{ Que = 'carpeta de trabajo'; Busca = 'carpeta de trabajo'; Debe = '.trabajo' }
    )
    foreach ($t in $terminos) {
      $primera = @($lineas | Where-Object { $_ -match $t.Busca } | Select-Object -First 1)
      Comprueba ('sale ' + $t.Que) ($primera.Count -eq 1) ''
      if ($primera.Count -eq 1) { Comprueba ('la primera vez que sale ' + $t.Que + ' lo define (lleva "' + $t.Debe + '")') ($primera[0].Contains($t.Debe)) $primera[0] }
    }
  }

  'RDM-07 Instalar dice que hace falta, donde van el modelo y el tope y que pasa si faltan; TopePorLlamada va en Ajustes locales' = {
    $t = Lee-Kit 'README.md'
    $inst = Sin-Acentos (Get-SeccionReadme $t 'instalar')
    $ajus = Sin-Acentos (Get-SeccionReadme $t 'ajustes locales')
    foreach ($w in @('powershell', 'git', 'java', 'maven', 'copilot')) { Comprueba ('Instalar nombra ' + $w) ($inst -match ('\b' + $w + '\b')) '' }
    Comprueba 'Instalar dice que gh es opcional' ($inst -match '\bgh\b[^\r\n]*opcional|opcional[^\r\n]*\bgh\b') ''
    Comprueba 'Instalar dice como se ve el nombre del modelo' ($inst.Contains('/model')) ''
    Comprueba 'Instalar dice que las claves obligatorias son dos' ($inst.Contains('dos claves')) ''
    Comprueba 'Instalar nombra Modelo y TopeCreditos' ($inst.Contains('modelo =') -and $inst.Contains('topecreditos =')) ''
    Comprueba 'Instalar dice que se pueden dar al lanzar el script' ($inst.Contains('-topecreditos')) ''
    Comprueba 'Instalar dice que si faltan sale el codigo 2 sin gastar' ($inst -match 'falta[^\r\n]*codigo 2[^\r\n]*no gasta') ''
    Comprueba 'Instalar no explica la llamada colgada' (-not $inst.Contains('cuelg')) ''
    Comprueba 'Ajustes locales explica TopePorLlamada' ($ajus.Contains('topeporllamada')) ''
    Comprueba 'Ajustes locales dice la llamada colgada' ($ajus.Contains('cuelg')) ''
    Comprueba 'Ajustes locales recomienda 3' ($ajus -match 'recomendad[^\r\n]*\b3\b') ''
    Comprueba 'Ajustes locales explica los niveles de esfuerzo' ($ajus.Contains('low') -and $ajus.Contains('xhigh')) ''
    Comprueba 'Ajustes locales dice que normas van en el fichero del repo' ($ajus.Contains('titulopatron') -and $ajus.Contains('coberturaminimalineas')) ''
    Comprueba 'Ajustes locales dice quien gana' ($ajus -match '\bgana\b') ''
    Comprueba 'no dice que no haga falta instalar nada mas' (-not (Sin-Acentos $t).Contains('nada mas que')) ''
    $mentira = [regex]::Match((Sin-Acentos $t), 'de mentira para ([^.]*)\.').Groups[1].Value
    Comprueba 'dice con que programas de mentira se prueba' ($mentira -ne '') ''
    Comprueba 'no hay git de mentira' ($mentira -notmatch '\bgit\b') $mentira
  }

  'RDM-08 el README lleva la tabla de las 9 comprobaciones de antes-del-push y la de los resultados de arreglar' = {
    $uso = Get-SeccionReadme (Lee-Kit 'README.md') 'uso pieza a pieza'
    $celdas = @(Get-PrimerasCeldas $uso)
    $comprobaciones = @($celdas | Where-Object { @('veredicto', 'rama', 'tests', 'cobertura', 'puertas', 'saltos', 'marcadores', 'parent', 'titulo') -contains $_ })
    Igual 'las 9 comprobaciones, en orden' 'veredicto rama tests cobertura puertas saltos marcadores parent titulo' ($comprobaciones -join ' ')
    $resultados = @($celdas | Where-Object { @('PASA', 'NO_PASA', 'YA_PASA', 'ENTORNO', 'PARADA_SEGURIDAD') -contains $_ })
    Igual 'los 5 resultados de arreglar' 'PASA NO_PASA YA_PASA ENTORNO PARADA_SEGURIDAD' ($resultados -join ' ')
    foreach ($fila in @(($uso -split "`r?`n") | Where-Object { $_ -match '^\|.*\|\s*$' })) {
      $partes = @($fila.Trim().Trim('|') -split '\|')
      $c = $partes[0].Replace('`', '').Trim()
      if (@('veredicto', 'rama', 'tests', 'cobertura', 'puertas', 'saltos', 'marcadores', 'parent', 'titulo', 'PASA', 'NO_PASA', 'YA_PASA', 'ENTORNO', 'PARADA_SEGURIDAD') -contains $c) {
        Comprueba ('la fila ' + $c + ' dice lo que mira o lo que significa') ($partes.Count -ge 2 -and $partes[1].Trim().Length -ge 25) $fila
      }
    }
    Comprueba 'dice que SIN MEDIR nombra la clave que falta' ((Sin-Acentos $uso) -match 'sin medir[^\r\n]*(?:falta|nombra)') ''
  }

  'RDM-09 los codigos 4 y 9 dicen que no se permite y donde queda error.log; las cifras dicen con que se comparan y sobre cuantas ejecuciones' = {
    $t = Lee-Kit 'README.md'
    $codigos = Get-SeccionReadme $t 'codigos de salida'
    $f4 = @(($codigos -split "`r?`n") | Where-Object { $_ -match '^\|\s*4\s*\|' })
    $f9 = @(($codigos -split "`r?`n") | Where-Object { $_ -match '^\|\s*9\s*\|' })
    Igual 'una fila del 4' 1 $f4.Count
    Igual 'una fila del 9' 1 $f9.Count
    if ($f4.Count -eq 1) {
      $s4 = Sin-Acentos $f4[0]
      Comprueba 'el 4 dice mover ramas o refs' ($s4 -match 'rama' -and $s4 -match 'ref') $f4[0]
      Comprueba 'el 4 dice tocar los tests protegidos' ($s4 -match 'tests protegidos') $f4[0]
      Comprueba 'el 4 dice manipular la foto y que es' ($s4 -match 'foto' -and $s4 -match 'copia') $f4[0]
    }
    if ($f9.Count -eq 1) {
      $s9 = Sin-Acentos $f9[0]
      Comprueba 'el 9 dice donde queda error.log' ($s9.Contains('error.log') -and $s9.Contains('carpeta de trabajo')) $f9[0]
    }
    $gana = Sin-Acentos (Get-SeccionReadme $t 'que ganas')
    foreach ($linea in @($gana -split "`r?`n" | Where-Object { $_ -match '\d+ de \d+|\d+,\d+ ?%' })) {
      Comprueba 'una cifra dice sobre cuantas ejecuciones' ($linea.Contains('ejecuciones')) $linea
      Comprueba 'una cifra dice con que se compara' ($linea -match 'frente a') $linea
    }
    Comprueba 'dice el 19,8 % de tokens y el 14,7 % de coste' ($gana.Contains('19,8') -and $gana.Contains('14,7')) ''
    Comprueba 'no nombra el modelo pequeno' ((Sin-Acentos $t) -notmatch '\b(?:haiku|sonnet|opus|fable)\b') ''
  }

  'RDM-10 el README no usa orden, contrato ni build, y no deja siglas sin explicar' = {
    $t = Sin-Acentos (Lee-Kit 'README.md')
    $sinEnlaces = $t.Replace('docs/contrato.md', '')
    Comprueba 'no dice orden ni ordenes' (-not [regex]::IsMatch($sinEnlaces, '\bordenes?\b')) ([regex]::Match($sinEnlaces, '.{25}\bordenes?\b.{25}').Value)
    Comprueba 'no dice contrato (salvo en el enlace)' (-not [regex]::IsMatch($sinEnlaces, '\bcontrato\b')) ([regex]::Match($sinEnlaces, '.{25}\bcontrato\b.{25}').Value)
    Comprueba 'no dice build' (-not [regex]::IsMatch($sinEnlaces, '\bbuild\b')) ([regex]::Match($sinEnlaces, '.{25}\bbuild\b.{25}').Value)
    Comprueba 'no cita papers' (-not [regex]::IsMatch($sinEnlaces, 'et al|arxiv|\(\d{4}\)')) ''
    Comprueba 'dice que son minimalist y ponytail' ($t.Contains('minimalist') -and $t.Contains('ponytail') -and $t.Contains('codigo abierto')) ''
  }

  'RDM-11 el README no promete del informe de la VDI mas de lo que hace y pide leerlo antes de compartirlo' = {
    $t = Sin-Acentos (Lee-Kit 'README.md')
    Comprueba 'no dice que el informe va sin rutas ni nombres tuyos' (-not $t.Contains('sin rutas ni nombres')) ''
    Comprueba 'no dice que se puede compartir sin mas' (-not [regex]::IsMatch($t, 'asi que se puede compartir')) ''
    $uso = Sin-Acentos (Get-SeccionReadme (Lee-Kit 'README.md') 'uso pieza a pieza')
    foreach ($w in @('usuario', 'equipo', 'dominio', 'rutas', 'servidores', 'correos', 'palabra normal')) { Comprueba ('dice que quita o deja pasar: ' + $w) ($uso.Contains($w)) '' }
    Comprueba 'dice que un nombre de proyecto escrito como palabra normal puede pasar' ($uso -match 'proyecto[^.]*palabra normal[^.]*pasar|palabra normal[^.]*proyecto[^.]*pasar') ''
    Comprueba 'pide leer el informe antes de compartirlo' ($uso -match 'lee(?:lo| el informe)[^.]*antes de compartirlo') ''
  }

  'RDM-12 los codigos dicen cuando sale un 4, que es un ref, y que errores de parametros dan 1 y cuales 2' = {
    $codigos = Get-SeccionReadme (Lee-Kit 'README.md') 'codigos de salida'
    $s = Sin-Acentos $codigos
    $f4 = Sin-Acentos (@(($codigos -split "`r?`n") | Where-Object { $_ -match '^\|\s*4\s*\|' }) -join ' ')
    Comprueba 'el 4 dice que es un ref' ($f4 -match 'ref[^.]*nombre que apunta a un commit') $f4
    Comprueba 'el 4 dice que lo que el kit no puede deshacer para' ($f4.Contains('no puede deshacer')) $f4
    Comprueba 'el 4 dice el fichero especial bajo los tests' ($f4.Contains('fichero especial')) $f4
    Comprueba 'dice que si solo toco un test, el kit lo deshace y sigue' ($s -match 'solo toco un test[^.]*deshace y sigue') $s
    Comprueba 'un parametro sin valor o repetido da 1 antes de empezar' ($s -match 'sin valor[^.]*repetido[^.]*\b1\b') $s
    Comprueba 'un parametro que no existe da 2' ($s -match 'no existe[^.]*\b2\b') $s
    Comprueba 'ya no dice que choca: 1 no con 2' (-not $s.Contains('sale con 1, no con 2')) ''
  }

  'RDM-13 los codigos llevan una tabla de que codigos da cada script, con lo que da antes-del-push con un MAL o un SIN MEDIR' = {
    $codigos = Get-SeccionReadme (Lee-Kit 'README.md') 'codigos de salida'
    $filas = @{}
    foreach ($l in @($codigos -split "`r?`n")) {
      $m = [regex]::Match($l, '^\|\s*`?([a-z-]+\.ps1)`?\s*\|(.*)\|\s*$')
      if ($m.Success) { $filas[$m.Groups[1].Value] = $m.Groups[2].Value }
    }
    Igual 'una fila por script' 'antes-del-push.ps1,arreglar.ps1,probar-en-vdi.ps1' ((@($filas.Keys) | Sort-Object) -join ',')
    $esperados = @{ 'arreglar.ps1' = '0 1 2 3 4 5 9'; 'antes-del-push.ps1' = '0 1 2 3 9'; 'probar-en-vdi.ps1' = '0 1 2 3 4 9' }
    foreach ($k in $esperados.Keys) {
      if (-not $filas.ContainsKey($k)) { continue }
      $nums = @([regex]::Matches(([string]$filas[$k]), '\b[0-9]\b') | ForEach-Object { $_.Value } | Select-Object -Unique)
      Igual ('los codigos de ' + $k) $esperados[$k] ($nums -join ' ')
    }
    $adp = Sin-Acentos ([string]$filas['antes-del-push.ps1'])
    Comprueba 'antes-del-push: un MAL da 1' ($adp -match 'mal[^|]*\b1\b|\b1\b[^|]*mal') $adp
    Comprueba 'antes-del-push: un SIN MEDIR da 0, o 1 con -Estricto' ($adp.Contains('sin medir') -and $adp.Contains('-estricto')) $adp
  }

  'RDM-14 el README no se contradice: las pruebas piden PowerShell y git, un solo otro agente, sin carpeta temporal y con la URL real' = {
    $t = Lee-Kit 'README.md'
    $s = Sin-Acentos $t
    $probado = Sin-Acentos (Get-SeccionReadme $t 'que esta probado')
    Comprueba 'las pruebas del kit necesitan PowerShell y git' ($probado -match 'necesitan powershell y git') $probado
    Comprueba 'no dice otros agentes' (-not $s.Contains('otros agentes')) ''
    Comprueba 'no dice carpeta temporal' (-not $s.Contains('carpeta temporal')) ''
    Comprueba 'la URL de git clone es la real' ($t.Contains('git clone https://github.com/Jorge-GD/java-scripts')) ''
    Comprueba 'no queda la URL de mentira' (-not $t.Contains('<url-del-repositorio>')) ''
  }

  'RDM-15 el README contesta las preguntas de la segunda prueba de lectura' = {
    $t = Lee-Kit 'README.md'
    $s = Sin-Acentos $t
    $inst = Get-SeccionReadme $t 'instalar'
    Comprueba 'dice cuantas llamadas caben en TopeCreditos = 10' ($s -match 'topecreditos = 10[^.]*caben|caben[^.]*topecreditos = 10') ''
    Comprueba 'dice que significa VDI' ($s.Contains('virtual desktop infrastructure')) ''
    Comprueba 'la lista de opciones de arreglar lleva -Repo y su valor por defecto' ($s -match '(?m)^- `-repo`[^\r\n]*por defecto') ''
    Comprueba 'dice que es fallar por lo mismo: la misma firma dos veces seguidas' ($s -match 'misma firma[^.]*dos intentos seguidos|dos intentos seguidos[^.]*misma firma') ''
    Comprueba 'dice donde se guarda el ultimo resultado de -Construir' ($s.Contains('veredicto.txt')) ''
    Comprueba 'dice que cuenta como un cambio' ($s -match 'cuenta como (?:un )?cambio') ''
    Comprueba 'dice que pasa sin RamaBase' ($s -match 'ramabase[^\r\n]*sin valor[^\r\n]*sin medir') ''
    foreach ($w in @('maven.test.skip', 'testfailureignore', 'skipits')) { Comprueba ('enumera las opciones que vigila: ' + $w) ($s.Contains($w)) '' }
    $tsv = @(($s -split "`r?`n") | Where-Object { $_.Contains('probado.tsv') } | Select-Object -First 1)
    Comprueba 'la primera vez que sale probado.tsv dice que es' ($tsv.Count -eq 1 -and $tsv[0].Contains('tabla')) ($tsv -join '')
    $wt = @(($s -split "`r?`n") | Where-Object { $_.Contains('worktree') } | Select-Object -First 1)
    if ($wt.Count -eq 1) { Comprueba 'si nombra un worktree, dice que es' ($wt[0].Contains('segunda carpeta')) $wt[0] }
    $iCfg = $inst.IndexOf('Copy-Item config.ejemplo.psd1')
    $iLanza = $inst.IndexOf('powershell -ExecutionPolicy Bypass -File')
    Comprueba 'Instalar crea los ajustes antes de lanzar el primer script' ($iCfg -ge 0 -and $iLanza -gt $iCfg) ([string]$iCfg + ' ' + [string]$iLanza)
  }

  'RDM-16 minimalist y ponytail sin enlaces inventados y con cuando se usa la guia' = {
    $s = Sin-Acentos (Lee-Kit 'README.md')
    $linea = @(($s -split "`r?`n") | Where-Object { $_.Contains('minimalist') -and $_.Contains('ponytail') } | Select-Object -First 1)
    Igual 'una linea con los dos' 1 $linea.Count
    if ($linea.Count -eq 1) {
      Comprueba 'no lleva un enlace inventado: sus cabeceras no traen URL' (-not $linea[0].Contains('http')) $linea[0]
      Comprueba 'dice cuando se usa la guia' ($linea[0] -match 'se usa|la usara|usarla|pegala') $linea[0]
    }
  }

  'RDM-17 las pruebas del kit necesitan PowerShell y git tambien en Uso pieza a pieza' = {
    $t = Lee-Kit 'README.md'
    $s = Sin-Acentos $t
    $uso = Sin-Acentos (Get-SeccionReadme $t 'uso pieza a pieza')
    Comprueba 'no dice que solo necesitan PowerShell' (-not $s.Contains('solo necesitan powershell')) ([regex]::Match($s, '.{40}solo necesitan powershell.{10}').Value)
    Comprueba 'Uso dice que las pruebas del kit necesitan PowerShell y git' ($uso -match 'pruebas automaticas del propio kit[^.]*powershell y git') ''
  }

  'RDM-18 el codigo 3 sale por git, Java, Maven y Copilot con sesion; gh es opcional y su falta no da 3' = {
    $t = Lee-Kit 'README.md'
    $inst = Sin-Acentos (Get-SeccionReadme $t 'instalar')
    $uso = Sin-Acentos (Get-SeccionReadme $t 'uso pieza a pieza')
    $codigos = Get-SeccionReadme $t 'codigos de salida'
    Comprueba 'Instalar ya no dice que si falta alguno sale 3' (-not $inst.Contains('si falta alguno, el script termina con el codigo 3')) ''
    $l3 = @(($inst -split "`n") | Where-Object { $_ -match 'codigo 3' })
    Igual 'Instalar dice el codigo 3 en una linea' 1 $l3.Count
    if ($l3.Count -eq 1) {
      foreach ($w in @('git', 'java', 'maven', 'copilot')) { Comprueba ('la linea del 3 nombra ' + $w) ($l3[0] -match ('\b' + $w + '\b')) $l3[0] }
      Comprueba 'la linea del 3 dice que Copilot necesita la sesion' ($l3[0].Contains('sesion')) $l3[0]
      Comprueba 'la linea del 3 dice que sin gh no hay 3' ($l3[0] -match '\bgh\b[^.]*no da (?:el )?(?:codigo )?3|sin \bgh\b[^.]*no') $l3[0]
    }
    $f3 = Sin-Acentos (@(($codigos -split "`r?`n") | Where-Object { $_ -match '^\|\s*3\s*\|' }) -join ' ')
    Comprueba 'la fila del 3 dice que la falta de gh no da 3' ($f3 -match '\bgh\b[^|]*no') $f3
    Comprueba 'Uso dice que Copilot sin sesion da 3 en la prueba de la maquina' ($uso -match 'sin sesion[^.]*\b3\b') ''
    Comprueba 'Uso ya no pone Copilot sin sesion como un omitido sin mas' (-not $uso.Contains('(por ejemplo, copilot sin sesion) sale como')) ''
  }

  'RDM-19 el README contesta las frases de la tercera prueba de lectura' = {
    $t = Lee-Kit 'README.md'
    $s = Sin-Acentos $t
    $inst = Sin-Acentos (Get-SeccionReadme $t 'instalar')
    $gana = Sin-Acentos (Get-SeccionReadme $t 'que ganas')
    $uso = Sin-Acentos (Get-SeccionReadme $t 'uso pieza a pieza')
    $codigos = Sin-Acentos (Get-SeccionReadme $t 'codigos de salida')
    Comprueba 'no dice lanza siempre los scripts asi' (-not $s.Contains('lanza siempre los scripts asi')) ''
    Comprueba 'Instalar dice que hace -ExecutionPolicy Bypass y que no cambia la maquina' ($inst -match '-executionpolicy bypass[^.]*solo para esa vez' -and $inst -match 'no cambia nada en tu maquina') ''
    Comprueba 'Instalar dice que pasa si la empresa fija la politica' ($inst -match 'directiva[^.]*gana') ''
    Comprueba 'Instalar nombra la prueba de la maquina como probar-en-vdi.ps1' ($inst -match 'probar-en-vdi\.ps1[^.]*prueba de la maquina|prueba de la maquina[^.]*probar-en-vdi\.ps1') ''
    Comprueba 'no dice que la plantilla no se sube' (-not $s.Contains('la plantilla, que no se sube')) ''
    Comprueba 'dice que lo que no se sube es config.local.psd1' ($inst -match 'config\.local\.psd1[^.]*no se sube') ''
    Comprueba 'no dice vuelve a pasar el test' (-not $s.Contains('vuelve a pasar el test')) ''
    Comprueba 'dice ejecuta el test original' ($gana -match 'ejecuta (?:otra vez )?el test original') ''
    Comprueba 'dice como deshace lo que git ignora' ($gana -match 'copia[^.]*tambien los que git ignora|tambien los que git ignora[^.]*copia') ''
    $cred = @(($s -split "`n") | Where-Object { $_.Contains('gastan creditos') } | Select-Object -First 1)
    Igual 'una linea dice que scripts gastan creditos' 1 $cred.Count
    if ($cred.Count -eq 1) {
      Comprueba 'dice que scripts gastan creditos' ($cred[0].Contains('arreglar.ps1') -and $cred[0].Contains('probar-en-vdi.ps1') -and $cred[0] -match 'antes-del-push\.ps1[^.]*no (?:llama|gasta)') $cred[0]
    }
    Comprueba 'dice que es una ejecucion en las mediciones' ($gana -match 'en las mediciones, una ejecucion es') ''
    Comprueba 'las sospechosas dicen sobre cuantas: 32 de 45' ($gana.Contains('0 de 45') -and $gana.Contains('32 de 45')) ''
    Comprueba 'dice por que tocar el pom.xml es sospechoso' ($gana -match 'sospechosa[^\n]*sin arreglar el codigo') ''
    Comprueba 'dice que ninguna cifra se midio con Copilot' ($s.Contains('ninguna cifra se ha medido todavia con copilot')) ''
    Comprueba 'dice que es el codigo del repo' ($uso -match 'codigo del repo[^\n]*ruta de tu proyecto') ''
    Comprueba 'dice la carpeta de trabajo por defecto junto a veredicto.txt' ($uso -match 'veredicto\.txt[^\n]*si no pones `dirtrabajo`[^\n]*\.trabajo') ''
    Comprueba 'dice como detecta un cambio' ($uso -match 'cuenta como cambio[^\n]*contenido') ''
    Comprueba 'no dice solo lee' (-not $uso.Contains('solo lee')) ''
    Comprueba 'dice que escribe y que no antes-del-push' ($uso -match 'no cambia tu codigo[^\n]*no hace commit' -and $uso -match 'solo escribe en la carpeta de trabajo' -and $uso -match 'maven escribe en `target/`') ''
    Comprueba 'dice antes de que quita los datos del informe' ($uso.Contains('antes de escribir el informe')) ''
    Comprueba 'define la palabra normal' ($uso -match 'palabra normal[^\n]*letras sin tilde') ''
    $f4 = @(($codigos -split "`n") | Where-Object { $_ -match '^\|\s*4\s*\|' })
    if ($f4.Count -eq 1) {
      Comprueba 'el 4 dice que es un fichero especial' ($f4[0] -match 'fichero especial[^|]*dispositivo') $f4[0]
      Comprueba 'el 4 dice como puede Copilot tocar la foto' ($f4[0] -match 'copilot puede escribir en cualquier carpeta') $f4[0]
      Comprueba 'el 4 dice por que un fichero especial no es seguro' ($f4[0] -match 'esperando para siempre') $f4[0]
    }
    Comprueba 'el 1 de PowerShell dice que no es un resultado del kit y como distinguirlo' ($codigos -match 'no es un resultado del kit' -and $codigos -match 'lo escribe powershell') ''
    foreach ($par in @(@('puertas', 'tests quitados'), @('saltos', 'tests saltados'))) {
      $fila = @(($uso -split "`n") | Where-Object { $_ -match ('^\|\s*`' + $par[0] + '`\s*\|') })
      Comprueba ('la fila ' + $par[0] + ' empieza con un nombre claro: ' + $par[1]) ($fila.Count -eq 1 -and $fila[0] -match ('\|\s*\*\*' + $par[1] + '\.?\*\*')) ($fila -join '')
    }
    Comprueba 'puertas dice como cuenta los asserts' ($uso -match 'cuenta[^\n]*`assert`[^\n]*`fail`[^\n]*`verify`') ''
  }

  'RDM-20 el README no promete que el tope no se pueda pasar: dice que lo pasa a Copilot y que despues comprueba lo que Copilot dice que gasto' = {
    $s = Sin-Acentos (Lee-Kit 'README.md')
    Comprueba 'no dice un tope que no pasa' (-not [regex]::IsMatch($s, 'tope[^.\r\n]*que no pasa')) ([regex]::Match($s, '.{30}tope[^.\r\n]*que no pasa').Value)
    Comprueba 'no dice y no gasta mas' (-not $s.Contains('y no gasta mas')) ([regex]::Match($s, '.{40}y no gasta mas').Value)
    Comprueba 'no dice que el tope no se pasa nunca' (-not [regex]::IsMatch($s, 'nunca (?:pasa|se pasa|gasta mas)[^.\r\n]*tope|tope[^.\r\n]*nunca (?:se )?pasa')) ''
    Comprueba 'dice que el kit pasa el tope a Copilot' ($s -match 'pasa (?:el|ese) tope a copilot') ''
    Comprueba 'dice que despues comprueba lo que Copilot dice que gasto' ($s -match 'comprueba[^.\r\n]*lo que copilot dice que gasto') ''
    Comprueba 'dice que si se paso, el informe lo dice y sale con 1' ($s -match 'si se paso[^.\r\n]*lo dice[^.\r\n]*sale con 1') ''
  }

  'RDM-21 ningun ejemplo de lanzamiento va antes de explicar Modelo, salvo que lleve -Modelo' = {
    $lineas = @((Lee-Kit 'README.md') -split "`r?`n")
    $iModelo = -1
    for ($i = 0; $i -lt $lineas.Count; $i++) { if ($lineas[$i] -match '^\s*[-*]\s+`Modelo`') { $iModelo = $i; break } }
    Comprueba 'el README explica Modelo en una lista' ($iModelo -ge 0) ''
    $ejemplos = 0
    for ($i = 0; $i -lt $lineas.Count; $i++) {
      if ($lineas[$i] -match '(?:powershell|pwsh)(?:\.exe)?\s[^\r\n]*-File\s+\S*\.ps1' -and $lineas[$i] -notmatch '-Modelo\b') {
        $ejemplos++
        Comprueba ('el ejemplo de la linea ' + ($i + 1) + ' va despues de explicar Modelo') ($iModelo -ge 0 -and $i -gt $iModelo) $lineas[$i]
      }
    }
    Comprueba 'el README lleva ejemplos de lanzamiento' ($ejemplos -ge 1) ''
  }

  'RDM-22 el README dice que probar-en-vdi hace commits solo en sus repos de prueba, y el codigo lo confirma' = {
    $t = Lee-Kit 'README.md'
    $que = Sin-Acentos ([regex]::Match($t, '(?ms)^## [^\r\n]*\r?\n(.*?)(?=^## |\z)').Groups[1].Value)
    Comprueba 'Que es limita la regla a tu repo' ($que -match 'en tu repo[^.]*ninguno hace commit') $que
    Comprueba 'Que es dice que el script que prueba la maquina (probar-en-vdi) hace commits en sus repos de prueba, dentro de su carpeta de trabajo' ($que -match 'solo el (?:script )?que prueba la maquina[^\r\n]*hace commits[^\r\n]*repos? de prueba[^\r\n]*carpeta de trabajo') $que
    Comprueba 'la seccion de probar-en-vdi dice que su repo de juguete lleva un commit' ((Sin-Acentos (Get-SeccionReadme $t 'uso pieza a pieza')) -match 'repo de juguete[^\r\n]*commit') ''
    Comprueba 'el kit hace un commit en el repo de juguete' ((Lee-Kit 'lib/juguete.ps1').Contains("'commit', '-q'")) ''
    Comprueba 'probar-en-vdi crea el juguete dentro de su carpeta de trabajo' ((Lee-Kit 'probar-en-vdi.ps1').Contains('New-RepoJuguete -Dir $v.Juguete -Raiz $v.Dir')) ''
    Comprueba 'arreglar y antes-del-push no crean el juguete' (-not (Lee-Kit 'arreglar.ps1').Contains('New-RepoJuguete') -and -not (Lee-Kit 'antes-del-push.ps1').Contains('New-RepoJuguete')) ''
  }

  'RDM-23 el README dice lo mismo del informe de la VDI en todas partes: se quita casi todo, un nombre que parece una palabra normal puede pasar y se lee antes de compartirlo' = {
    $t = Lee-Kit 'README.md'
    $s = Sin-Acentos $t
    $probado = Sin-Acentos (Get-SeccionReadme $t 'que esta probado')
    Comprueba 'no dice que no tienes que quitar nada' (-not $s.Contains('no tienes que quitar nada')) ''
    Comprueba 'no promete que el informe no lleve datos privados' (-not $s.Contains('datos privados')) ([regex]::Match($s, '.{40}datos privados').Value)
    $uso = Sin-Acentos (Get-SeccionReadme $t 'uso pieza a pieza')
    $linea = @(($uso -split "`n") | Where-Object { $_.Contains('antes de escribir el informe') } | Select-Object -First 1)
    Igual 'una linea explica lo que quita el script' 1 $linea.Count
    if ($linea.Count -eq 1) {
      Comprueba 'la linea dice que quita casi todo' ($linea[0].Contains('casi todo')) $linea[0]
      Comprueba 'la linea dice que un nombre que parece una palabra normal puede pasar' ($linea[0] -match 'parece una palabra normal[^.]*puede pasar') $linea[0]
      Comprueba 'la linea pide leer el informe antes de compartirlo' ($linea[0] -match 'lee(?:lo| el informe)[^.]*antes de compartirlo') $linea[0]
    }
    Comprueba 'Probado aqui no promete mas que eso del informe' ($probado.Contains('palabra normal') -and -not $probado.Contains('privados')) $probado
  }

  'RDM-01 el README tiene las 9 secciones, en orden, y la primera cabe en 3 lineas' = {
    Comprueba 'existe README.md' (Existe-Kit 'README.md')
    $t = Lee-Kit 'README.md'
    $esperados = @('que es', 'que problema resuelve', 'que ganas', 'instalar', 'uso pieza a pieza', 'ajustes locales', 'codigos de salida', 'que esta probado y que no', 'de donde sale')
    $titulos = @(Get-Titulos $t)
    Igual 'los titulos de nivel 2, en orden' ($esperados -join ' | ') ($titulos -join ' | ')
    $cuerpo = [regex]::Match($t, '(?ms)^## [^\r\n]*\r?\n(.*?)(?=^## |\z)').Groups[1].Value
    $utiles = @(($cuerpo -split "`r?`n") | Where-Object { $_.Trim() -ne '' })
    Comprueba 'Que es tiene de 1 a 3 lineas' ($utiles.Count -ge 1 -and $utiles.Count -le 3) "$($utiles.Count)"
    $ultima = [regex]::Match($t, '(?ms)^## De d[^\r\n]*\r?\n(.*)\z').Groups[1].Value
    Comprueba 'De donde sale enlaza a prompts/que-funciona.md' ($ultima.Contains('prompts/que-funciona.md')) $ultima
    Comprueba 'De donde sale enlaza a docs/contrato.md' ($ultima.Contains('docs/contrato.md')) $ultima
  }

  'RDM-02 cada -Parametro de los ejemplos existe en el param de su script; uno inventado hace fallar la prueba' = {
    $malos = @(Get-ParametrosInventados (Lee-Kit 'README.md') $raiz)
    Igual 'ningun parametro inventado en el README' '' ($malos -join ', ')
    $ejemplo = "``````powershell`npowershell -ExecutionPolicy Bypass -File .\arreglar.ps1 -Test CalculadoraTest -Inventado 3`n``````"
    $mal = @(Get-ParametrosInventados $ejemplo $raiz)
    Igual 'un parametro inventado se marca' 'arreglar.ps1: -Inventado' ($mal -join ', ')
    $bueno = @(Get-ParametrosInventados "Lanza ``.\arreglar.ps1 -Test X -TopeCreditos 5 -Repo ""C:\a -b""``." $raiz)
    Igual 'uno bueno no se marca (y lo de dentro de comillas no cuenta)' '' ($bueno -join ', ')
    $falta = @(Get-ParametrosInventados "``.\no-existe.ps1 -Algo 1``" $raiz)
    Igual 'un script que no existe se marca' 'no-existe.ps1: no existe' ($falta -join ', ')
  }

  'RDM-04 el README lleva lo que pide el encargo: instalar, las tres ordenes, el estado y la ayuda de la IA' = {
    $t = Lee-Kit 'README.md'
    $s = Sin-Acentos $t
    foreach ($w in @('Get-ChildItem -Recurse | Unblock-File', 'powershell -ExecutionPolicy Bypass -File', 'config.ejemplo.psd1', 'config.local.psd1', 'TopePorLlamada', 'TopeCreditos', 'arreglar.ps1', 'antes-del-push.ps1', 'probar-en-vdi.ps1', 'git clone')) {
      Comprueba ('el README lleva ' + $w) ($t.Contains($w))
    }
    Comprueba 'dice que se hizo con ayuda de una IA' ($s -match 'ayuda de (?:una )?ia|con ia|asistente de ia')
    Comprueba 'dice que no esta probado en la VDI' ($s -match 'vdi')
    Comprueba 'dice que lo medido fue con otro agente y no con Copilot' ($s -match 'todavia no con copilot|aun no con copilot|no con copilot')
    Comprueba 'no lleva rutas personales' (-not [regex]::IsMatch($t, $patronRutaPersonal))
    Comprueba 'no lleva ids de modelo' (-not [regex]::IsMatch($t, $patronModelo))
  }

  'RDM-05 config.ejemplo.psd1 explica TopePorLlamada y recomienda un valor' = {
    $texto = Lee-Kit 'config.ejemplo.psd1'
    $linea = @(($texto -split "`r?`n") | Where-Object { $_ -match '^\s*TopePorLlamada\s*=' })
    Igual 'una linea con TopePorLlamada' 1 $linea.Count
    $bloque = [regex]::Match($texto, '(?ms)((?:^[ \t]*#[^\r\n]*\r?\n)+)^[ \t]*TopePorLlamada[ \t]*=').Groups[1].Value
    Comprueba 'lleva un comentario de 3 lineas o mas' (@($bloque -split "`r?`n" | Where-Object { $_ -match '#' }).Count -ge 3) $bloque
    $m = [regex]::Match((Sin-Acentos $bloque), 'recomendado[: ]+(\d+)')
    Comprueba 'recomienda un valor' $m.Success $bloque
    if ($m.Success) { Comprueba 'el valor recomendado esta entre 1 y 10' ([int]$m.Groups[1].Value -ge 1 -and [int]$m.Groups[1].Value -le 10) $m.Groups[1].Value }
    Comprueba 'explica el motivo: una llamada sin dato cuenta su tope entero' ((Sin-Acentos $bloque) -match 'sin dato')
    $cfg = Get-ConfigKit -Ruta (Join-Ruta $raiz 'config.ejemplo.psd1')
    Comprueba 'la plantilla se lee y deja TopePorLlamada como numero' (Test-Numero $cfg.TopePorLlamada)
  }
}

Invoke-Banco $casos 'probar-guias.ps1'
