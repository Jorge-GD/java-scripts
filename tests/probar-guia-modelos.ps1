# probar-guia-modelos.ps1 - Pruebas de guias/modelos-copilot.html (contrato 5.15). Solo ASCII.
# La guia va en UTF-8 con acentos: las pruebas la leen entera, buscan por estructura y comparan el texto sin acentos y en minusculas.
# La lista cerrada de modelos vive en tests/modelos-lista.ps1. Lo que se planta en los casos negativos se arma al correr el caso.
# GMO-10 es manual (el usuario elige el aspecto y aprueba la guia mirandola; un agente limpio la lee como un junior) y no tiene caso aqui.
param([string]$Dir = '', [string]$Solo = '', [switch]$Conservar)
. (Join-Path $PSScriptRoot 'comun-pruebas.ps1')
. (Join-Path $PSScriptRoot 'modelos-lista.ps1')

$raiz = $script:KitRaiz
$relGuia = 'guias/modelos-copilot.html'
$apartados = @('resumen', 'elegir', 'trucos', 'permisos-cli', 'permisos-vscode', 'medir', 'modelos', 'creditos', 'fuentes')
$dominiosPermitidos = @('docs.github.com', 'github.blog', 'code.visualstudio.com', 'microsoft.ai', 'microsoft.com', 'learn.microsoft.com', 'tbench.ai')
$patronIdModelo = '(?i)\b(?:gpt|claude|gemini|mai|grok|llama|o[1-9])-[a-z0-9.]+'
$invariante = [System.Globalization.CultureInfo]::InvariantCulture

# Para que lo recomienda GitHub, en ingles y tal como lo publica su tabla de comparacion (docs.github.com, CC BY 4.0), en el
# mismo orden que la lista cerrada. Los nombres salen de la lista: aqui no se escriben (la regla de ids de modelo marcaria este fichero).
$citasEnOrden = @(
  'Fast help with simple or repetitive tasks', 'General-purpose coding and agent tasks', 'Complex coding tasks',
  'Long-running agentic coding and knowledge work', 'General-purpose coding and agent tasks', 'Fast help with simple or repetitive tasks',
  'Agentic coding, multistep tool use, and knowledge work', 'Fast, efficient agentic coding and multistep workflows',
  'General-purpose coding and writing, image understanding', 'Deep reasoning and complex coding')
$citasGitHub = [ordered]@{}
for ($i = 0; $i -lt $script:ModelosCerrados.Count; $i++) { $citasGitHub[(Get-NombreModelo $script:ModelosCerrados[$i])] = $citasEnOrden[$i] }

# ============================== EL COMPROBADOR ==============================
function Lee-Guia { return (Lee $raiz $relGuia) }

# El texto de un trozo de HTML sin etiquetas, con las entidades decodificadas y los blancos juntos.
function Get-TextoPlano([string]$Html) {
  $t = [System.Net.WebUtility]::HtmlDecode([regex]::Replace($Html, '<[^>]*>', ' '))
  return [regex]::Replace($t, '\s+', ' ').Trim()
}

# El texto que ve quien lee la pagina: sin comentarios, estilos, scripts, etiquetas ni atributos.
function Get-TextoVisible([string]$Html) {
  $t = [regex]::Replace($Html, '(?is)<!--.*?-->', ' ')
  $t = [regex]::Replace($t, '(?is)<(script|style)\b.*?</\1>', ' ')
  return (Get-TextoPlano $t)
}

# El HTML de dentro de <section id="...">. Vacio si no esta.
function Get-Seccion([string]$Html, [string]$Id) {
  $m = [regex]::Match($Html, ('(?is)<section\b[^>]*\bid="' + [regex]::Escape($Id) + '"[^>]*>(.*?)</section>'))
  if ($m.Success) { return $m.Groups[1].Value }
  return ''
}

# El texto visible de un apartado, sin acentos y en minusculas.
function Get-TextoApartado([string]$Html, [string]$Id) { return (Sin-Acentos (Get-TextoVisible (Get-Seccion $Html $Id))) }

# Lo que la pagina carga de fuera (GMO-01 y GMO-02). Devuelve lo hallado, o nada.
function Get-CargasExternas([string]$Html) {
  $reglas = [ordered]@{
    'script con src' = '(?is)<script\b[^>]*\bsrc\s*='
    'link que no es un data:' = '(?is)<link\b(?![^>]*\bhref\s*=\s*["'']?data:)[^>]*>'
    'imagen, marco u otro recurso' = '(?is)<(?:img|iframe|object|embed|video|audio|source|picture)\b'
    'src remoto' = '(?is)\bsrc(?:set)?\s*=\s*["'']?\s*(?:https?:)?//'
    '@import' = '(?i)@import\b'
    'url() remota' = '(?i)url\(\s*["'']?\s*(?:https?:)?//'
    'peticion desde el script' = '\bfetch\s*\(|XMLHttpRequest|\bimport\s*\('
  }
  $hallado = @()
  foreach ($k in $reglas.Keys) { if ([regex]::IsMatch($Html, $reglas[$k])) { $hallado += $k } }
  return @($hallado)
}

