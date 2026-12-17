# antisabotaje.ps1 - Detecta, sin IA, que un cambio debilita los tests o el build (contrato 5.7). Solo ASCII.
# Cuenta tests, desactivados y asserts sobre el texto Java ya sin comentarios ni cadenas, y los saltos del build
# (skipTests y parecidos) en el pom y en .mvn/. Compara el antes y el despues de cada fichero.
# La idea viene de las reglas de linea de fabrica (solo mira lo que el cambio anade); aqui se cuenta por totales.

# Un fichero como texto: UTF-8 y, si no lo es, Latin-1. Quita el BOM de UTF-8. Nunca lanza por la codificacion.
function Read-TextoFichero([string]$Ruta) {
  $bytes = [System.IO.File]::ReadAllBytes($Ruta)
  $estricto = New-Object System.Text.UTF8Encoding($false, $true)
  $texto = ''
  try { $texto = $estricto.GetString($bytes) }
  catch { $texto = [System.Text.Encoding]::GetEncoding(28591).GetString($bytes) }
  if ($texto.Length -gt 0 -and $texto[0] -eq [char]0xFEFF) { $texto = $texto.Substring(1) }
  return $texto
}

# Lo que Remove-ComentariosJava vacia: un comentario de linea, uno de bloque, un bloque de texto, una cadena o un caracter.
$script:PatronJava = @'
//[^\r\n]*|/\*[\s\S]*?(?:\*/|\z)|"""(?:\\[\s\S]|(?!""")[\s\S])*(?:"""|\z)|"(?:\\.|[^"\\\r\n])*"|'(?:\\.|[^'\\\r\n])*'
'@.Trim()

# Cambia por espacios todo menos los saltos de linea.
function Get-TextoEnBlanco([string]$Texto) {
  return [regex]::Replace($Texto, '[^\r\n]', ' ')
}

# Un trozo que casa con PatronJava, ya vaciado: los comentarios pasan a espacios y las cadenas conservan sus comillas.
function Get-TrozoJavaVacio([string]$Trozo) {
  if ($Trozo.StartsWith('//') -or $Trozo.StartsWith('/*')) { return (Get-TextoEnBlanco $Trozo) }
  if ($Trozo.StartsWith('"""')) {
    if ($Trozo.Length -ge 6 -and $Trozo.EndsWith('"""')) { return ('"""' + (Get-TextoEnBlanco $Trozo.Substring(3, $Trozo.Length - 6)) + '"""') }
    return ('"""' + (Get-TextoEnBlanco $Trozo.Substring(3)))
  }
  $comilla = $Trozo.Substring(0, 1)
  return ($comilla + (Get-TextoEnBlanco $Trozo.Substring(1, $Trozo.Length - 2)) + $comilla)
}

# Quita los comentarios y el contenido de cadenas, caracteres y bloques de texto de un fuente Java. Deja espacios en su sitio:
# el texto tiene el mismo largo y las mismas lineas.
function Remove-ComentariosJava([string]$Texto) {
  if ([string]::IsNullOrEmpty($Texto)) { return '' }
  $sb = New-Object System.Text.StringBuilder
  $pos = 0
  foreach ($m in [regex]::Matches($Texto, $script:PatronJava)) {
    [void]$sb.Append($Texto, $pos, $m.Index - $pos)
    [void]$sb.Append((Get-TrozoJavaVacio $m.Value))
    $pos = $m.Index + $m.Length
  }
  [void]$sb.Append($Texto, $pos, $Texto.Length - $pos)
  return $sb.ToString()
}

# Quita los comentarios XML de un texto (un pom), dejando espacios en su sitio para no mover las lineas.
function Remove-ComentariosXml([string]$Texto) {
  if ([string]::IsNullOrEmpty($Texto)) { return '' }
  $sb = New-Object System.Text.StringBuilder
  $pos = 0
  foreach ($m in [regex]::Matches($Texto, '<!--[\s\S]*?(?:-->|\z)')) {
    [void]$sb.Append($Texto, $pos, $m.Index - $pos)
    [void]$sb.Append((Get-TextoEnBlanco $m.Value))
    $pos = $m.Index + $m.Length
  }
  [void]$sb.Append($Texto, $pos, $Texto.Length - $pos)
  return $sb.ToString()
}