# Los modelos que salen y no son de la lista cerrada (GMO-03): un id o un nombre con la forma de un modelo. Mira el HTML entero.
function Get-ModelosFueraDeLista([string]$Texto) {
  $t = $Texto
  foreach ($n in $script:ModelosCerrados) { $t = [regex]::Replace($t, $n, ' ') }
  $reglas = @($patronIdModelo, '(?i)\b(?:gpt|gemini)[- ]?\d', '\bClaude (?:Opus|Sonnet|Haiku|\d)', '\bMAI Code \d', '\b(?:Luna|Terra|Sol)\b')
  $malos = @()
  foreach ($r in $reglas) { foreach ($m in [regex]::Matches($t, $r)) { $malos += $m.Value } }
  return @($malos)
}

# Las filas de las tablas de una clase (por defecto <table class="datos">), sin la cabecera: { Atributos; Fuente; Resto }.
# La tabla de elegir lleva class="eleccion": no da cifras, asi que no lleva data-fuente.
function Get-FilasDatos([string]$Html, [string]$Clase = 'datos') {
  $filas = @()
  foreach ($t in [regex]::Matches($Html, '(?is)<table\b[^>]*\bclass="[^"]*\b' + $Clase + '\b[^"]*"[^>]*>(.*?)</table>')) {
    $cuerpo = [regex]::Replace($t.Groups[1].Value, '(?is)<thead\b.*?</thead>', '')
    foreach ($tr in [regex]::Matches($cuerpo, '(?is)<tr\b([^>]*)>(.*?)</tr>')) {
      $fuente = [regex]::Match($tr.Groups[1].Value, '\bdata-fuente="([^"]*)"').Groups[1].Value
      $filas += [pscustomobject]@{ Atributos = $tr.Groups[1].Value; Fuente = $fuente; Resto = $tr.Groups[2].Value }
    }
  }
  return @($filas)
}

# Las celdas <td> de una fila, como texto plano.
function Get-Celdas([string]$FilaHtml) {
  return @([regex]::Matches($FilaHtml, '(?is)<td\b[^>]*>(.*?)</td>') | ForEach-Object { Get-TextoPlano $_.Groups[1].Value })
}

# Las fuentes: cada <li id> del apartado fuentes, con su enlace y si dice su licencia.
function Get-Fuentes([string]$Html) {
  $lista = @()
  foreach ($m in [regex]::Matches((Get-Seccion $Html 'fuentes'), '(?is)<li\b[^>]*\bid="([^"]+)"[^>]*>(.*?)</li>')) {
    $href = [regex]::Match($m.Groups[2].Value, '(?is)<a\b[^>]*\bhref="([^"]*)"').Groups[1].Value
    $lic = [regex]::IsMatch($m.Groups[2].Value, '(?is)class="lic"[^>]*>\s*[^<\s]')
    $lista += [pscustomobject]@{ Id = $m.Groups[1].Value; Href = $href; Licencia = $lic }
  }
  return @($lista)
}

# Es un enlace https de un dominio permitido (o de un subdominio suyo)?
function Test-EnlacePermitido([string]$Href) {
  $u = $null
  if (-not [System.Uri]::TryCreate($Href, [System.UriKind]::Absolute, [ref]$u)) { return $false }
  if ($u.Scheme -cne 'https') { return $false }
  foreach ($d in $dominiosPermitidos) { if ($u.Host -ceq $d -or $u.Host.EndsWith('.' + $d)) { return $true } }
  return $false
}

# Lo que falla en las fuentes (GMO-05 y GMO-06): filas sin data-fuente o con una fuente que no existe, fuentes sin https, de un
# dominio no permitido, de Artificial Analysis o sin licencia, y enlaces absolutos de la pagina que no son de esos dominios.
function Get-ProblemasFuentes([string]$Html) {
  $malos = @()
  $fuentes = @(Get-Fuentes $Html)
  $ids = @($fuentes | ForEach-Object { $_.Id })
  if ($fuentes.Count -eq 0) { $malos += 'no hay ninguna fuente' }
  foreach ($f in $fuentes) {
    if (-not (Test-EnlacePermitido $f.Href)) { $malos += ('la fuente ' + $f.Id + ' no es https de un dominio permitido') }
    if ($f.Href -match '(?i)artificialanalysis') { $malos += ('la fuente ' + $f.Id + ' es de Artificial Analysis') }
    if (-not $f.Licencia) { $malos += ('la fuente ' + $f.Id + ' no dice su licencia') }
  }
  $filas = @(Get-FilasDatos $Html)
  if ($filas.Count -eq 0) { $malos += 'no hay filas de datos' }
  $n = 0
  foreach ($fila in $filas) {
    $n++
    if ($fila.Fuente -eq '') { $malos += ('la fila ' + $n + ' de las tablas de datos no lleva data-fuente') }
    elseif ($ids -cnotcontains $fila.Fuente) { $malos += ('la fila ' + $n + ' cita la fuente ' + $fila.Fuente + ', que no existe') }
  }
  foreach ($m in [regex]::Matches($Html, '(?is)<a\b[^>]*\bhref="((?:https?:)?//[^"]*)"')) {
    if (-not (Test-EnlacePermitido $m.Groups[1].Value)) { $malos += ('enlace no permitido: ' + $m.Groups[1].Value) }
  }
  return @($malos)
}

# Un precio en dolares por millon (el data-usd) como creditos, tal como se ve: x 100, punto de miles y coma decimal.
function ConvertTo-CreditosTexto([string]$Usd) {
  $c = [decimal]::Parse($Usd, $invariante) * 100
  $s = $c.ToString('#,##0.##', $invariante)
  return $s.Replace(',', '|').Replace('.', ',').Replace('|', '.')
}

# Lo que falla en las cifras (GMO-07): una celda con data-usd que no muestra su precio x 100, una con data-coste y data-tasa que no
# muestra los creditos por tarea resuelta (coste x 100 / tasa), y una con data-veces que no es su precio entre el mas barato.
function Get-CifrasMalas([string]$Html) {
  $malas = @()
  foreach ($m in [regex]::Matches($Html, '(?is)<(td|span)\b([^>]*\sdata-usd="([^"]*)"[^>]*)>(.*?)</\1>')) {
    $visible = Get-TextoPlano $m.Groups[4].Value
    $esperado = ConvertTo-CreditosTexto $m.Groups[3].Value
    if ($visible -cne $esperado) { $malas += ('data-usd ' + $m.Groups[3].Value + ' muestra "' + $visible + '" y debia mostrar "' + $esperado + '"') }
  }
  foreach ($m in [regex]::Matches($Html, '(?is)<td\b([^>]*\sdata-tasa="[^"]*"[^>]*)>(.*?)</td>')) {
    $coste = [decimal]::Parse([regex]::Match($m.Groups[1].Value, '\bdata-coste="([^"]*)"').Groups[1].Value, $invariante)
    $tasa = [decimal]::Parse([regex]::Match($m.Groups[1].Value, '\bdata-tasa="([^"]*)"').Groups[1].Value, $invariante)
    $porTarea = [math]::Round($coste * 100 / ($tasa / 100), 0, [System.MidpointRounding]::AwayFromZero)
    $esperado = ConvertTo-CreditosTexto ([string]($porTarea / 100))
    $visible = Get-TextoPlano $m.Groups[2].Value
    if ($visible -cne $esperado) { $malas += ('coste ' + $coste + ' y tasa ' + $tasa + ' muestran "' + $visible + '" y debian mostrar "' + $esperado + '"') }
  }
  $veces = @()
  foreach ($fila in @(Get-FilasDatos (Get-Seccion $Html 'creditos'))) {
    $usd = [regex]::Match($fila.Resto, '\sdata-usd="([^"]*)"').Groups[1].Value
    $v = [regex]::Match($fila.Resto, '(?is)<td\b[^>]*\sdata-veces="([^"]*)"[^>]*>(.*?)</td>')
    if ($usd -ne '' -and $v.Success) { $veces += [pscustomobject]@{ Usd = [decimal]::Parse($usd, $invariante); Veces = [decimal]::Parse($v.Groups[1].Value, $invariante); Visible = (Get-TextoPlano $v.Groups[2].Value) } }
  }
  if ($veces.Count -gt 0) {
    $minimo = ($veces | Measure-Object -Property Usd -Minimum).Minimum
    foreach ($x in $veces) {
      if ($x.Veces -ne ($x.Usd / $minimo)) { $malas += ('veces ' + $x.Veces + ' para ' + $x.Usd + ' y el mas barato ' + $minimo) }
      if (-not $x.Visible.StartsWith([string]$x.Veces + ' ')) { $malas += ('la celda de veces muestra "' + $x.Visible + '" y debia empezar por ' + $x.Veces) }
    }
  }
  return @($malas)
}

# El dinero que se ve (GMO-11): un $ junto a una cifra, USD o dolar. Un $ suelto (una variable de PowerShell) no cuenta.
function Get-DineroVisible([string]$Html) {
  $t = Get-TextoVisible $Html
  $malos = @()
  foreach ($m in [regex]::Matches($t, '\$\s*\d|\d\s*\$')) { $malos += ('$ junto a una cifra: ' + $m.Value) }
  foreach ($m in [regex]::Matches($t, '(?i)\bUSD\b')) { $malos += 'USD' }
  if ((Sin-Acentos $t) -match 'dolar') { $malos += 'dolar' }
  return @($malos)
}

# Lo que no le afecta a quien trabaja en la VDI (contrato 5.15): planes de Copilot y calculadoras.
function Get-FueraDeAlcance([string]$Html) {
  $t = Sin-Acentos (Get-TextoVisible $Html)
  $malos = @()
  foreach ($r in @('calculadora', 'copilot (?:free|pro|business|enterprise|student)', '\bpro\+', '\bstudent\b', '\benterprise\b', 'descuento')) {
    foreach ($m in [regex]::Matches($t, $r)) { $malos += $m.Value }
  }
  if ([regex]::IsMatch($Html, '(?is)<(?:form|input|select|textarea|button)\b')) { $malos += 'un control interactivo' }
  return @($malos)
}

# Los ejemplos de la pagina como los lee Get-ParametrosInventados: cada <pre> como un bloque de codigo (con las lineas de continuacion
# juntas) y cada <code> suelto como un trozo entre comillas invertidas.
function ConvertTo-EjemplosMarkdown([string]$Html) {
  $cerco = '`' * 3
  $md = New-Object System.Text.StringBuilder
  foreach ($m in [regex]::Matches($Html, '(?is)<pre\b[^>]*>(.*?)</pre>')) {
    $t = [System.Net.WebUtility]::HtmlDecode([regex]::Replace($m.Groups[1].Value, '<[^>]*>', ''))
    $t = [regex]::Replace($t, '`[ \t]*\r?\n[ \t]*', ' ')
    [void]$md.Append($cerco + "`n" + $t.Trim() + "`n" + $cerco + "`n")
  }
  $sinPre = [regex]::Replace($Html, '(?is)<pre\b.*?</pre>', ' ')
  foreach ($m in [regex]::Matches($sinPre, '(?is)<code\b[^>]*>(.*?)</code>')) {
    $t = Get-TextoPlano $m.Groups[1].Value
    if ($t -ne '') { [void]$md.Append('`' + $t + '`' + "`n") }
  }
  return $md.ToString()
}