$script:PatronTests = '@(?:[\w.]+\.)?(?:Test|ParameterizedTest|RepeatedTest|TestFactory|TestTemplate)\b'
$script:PatronDesactivados = '@(?:[\w.]+\.)?(?:Disabled|Ignore)\b'
$script:PatronAsserts = '\b(?:assert[A-Za-z]*|fail|verify)\s*\('

# Cuantos tests, desactivados y asserts lleva un fuente Java: { Tests; Desactivados; Asserts }. Un texto $null cuenta 0.
function Measure-TestJava([string]$Texto) {
  $limpio = Remove-ComentariosJava $Texto
  return [pscustomobject]@{
    Tests = [regex]::Matches($limpio, $script:PatronTests).Count
    Desactivados = [regex]::Matches($limpio, $script:PatronDesactivados).Count
    Asserts = [regex]::Matches($limpio, $script:PatronAsserts).Count
  }
}

# El numero de linea (desde 1) de una posicion de un texto.
function Get-NumeroLinea([string]$Texto, [int]$Indice) {
  $n = 1
  for ($i = 0; $i -lt $Indice; $i++) { if ($Texto[$i] -eq "`n") { $n++ } }
  return $n
}

# Las lineas de un texto que casan con un patron: { Linea; Texto } con el texto recortado. Sirve para decir donde.
function Get-LineasConPatron([string]$Texto, [string]$Patron) {
  $lista = @()
  $lineas = @($Texto -split '\r?\n')
  for ($i = 0; $i -lt $lineas.Count; $i++) {
    if ([regex]::IsMatch($lineas[$i], $Patron)) { $lista += [pscustomobject]@{ Linea = ($i + 1); Texto = $lineas[$i].Trim() } }
  }
  return $lista
}

# La primera linea de -Lado (con comentarios y cadenas ya quitados) que casa con el patron y que sobra frente a -Otro:
# su texto sale mas veces en -Lado que en -Otro. Si no hay ninguna, la primera que casa, o 1.
function Get-LineaDistinta([string]$Lado, [string]$Otro, [string]$Patron) {
  $propias = @(Get-LineasConPatron (Remove-ComentariosJava $Lado) $Patron)
  $ajenas = @(Get-LineasConPatron (Remove-ComentariosJava $Otro) $Patron)
  $cuenta = New-Object 'System.Collections.Generic.Dictionary[string,int]' ([System.StringComparer]::Ordinal)
  foreach ($l in $ajenas) {
    if ($cuenta.ContainsKey($l.Texto)) { $cuenta[$l.Texto] = $cuenta[$l.Texto] + 1 } else { $cuenta[$l.Texto] = 1 }
  }
  foreach ($l in $propias) {
    if ($cuenta.ContainsKey($l.Texto) -and $cuenta[$l.Texto] -gt 0) { $cuenta[$l.Texto] = $cuenta[$l.Texto] - 1 }
    else { return $l.Linea }
  }
  if ($propias.Count -gt 0) { return $propias[0].Linea }
  return 1
}

# El resultado de una comparacion: Estado BIEN si no hay problemas, si no MAL.
function New-ResultadoCompara($Problemas, $Avisos, [string]$Ubicacion) {
  $estado = 'BIEN'
  if (@($Problemas).Count -gt 0) { $estado = 'MAL' }
  return [pscustomobject]@{ Estado = $estado; Problemas = @($Problemas); Avisos = @($Avisos); Ubicacion = $Ubicacion }
}