# El nombre de la fila: el texto de su primera celda de cabecera (<th>), que es la tarea o el modelo.
function Get-NombreFila($Fila) {
  return (Get-TextoPlano ([regex]::Match($Fila.Resto, '(?is)<th\b[^>]*>(.*?)</th>').Groups[1].Value))
}

# ================================== CASOS ==================================
$casos = [ordered]@{
  'GMO-01 la guia existe, es UTF-8 con meta charset y no carga nada de fuera' = {
    $ruta = Join-Ruta $raiz $relGuia
    Comprueba 'existe guias/modelos-copilot.html' (Test-Path -LiteralPath $ruta -PathType Leaf)
    $bytes = [System.IO.File]::ReadAllBytes($ruta)
    Comprueba 'no empieza por BOM' (-not ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF))
    $texto = ''
    try { $texto = (New-Object System.Text.UTF8Encoding($false, $true)).GetString($bytes) }
    catch { Comprueba 'es UTF-8 valido' $false $_.Exception.Message }
    Comprueba 'lleva <meta charset="utf-8">' ([regex]::IsMatch($texto, '(?i)<meta\s+charset="utf-8"\s*/?>'))
    Comprueba 'va en espanol: <html lang="es">' ([regex]::IsMatch($texto, '(?i)<html\b[^>]*\blang="es"'))
    Comprueba 'es un solo fichero con el CSS dentro (<style>)' ([regex]::IsMatch($texto, '(?is)<style\b[^>]*>.+?</style>'))
    Igual 'no carga nada de fuera' '' ((Get-CargasExternas $texto) -join ', ')
  }

  'GMO-02 una copia con un script src, un link remoto o un url remoto se marca' = {
    $h = Lee-Guia
    Igual 'la guia limpia no se marca' '' ((Get-CargasExternas $h) -join ', ')
    $remoto = 'https://cdn.example.invalid/x'
    $plantas = [ordered]@{
      'script con src' = $h.Replace('</head>', '<script src="' + $remoto + '.js"></script></head>')
      'link que no es un data:' = $h.Replace('</head>', '<link rel="stylesheet" href="' + $remoto + '.css"></head>')
      'url() remota' = $h.Replace('</head>', '<style>body{background:url(' + $remoto + '.png)}</style></head>')
      '@import' = $h.Replace('</head>', '<style>@import url(' + $remoto + '.css);</style></head>')
      'imagen, marco u otro recurso' = $h.Replace('</body>', '<img src="logo.png"></body>')
    }
    foreach ($k in $plantas.Keys) {
      Comprueba ('la copia no es igual a la guia (' + $k + ')') ($plantas[$k] -cne $h)
      Comprueba ('se marca: ' + $k) ((Get-CargasExternas $plantas[$k]) -contains $k) ((Get-CargasExternas $plantas[$k]) -join ', ')
    }
  }

  'GMO-03 salen los 10 modelos de la lista cerrada y ningun id de modelo fuera de ella' = {
    $h = Lee-Guia
    $visible = Get-TextoVisible $h
    $modelos = Get-TextoVisible (Get-Seccion $h 'modelos')
    Igual 'la lista cerrada tiene 10 modelos' 10 @($script:ModelosCerrados).Count
    foreach ($n in $script:ModelosCerrados) {
      $nombre = Get-NombreModelo $n
      Comprueba ($nombre + ' sale en la guia') ([regex]::IsMatch($visible, $n)) ''
      Comprueba ($nombre + ' sale en el apartado modelos') ([regex]::IsMatch($modelos, $n)) ''
    }
    Igual 'ningun modelo ni id fuera de la lista' '' ((Get-ModelosFueraDeLista $h) -join ', ')
    $ajeno = 'GPT' + '-7 Nova'
    Comprueba 'un id plantado fuera de la lista se marca' ((Get-ModelosFueraDeLista ($h + ' ' + $ajeno)).Count -ge 1) ''
    Comprueba 'un nombre corto sin su familia se marca' ((Get-ModelosFueraDeLista ($h + ' Terra')).Count -ge 1) ''
    Comprueba 'otro Claude plantado se marca' ((Get-ModelosFueraDeLista ($h + ' Claude Opus 4')).Count -ge 1) ''
  }

  'GMO-04 estan los 9 apartados con su id y en orden, y cada uno lleva lo que pide el contrato' = {
    $h = Lee-Guia
    $ids = @([regex]::Matches($h, '(?is)<section\b[^>]*\bid="([^"]+)"') | ForEach-Object { $_.Groups[1].Value })
    Igual 'los <section>, en orden' ($apartados -join ' | ') ($ids -join ' | ')
    foreach ($a in $apartados) { Comprueba ('el apartado ' + $a + ' lleva un titulo <h2>') ([regex]::IsMatch((Get-Seccion $h $a), '(?is)<h2\b')) '' }
    Comprueba 'no hay calculadora ni controles ni planes' ((Get-FueraDeAlcance $h).Count -eq 0) ((Get-FueraDeAlcance $h) -join ', ')

    # resumen: la regla corta, 5 lineas como mucho: empieza barato y el caro solo para pensar
    $resumen = Get-Seccion $h 'resumen'
    $regla = [regex]::Match($resumen, '(?is)<ol\b[^>]*\bclass="[^"]*\bregla\b[^"]*"[^>]*>(.*?)</ol>').Groups[1].Value
    $lineas = [regex]::Matches($regla, '(?is)<li\b').Count
    Comprueba 'la regla corta tiene de 3 a 5 lineas' ($lineas -ge 3 -and $lineas -le 5) "$lineas"
    Comprueba 'resumen lleva la regla el caro piensa, el barato escribe' ((Get-TextoVisible $resumen).Contains('El caro piensa, el barato escribe')) ''
    $r = Get-TextoApartado $h 'resumen'
    $nombres = @($script:ModelosCerrados | ForEach-Object { Get-NombreModelo $_ })
    $baratos = @($nombres[0], $nombres[5], $nombres[8])
    $caros = @($nombres[1], $nombres[2], $nombres[3], $nombres[4], $nombres[6], $nombres[7])
    $resumenVisible = Get-TextoVisible $resumen
    Comprueba 'resumen dice: empezar siempre por un modelo barato, con el esfuerzo por defecto' ($r -match 'empieza' -and $r -match 'barat' -and $r -match 'por defecto') $r
    foreach ($b in $baratos) { Comprueba ('resumen nombra el barato ' + $b) ($resumenVisible.Contains($b)) '' }
    Comprueba 'resumen dice: sube de esfuerzo antes que de modelo' ($r -match 'esfuerzo antes que de modelo') $r
    Comprueba 'resumen dice: el caro piensa y el barato escribe' ($r -match 'el caro piensa' -and $r -match 'el barato escribe') $r

    # elegir: la tabla de 5 tareas que empieza por los baratos, sin esfuerzo maximo, y la escalera
    $elegir = Get-Seccion $h 'elegir'
    $filas = @(Get-FilasDatos $elegir 'eleccion')
    Igual 'la tabla de elegir tiene 5 filas' 5 $filas.Count
    $tareas = @('pregunta o explicacion de codigo', 'cambio pequeno', 'arreglar un test que falla', 'refactor de varios ficheros', 'plan o diseno')
    for ($i = 0; $i -lt $tareas.Count; $i++) {
      if ($i -ge $filas.Count) { break }
      $celdas = @(Get-Celdas $filas[$i].Resto)
      $primera = Sin-Acentos (Get-TextoPlano ([regex]::Match($filas[$i].Resto, '(?is)<th\b[^>]*>(.*?)</th>').Groups[1].Value))
      Comprueba ('la fila ' + ($i + 1) + ' es: ' + $tareas[$i]) ($primera -eq $tareas[$i]) $primera
      Igual ('la fila ' + ($i + 1) + ' tiene 4 celdas: empieza con, esfuerzo, si falla dos veces y de donde sale') 4 $celdas.Count
      if ($celdas.Count -eq 4) {
        Comprueba ('la fila ' + ($i + 1) + ' no recomienda el esfuerzo maximo') ((Sin-Acentos $celdas[1]) -notmatch 'maxim|\bmax\b') $celdas[1]
        Comprueba ('la fila ' + ($i + 1) + ' dice de donde sale') ((Sin-Acentos $celdas[3]) -match 'uso del equipo|criterio propio|oficial|terminal-bench') $celdas[3]
        Comprueba ('la fila ' + ($i + 1) + ' dice que hacer si falla dos veces') ((Get-TextoPlano $celdas[2]).Length -ge 10) $celdas[2]
        if ($i -le 2) {
          $empieza = $celdas[0]
          Comprueba ('la fila ' + ($i + 1) + ' empieza por un barato') (@($baratos | Where-Object { $empieza.Contains($_) }).Count -ge 1) $empieza
          Comprueba ('la fila ' + ($i + 1) + ' no empieza por un modelo caro') (@($caros | Where-Object { $empieza.Contains($_) }).Count -eq 0) $empieza
        }
      }
    }
    $thead = Sin-Acentos (Get-TextoPlano ([regex]::Match($elegir, '(?is)<thead\b.*?</thead>').Value))
    Comprueba 'la cabecera de elegir: tarea, empieza con, esfuerzo, si falla dos veces, de donde' ($thead -match 'tarea.*empieza con.*esfuerzo.*si falla dos veces.*de donde') $thead
    if ($filas.Count -ge 5) {
      $celdas4 = @(Get-Celdas $filas[3].Resto)
      if ($celdas4.Count -eq 4) { Comprueba 'el refactor: el plan con Sol y lo escribe un barato' ($celdas4[0].Contains($nombres[2]) -and $celdas4[0].Contains($nombres[0])) $celdas4[0] }
      $celdas5 = @(Get-Celdas $filas[4].Resto)
      if ($celdas5.Count -eq 4) { Comprueba 'el plan o diseno: Sol, y el Opus solo si hace falta' ($celdas5[0].Contains($nombres[2]) -and $celdas5[2].Contains($nombres[3])) ($celdas5[0] + ' / ' + $celdas5[2]) }
      $test = Get-TextoPlano $filas[2].Resto
      Comprueba 'arreglar un test no lleva ningun modelo caro (matar moscas a canonazos)' (@($caros | Where-Object { $test.Contains($_) }).Count -eq 0) $test
    }
    $e = Get-TextoApartado $h 'elegir'
    Comprueba 'elegir dice: el caro piensa, el barato escribe' ($e -match 'el caro piensa' -and $e -match 'el barato escribe') $e
    $svg = Sin-Acentos (Get-TextoPlano ([regex]::Match($elegir, '(?is)<svg\b.*?</svg>').Value))
    Comprueba 'elegir lleva el dibujo de la escalera (un <svg>)' ($svg -ne '') ''
    Comprueba 'la escalera va: tarea, barato, falla, sube un nivel de esfuerzo, sigue fallando, otro modelo barato, solo para pensar el caro' ($svg -match 'tarea.*barato.*falla.*sube un nivel de esfuerzo.*sigue fallando.*otro modelo barato.*solo para pensar.*caro') $svg

    # trucos: de 8 a 12, cada uno con su enlace, y los que pide el contrato
    $trucos = Get-Seccion $h 'trucos'
    $lis = @([regex]::Matches($trucos, '(?is)<li\b[^>]*>(.*?)</li>') | ForEach-Object { $_.Groups[1].Value })
    Comprueba 'hay de 8 a 12 trucos' ($lis.Count -ge 8 -and $lis.Count -le 12) "$($lis.Count)"
    foreach ($li in $lis) {
      $enlaces = @([regex]::Matches($li, '(?is)<a\b[^>]*\bhref="([^"]*)"') | ForEach-Object { $_.Groups[1].Value })
      Comprueba ('cada truco enlaza una pagina oficial: ' + (Get-TextoPlano $li).Substring(0, [math]::Min(40, (Get-TextoPlano $li).Length))) (@($enlaces | Where-Object { Test-EnlacePermitido $_ }).Count -ge 1) ($enlaces -join ' ')
    }
    Comprueba 'un truco enlaza guias/copilot-instructions.md del kit y existe' ($trucos.Contains('href="copilot-instructions.md"') -and (Test-Path -LiteralPath (Join-Ruta $raiz 'guias/copilot-instructions.md') -PathType Leaf)) ''
    $t = Get-TextoVisible $trucos
    foreach ($c in @('/init', '/plan', '/compact', '/context', '/usage', '/clear', '/model')) { Comprueba ('trucos habla de ' + $c) ($t.Contains($c)) '' }

    # permisos-cli
    $cli = Get-TextoVisible (Get-Seccion $h 'permisos-cli')
    foreach ($c in @('/permissions', '--allow-tool', '--deny-tool', 'mvn', 'git', '--add-dir', '/reset-allowed-tools', '--yolo', '--allow-all', '--max-ai-credits', '/limits', 'permissions-config.json')) { Comprueba ('permisos-cli habla de ' + $c) ($cli.Contains($c)) '' }
    $cliSin = Sin-Acentos $cli
    Comprueba 'permisos-cli dice que la negacion siempre gana' ($cliSin -match 'deny|negacion|denegacion' -and $cliSin -match 'siempre') $cliSin
    Comprueba 'permisos-cli dice que el tope es blando' ($cliSin -match 'blando') $cliSin
    Comprueba 'permisos-cli dice con que version de la CLI se comprobo' ($cliSin -match 'version de la cli[^0-9]{0,6}\d+\.\d+\.\d+') $cliSin

    # permisos-vscode
    $vs = Get-TextoVisible (Get-Seccion $h 'permisos-vscode')
    foreach ($c in @('chat.tools.terminal.enableAutoApprove', 'chat.tools.terminal.autoApprove', 'chat.tools.global.autoApprove', 'Thinking Effort')) { Comprueba ('permisos-vscode lleva ' + $c) ($vs.Contains($c)) '' }
    Comprueba 'permisos-vscode lleva el aviso de seguridad' ((Sin-Acentos $vs) -match 'aviso|seguridad|riesgo') ''

    # medir: la receta con arreglar.ps1 y como leer un benchmark
    $medir = Get-TextoApartado $h 'medir'
    foreach ($c in @('arreglar.ps1', '-topecreditos', 'terminal-bench 4.1', 'creditos por tarea resuelta', 'esfuerzo maximo', 'java')) { Comprueba ('medir habla de ' + $c) ($medir.Contains($c)) $medir }
    Comprueba 'medir dice que el precio por token no es el precio por tarea' ($medir -match 'precio por token' -and $medir -match 'precio por tarea') $medir
    Comprueba 'medir pide tres pasadas con cada modelo' ($medir -match 'tres pasadas') $medir
    Comprueba 'medir compara dos baratos con el mismo tope, no empuja a un modelo caro' ($medir -match 'dos baratos' -and $medir.Contains((Sin-Acentos $nombres[0])) -and $medir.Contains((Sin-Acentos $nombres[8]))) $medir
    Comprueba 'medir dice que un resultado bajo de un modelo ligero no dice nada de un test de Java de cada dia' ($medir -match 'no dice nada') $medir

    # modelos: la tabla de los 10
    $modelos = @(Get-FilasDatos (Get-Seccion $h 'modelos'))
    Igual 'la tabla de modelos tiene 10 filas' 10 $modelos.Count
    foreach ($par in $citasGitHub.GetEnumerator()) {
      $fila = @($modelos | Where-Object { (Get-NombreFila $_) -ceq $par.Key })
      Igual ('una sola fila con el nombre ' + $par.Key) 1 $fila.Count
      if ($fila.Count -ge 1) {
        $texto = Get-TextoPlano $fila[0].Resto
        Comprueba ($par.Key + ' lleva la cita literal en ingles de GitHub') ($texto.Contains($par.Value)) $texto
      }
    }
    $conOferta = @($modelos | Where-Object { (Get-NombreFila $_) -match '^MAI Code 2' })
    Igual 'las dos filas de MAI Code 2' 2 $conOferta.Count
    foreach ($f in $conOferta) { Comprueba 'MAI avisa de que su precio de oferta acaba el 17-05-2027' ((Get-TextoPlano $f.Resto).Contains('17-05-2027')) '' }
    $hidrogeno = @($modelos | Where-Object { (Get-NombreFila $_) -ceq 'Gemini 4 Hydrogen' })
    if ($hidrogeno.Count -eq 1) { Comprueba 'Gemini 4 Hydrogen lleva no consta' ((Sin-Acentos (Get-TextoPlano $hidrogeno[0].Resto)) -match 'no consta') '' }

    # creditos: sin calculadora, con los tres precios, el dibujo y los tramos
    $cr = Get-TextoApartado $h 'creditos'
    foreach ($c in @('token', 'entrada en cache', 'salida', 'tramo', 'esfuerzo', 'subagente')) { Comprueba ('creditos habla de ' + $c) ($cr.Contains($c)) $cr }
    Igual 'el dibujo de creditos tiene una fila por modelo (10)' 10 @(Get-FilasDatos (Get-Seccion $h 'creditos')).Count
  }

  'GMO-05 cada fila de table.datos lleva el data-fuente de una fuente que existe, y cada fuente es https de un dominio permitido' = {
    $h = Lee-Guia
    Igual 'ningun problema de fuentes' '' ((Get-ProblemasFuentes $h) -join ' / ')
    $fuentes = @(Get-Fuentes $h)
    Comprueba 'hay 8 fuentes como poco' ($fuentes.Count -ge 8) "$($fuentes.Count)"
    $filas = @(Get-FilasDatos $h)
    Comprueba 'hay filas de datos' ($filas.Count -ge 25) "$($filas.Count)"
    $usadas = @($filas | ForEach-Object { $_.Fuente } | Select-Object -Unique)
    foreach ($f in $fuentes) {
      $citada = ($usadas -contains $f.Id) -or ([regex]::Matches($h, [regex]::Escape('href="' + $f.Href + '"')).Count -ge 2)
      Comprueba ('la fuente ' + $f.Id + ' la cita alguna fila o algun enlace de la pagina') $citada ''
    }
    Comprueba 'ninguna fuente es de Artificial Analysis' (-not [regex]::IsMatch($h, '(?i)artificial\s?analysis')) ''
    Comprueba 'las fuentes son https' (@($fuentes | Where-Object { -not $_.Href.StartsWith('https://') }).Count -eq 0) ''
    Comprueba 'Terminal-Bench sale como fuente de tbench.ai' (@($fuentes | Where-Object { $_.Href -match '^https://(?:www\.)?tbench\.ai/' }).Count -ge 1) ''
  }

  'GMO-06 una copia con una fila sin fuente, con una fuente que no existe o con una fuente de un dominio no permitido se marca' = {
    $h = Lee-Guia
    Igual 'la guia limpia no se marca' '' ((Get-ProblemasFuentes $h) -join ' / ')
    $sinFuente = (New-Object System.Text.RegularExpressions.Regex(' data-fuente="[^"]*"')).Replace($h, '', 1)
    $inexistente = (New-Object System.Text.RegularExpressions.Regex('data-fuente="[^"]*"')).Replace($h, 'data-fuente="no-existe"', 1)
    $ajeno = 'artificial' + 'analysis.ai'
    $otroDominio = (New-Object System.Text.RegularExpressions.Regex('href="https://docs\.github\.com/')).Replace($h, ('href="https://' + $ajeno + '/'), 1)
    $sinHttps = (New-Object System.Text.RegularExpressions.Regex('href="https://docs\.github\.com/')).Replace($h, 'href="http://docs.github.com/', 1)
    $sinLicencia = (New-Object System.Text.RegularExpressions.Regex('class="lic"')).Replace($h, 'class="otra"', 1)
    $plantas = [ordered]@{ 'una fila sin data-fuente' = $sinFuente; 'una fila con una fuente que no existe' = $inexistente; 'una fuente de otro dominio' = $otroDominio; 'una fuente sin https' = $sinHttps; 'una fuente sin licencia' = $sinLicencia }
    foreach ($k in $plantas.Keys) {
      Comprueba ('la copia cambia la guia (' + $k + ')') ($plantas[$k] -cne $h) ''
      Comprueba ('se marca: ' + $k) ((Get-ProblemasFuentes $plantas[$k]).Count -ge 1) ''
    }
  }

  'GMO-07 cada celda de creditos muestra su data-usd x 100, y los creditos por tarea resuelta y las veces mas caro salen de sus datos' = {
    $h = Lee-Guia
    Igual 'ninguna cifra mal' '' ((Get-CifrasMalas $h) -join ' / ')
    $celdas = @([regex]::Matches($h, '(?is)<(?:td|span)\b[^>]*\sdata-usd="[^"]*"'))
    Comprueba 'hay 40 celdas con data-usd como poco' ($celdas.Count -ge 40) "$($celdas.Count)"
    $modelos = @(Get-FilasDatos (Get-Seccion $h 'modelos'))
    foreach ($f in $modelos) { Comprueba ('una fila de modelos lleva 3 precios con data-usd: ' + (Get-TextoPlano $f.Resto).Substring(0, 12)) ([regex]::Matches($f.Resto, '\sdata-usd="').Count -ge 3) '' }
    Comprueba 'el apartado medir lleva creditos por tarea resuelta calculados (data-coste y data-tasa)' ([regex]::Matches((Get-Seccion $h 'medir'), '\sdata-tasa="').Count -ge 6) ''
    Comprueba 'el apartado creditos lleva las veces mas caro (data-veces)' ([regex]::Matches((Get-Seccion $h 'creditos'), '\sdata-veces="').Count -ge 10) ''
    $mal = (New-Object System.Text.RegularExpressions.Regex('(\sdata-usd="[^"]*"[^>]*>)([0-9])')).Replace($h, '${1}9${2}', 1)
    Comprueba 'una cifra cambiada a mano se marca' ((Get-CifrasMalas $mal).Count -ge 1) ''
  }

  'GMO-08 cada -Parametro de los ejemplos existe en el param de su script; uno inventado se marca' = {
    $h = Lee-Guia
    $md = ConvertTo-EjemplosMarkdown $h
    Comprueba 'hay un ejemplo con arreglar.ps1' ($md.Contains('arreglar.ps1')) ''
    $malos = @(Get-ParametrosInventados $md $raiz)
    Igual 'ningun parametro inventado' '' ($malos -join ', ')
    $usados = @([regex]::Matches($md, '(?<![\w-])-(Test|Repo|Modelo|TopeCreditos)\b') | ForEach-Object { $_.Groups[1].Value } | Select-Object -Unique)
    Comprueba 'el ejemplo usa -Test, -Repo, -Modelo y -TopeCreditos' ($usados.Count -eq 4) ($usados -join ',')
    $conInventado = $h.Replace('</body>', '<pre>.\arreglar.ps1 -Test X -Inventado 3</pre></body>')
    Comprueba 'la copia cambia la guia' ($conInventado -cne $h) ''
    Igual 'un parametro inventado se marca' 'arreglar.ps1: -Inventado' ((Get-ParametrosInventados (ConvertTo-EjemplosMarkdown $conInventado) $raiz) -join ', ')
    $enCode = $h.Replace('</body>', '<p><code>.\arreglar.ps1 -Falso 1</code></p></body>')
    Igual 'un parametro inventado en un <code> se marca' 'arreglar.ps1: -Falso' ((Get-ParametrosInventados (ConvertTo-EjemplosMarkdown $enCode) $raiz) -join ', ')
  }

  'GMO-09 fuentes lleva Comprobado el con una fecha y la version de la CLI' = {
    $h = Lee-Guia
    $f = Sin-Acentos (Get-TextoVisible (Get-Seccion $h 'fuentes'))
    Comprueba 'lleva "comprobado el" con una fecha dd-mm-aaaa' ($f -match 'comprobado el \d{1,2}-\d{1,2}-\d{4}') $f
    Comprueba 'lleva la version de la CLI' ($f -match 'version de la cli[^0-9]{0,6}\d+\.\d+\.\d+') $f
  }

  'GMO-11 el texto visible no da dinero: ni un $ junto a una cifra, ni USD, ni dolar' = {
    $h = Lee-Guia
    Igual 'la guia no da dinero' '' ((Get-DineroVisible $h) -join ', ')
    Comprueba 'los data-usd siguen ahi (el precio se esconde, no se quita)' ([regex]::Matches($h, '\sdata-usd="').Count -ge 40) ''
    $dinero = '0,50 ' + '$'
    $plantas = [ordered]@{
      'un $ despues de una cifra' = $h.Replace('</body>', '<p>cuesta ' + $dinero + ' al mes</p></body>')
      'un $ antes de una cifra' = $h.Replace('</body>', '<p>cuesta ' + '$' + '5</p></body>')
      'USD' = $h.Replace('</body>', '<p>1 credito son 0,01 USD</p></body>')
      'dolar' = $h.Replace('</body>', ('<p>un d' + [string][char]0x00F3 + 'lar</p></body>'))
      'un $ en una entidad HTML' = $h.Replace('</body>', '<p>cuesta 3 &#36;</p></body>')
    }
    foreach ($k in $plantas.Keys) {
      Comprueba ('la copia cambia la guia (' + $k + ')') ($plantas[$k] -cne $h) ''
      Comprueba ('se marca: ' + $k) ((Get-DineroVisible $plantas[$k]).Count -ge 1) ''
    }
    $suelto = $h.Replace('</body>', '<p>la carpeta es <code>$HOME\.copilot</code></p><p hidden data-usd="0.50">50</p></body>')
    Igual 'un $ suelto y un data-usd escondido no se marcan' '' ((Get-DineroVisible $suelto) -join ', ')
  }
}

Invoke-Banco $casos 'probar-guia-modelos.ps1'