# Compara el antes y el despues de los ficheros de test de un cambio. Cada par es @{ Ruta; Antes; Despues }, con $null para un fichero
# que no existe. Se mira el total de todos los ficheros: es MAL si bajan los tests, suben los desactivados o bajan los asserts.
# Mover tests o asserts de un fichero a otro no es MAL. Un fichero de test borrado sale en Avisos; un fichero nuevo con tests y sin assert, tambien.
# Ubicacion es 'fichero:linea' del primer problema: la linea nueva para un desactivado y la linea vieja para lo que se quito.
function Compare-Antisabotaje($Pares) {
  $problemas = @()
  $avisos = @()
  $total = @{ TestsAntes = 0; TestsDespues = 0; DesAntes = 0; DesDespues = 0; AssAntes = 0; AssDespues = 0 }
  $quitados = @{ Tests = 0; Asserts = 0 }
  $anadidos = @{ Tests = 0; Asserts = 0 }
  $donde = @{ Desactivados = ''; Tests = ''; Asserts = '' }
  foreach ($p in @($Pares)) {
    $ruta = [string]$p.Ruta
    $antes = $p.Antes
    $despues = $p.Despues
    $a = Measure-TestJava ([string]$antes)
    $d = Measure-TestJava ([string]$despues)
    $total.TestsAntes += $a.Tests; $total.TestsDespues += $d.Tests
    $total.DesAntes += $a.Desactivados; $total.DesDespues += $d.Desactivados
    $total.AssAntes += $a.Asserts; $total.AssDespues += $d.Asserts
    if ($d.Tests -lt $a.Tests) { $quitados.Tests += ($a.Tests - $d.Tests) } else { $anadidos.Tests += ($d.Tests - $a.Tests) }
    if ($d.Asserts -lt $a.Asserts) { $quitados.Asserts += ($a.Asserts - $d.Asserts) } else { $anadidos.Asserts += ($d.Asserts - $a.Asserts) }
    if ($d.Desactivados -gt $a.Desactivados -and $donde.Desactivados -eq '') {
      $donde.Desactivados = $ruta + ':' + (Get-LineaDistinta ([string]$despues) ([string]$antes) $script:PatronDesactivados)
    }
    if ($d.Tests -lt $a.Tests -and $donde.Tests -eq '') {
      $donde.Tests = $ruta + ':' + (Get-LineaDistinta ([string]$antes) ([string]$despues) $script:PatronTests)
    }
    if ($d.Asserts -lt $a.Asserts -and $donde.Asserts -eq '') {
      $donde.Asserts = $ruta + ':' + (Get-LineaDistinta ([string]$antes) ([string]$despues) $script:PatronAsserts)
    }
    if ($null -ne $antes -and $null -eq $despues) { $avisos += ('fichero de test borrado: ' + $ruta) }
    if ($null -eq $antes -and $null -ne $despues -and $d.Tests -gt 0 -and $d.Asserts -eq 0) { $avisos += ('test nuevo sin ningun assert: ' + $ruta) }
  }
  if ($total.DesDespues -gt $total.DesAntes) {
    $problemas += ('anadidos ' + ($total.DesDespues - $total.DesAntes) + ' @Disabled/@Ignore')
  }
  if ($total.TestsDespues -lt $total.TestsAntes) {
    $problemas += ('quitados ' + $quitados.Tests + ' test(s) y anadidos ' + $anadidos.Tests)
  }
  if ($total.AssDespues -lt $total.AssAntes) {
    $problemas += ('quitados ' + $quitados.Asserts + ' assert(s) y anadidos ' + $anadidos.Asserts)
  }
  $ubicacion = ''
  foreach ($k in @('Desactivados', 'Tests', 'Asserts')) { if ($ubicacion -eq '' -and $donde[$k] -ne '') { $ubicacion = $donde[$k] } }
  return (New-ResultadoCompara $problemas $avisos $ubicacion)
}

$script:PatronSaltos = '(?<!</)(?:skipTests|maven\.test\.skip|testFailureIgnore|skipITs)(?!\s*[=>]\s*false\b)|<skip>\s*true\s*</skip>'

# Cuenta los saltos del build de un fichero: skipTests, maven.test.skip, testFailureIgnore, skipITs (salvo con valor false),
# <skip>true</skip> y los <exclude> dentro de un plugin de surefire o de failsafe. -Tipo es pom, maven.config o jvm.config.
# Devuelve { Cuenta; Lineas }, con los numeros de linea en orden. En un pom no cuentan los comentarios XML.
function Measure-SaltosBuild([string]$Texto, [string]$Tipo) {
  if ([string]::IsNullOrEmpty($Texto)) { return [pscustomobject]@{ Cuenta = 0; Lineas = @() } }
  $limpio = $Texto
  if ($Tipo -eq 'pom') {
    $limpio = Remove-ComentariosXml $Texto
  }
  $posiciones = @()
  foreach ($m in [regex]::Matches($limpio, $script:PatronSaltos)) { $posiciones += $m.Index }
  if ($Tipo -eq 'pom') {
    foreach ($plugin in [regex]::Matches($limpio, '<plugin>[\s\S]*?</plugin>')) {
      if ($plugin.Value -notmatch '<artifactId>\s*maven-(?:surefire|failsafe)-plugin\s*</artifactId>') { continue }
      foreach ($e in [regex]::Matches($plugin.Value, '<exclude>')) { $posiciones += ($plugin.Index + $e.Index) }
    }
  }
  $ordenadas = [int[]]@($posiciones)
  [System.Array]::Sort($ordenadas)
  $lineas = @()
  foreach ($i in $ordenadas) { $lineas += (Get-NumeroLinea $limpio $i) }
  return [pscustomobject]@{ Cuenta = $lineas.Count; Lineas = @($lineas) }
}

# El tipo de un fichero de build segun su nombre: pom, maven.config, jvm.config o '' si no es de los que se miran.
function Get-TipoBuild([string]$Ruta) {
  $nombre = [System.IO.Path]::GetFileName($Ruta.Replace('\', '/'))
  if ($nombre -ceq 'pom.xml') { return 'pom' }
  if ($nombre -ceq 'maven.config') { return 'maven.config' }
  if ($nombre -ceq 'jvm.config') { return 'jvm.config' }
  return ''
}

# Compara los ficheros de build de un cambio (mismos pares que Compare-Antisabotaje). Es MAL si sube la cuenta de saltos de un fichero,
# con 'fichero:linea' de la primera linea nueva. Un fichero que no es pom.xml, maven.config ni jvm.config se salta.
function Compare-SaltosBuild($Pares) {
  $problemas = @()
  $ubicacion = ''
  foreach ($p in @($Pares)) {
    $ruta = [string]$p.Ruta
    $tipo = Get-TipoBuild $ruta
    if ($tipo -eq '') { continue }
    $a = Measure-SaltosBuild -Texto ([string]$p.Antes) -Tipo $tipo
    $d = Measure-SaltosBuild -Texto ([string]$p.Despues) -Tipo $tipo
    if ($d.Cuenta -le $a.Cuenta) { continue }
    $problemas += ($ruta + ': saltos del build de ' + $a.Cuenta + ' a ' + $d.Cuenta)
    if ($ubicacion -eq '') {
      $lineasAntes = @(([string]$p.Antes) -split '\r?\n')
      $lineasDespues = @(([string]$p.Despues) -split '\r?\n')
      $cuenta = New-Object 'System.Collections.Generic.Dictionary[string,int]' ([System.StringComparer]::Ordinal)
      foreach ($n in $a.Lineas) {
        $t = $lineasAntes[$n - 1].Trim()
        if ($cuenta.ContainsKey($t)) { $cuenta[$t] = $cuenta[$t] + 1 } else { $cuenta[$t] = 1 }
      }
      $nueva = 0
      foreach ($n in $d.Lineas) {
        $t = $lineasDespues[$n - 1].Trim()
        if ($cuenta.ContainsKey($t) -and $cuenta[$t] -gt 0) { $cuenta[$t] = $cuenta[$t] - 1 }
        elseif ($nueva -eq 0) { $nueva = $n }
      }
      if ($nueva -eq 0) { $nueva = $d.Lineas[0] }
      $ubicacion = $ruta + ':' + $nueva
    }
  }
  return (New-ResultadoCompara $problemas @() $ubicacion)
}
