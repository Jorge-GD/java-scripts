# secretos.ps1 - Quita los secretos de un texto antes de mandarlo al agente o de ensenarlo. Solo ASCII.
# Son las reglas de un redactor de otro proyecto del autor, pasadas a regex de .NET: los cuantificadores posesivos
# son grupos atomicos y \d es [0-9]. Cada regla solo corre si el texto lleva una de sus pistas (una busqueda literal barata).
# La clave privada PEM no es una regla: se busca a mano en una sola pasada (Protect-ClavesPrivadas).

function New-ReglaSecreto([string]$Tipo, [string[]]$Pistas, [bool]$IgnoraMayus, [string]$Patron, [string]$Reemplazo) {
  return [pscustomobject]@{ Tipo = $Tipo; Pistas = @($Pistas); IgnoraMayus = $IgnoraMayus; Patron = $Patron; Reemplazo = $Reemplazo; Regex = $null; RegexRapida = $null }
}

# Una clave generica (token, secret...) con su valor entre comillas o sin ellas.
function Get-PatronGenerico([string]$Clave, [bool]$ConComillas) {
  $inicio = '(?i)((?<![A-Za-z0-9_.-])[a-z0-9_.-]*(?:' + $Clave + ')'
  if ($ConComillas) {
    return ($inicio + '["'']?(?>[ \t]*)[:=](?!=)(?>[ \t]*))(["''])(?!\[REDACTED_)(?:\$\{[A-Za-z0-9_.-]+:[^}"''\r\n]{12,}\}|(?!\$\{)[^"''\s()<>\r\n]{12,})\2')
  }
  return ($inicio + '(?>[ \t]*)[:=](?!=)(?>[ \t]*))(?!\[REDACTED_)(?!["''])(?:\$\{[A-Za-z0-9_.-]+:[^}\s"''`\r\n]{12,}\}|(?!\$\{)(?>[^\s"''`&;,)}\]<>()\[\r\n]{12,}))(?![\[(])')
}

function Get-ReglasSecretos {
  if ($null -ne $script:ReglasSecretos) { return $script:ReglasSecretos }
  $octeto = '(?:25[0-5]|2[0-4][0-9]|1[0-9][0-9]|[1-9]?[0-9])'
  $autorizacionVacia = '(?!\[REDACTED_|(?:Bearer|Basic)[ \t]+\[REDACTED_)'
  $r = New-Object System.Collections.ArrayList
  [void]$r.Add((New-ReglaSecreto -Tipo 'BEARER' -Pistas @('bearer') -IgnoraMayus $true `
        -Patron '(?i)(\bBearer(?>[ \t]+))(?!\[REDACTED_)[A-Za-z0-9\-._~+/]{8,}=*' `
        -Reemplazo '$1[REDACTED_BEARER]'))
  [void]$r.Add((New-ReglaSecreto -Tipo 'BASIC' -Pistas @('Basic') -IgnoraMayus $false `
        -Patron '(\bBasic(?>[ \t]+))(?!\[REDACTED_)(?=[A-Za-z0-9+/]*[0-9+/=A-Z])[A-Za-z0-9+/]{8,}={0,2}' `
        -Reemplazo '$1[REDACTED_BASIC]'))
  [void]$r.Add((New-ReglaSecreto -Tipo 'AUTHORIZATION' -Pistas @('authorization') -IgnoraMayus $true `
        -Patron ('(?im)^((?>[ \t]*)(?:Proxy-)?Authorization(?>[ \t]*):(?>[ \t]*))' + $autorizacionVacia + '([^\r\n]+)') `
        -Reemplazo '$1[REDACTED_AUTHORIZATION]'))
  [void]$r.Add((New-ReglaSecreto -Tipo 'AUTHORIZATION' -Pistas @('authorization') -IgnoraMayus $true `
        -Patron ('(?i)(\b(?:Proxy-)?Authorization(?>[ \t]*):(?>[ \t]*))' + $autorizacionVacia + '(?:(?:Bearer|Basic|Token|Digest|ApiKey|AWS4-HMAC-SHA256)[ \t]+[^\s"'',;}\r\n\]]+|[^\s"'',;}\r\n\]]+)') `
        -Reemplazo '$1[REDACTED_AUTHORIZATION]'))
  [void]$r.Add((New-ReglaSecreto -Tipo 'GITHUB_PAT' -Pistas @('github_pat_') -IgnoraMayus $false `
        -Patron '(?<![A-Za-z0-9])github_pat_[A-Za-z0-9_]{22,}' `
        -Reemplazo '[REDACTED_GITHUB_PAT]'))
  [void]$r.Add((New-ReglaSecreto -Tipo 'GITHUB' -Pistas @('ghp_', 'gho_', 'ghu_', 'ghs_', 'ghr_') -IgnoraMayus $false `
        -Patron '(?<![A-Za-z0-9])gh[pousr]_[A-Za-z0-9]{20,}' `
        -Reemplazo '[REDACTED_GITHUB]'))
  [void]$r.Add((New-ReglaSecreto -Tipo 'SK' -Pistas @('sk-') -IgnoraMayus $false `
        -Patron '(?<![A-Za-z0-9])sk-[A-Za-z0-9_\-]{20,}' `
        -Reemplazo '[REDACTED_SK]'))
  [void]$r.Add((New-ReglaSecreto -Tipo 'GOOGLE' -Pistas @('AIza') -IgnoraMayus $false `
        -Patron '(?<![A-Za-z0-9])AIza[0-9A-Za-z_\-]{30,}' `
        -Reemplazo '[REDACTED_GOOGLE]'))
  [void]$r.Add((New-ReglaSecreto -Tipo 'GROQ' -Pistas @('gsk_') -IgnoraMayus $false `
        -Patron '(?<![A-Za-z0-9])gsk_[A-Za-z0-9]{20,}' `
        -Reemplazo '[REDACTED_GROQ]'))
  [void]$r.Add((New-ReglaSecreto -Tipo 'XAI' -Pistas @('xai-') -IgnoraMayus $false `
        -Patron '(?<![A-Za-z0-9])xai-[A-Za-z0-9]{20,}' `
        -Reemplazo '[REDACTED_XAI]'))
  [void]$r.Add((New-ReglaSecreto -Tipo 'JWT' -Pistas @('eyJ') -IgnoraMayus $false `
        -Patron '\beyJ[A-Za-z0-9_-]{4,}\.eyJ[A-Za-z0-9_-]{4,}\.[A-Za-z0-9_-]{4,}\b' `
        -Reemplazo '[REDACTED_JWT]'))
  [void]$r.Add((New-ReglaSecreto -Tipo 'URL' -Pistas @('://') -IgnoraMayus $false `
        -Patron '((?<![A-Za-z0-9+.-])[a-zA-Z][a-zA-Z0-9+.-]{0,24}://(?>[^:/?#\s"''\\<>`]+):)(?!\[REDACTED_)((?>[^/?#\s"''\\<>`&)@]+))(?=@)' `
        -Reemplazo '$1[REDACTED_URL]'))
  [void]$r.Add((New-ReglaSecreto -Tipo 'AWS_KEY' -Pistas @('aws') -IgnoraMayus $true `
        -Patron '(?i)(\b(?:aws_secret_access_key|aws_access_key_id|aws_session_token|aws\.secretKey|aws\.accessKeyId)(?>[ \t]*)[:=](?>[ \t]*)(?>["'']?))(?!\[REDACTED_)([A-Za-z0-9/+=_-]{16,})(["'']?)' `
        -Reemplazo '$1[REDACTED_AWS_KEY]$3'))
  [void]$r.Add((New-ReglaSecreto -Tipo 'AWS_KEY' -Pistas @('AKIA', 'ASIA', 'AGPA', 'AIDA', 'AROA', 'AIPA', 'ANPA', 'ANVA') -IgnoraMayus $false `
        -Patron '\b(?:AKIA|ASIA|AGPA|AIDA|AROA|AIPA|ANPA|ANVA)[A-Z0-9]{16}\b' `
        -Reemplazo '[REDACTED_AWS_KEY]'))
  [void]$r.Add((New-ReglaSecreto -Tipo 'PASSWORD' -Pistas @('passw', 'pwd') -IgnoraMayus $true `
        -Patron '(?i)((?<![A-Za-z0-9_.-])[a-z0-9_.-]*(?:password|passwd|pwd)["'']?(?>[ \t]*)[:=](?!=)(?>[ \t]*))(["''])(?!\[REDACTED_)(?:\$\{[A-Za-z0-9_.-]+:[^}"''\r\n]{12,}\}|(?!\$\{)[^"''\r\n]+)\2' `
        -Reemplazo '$1$2[REDACTED_PASSWORD]$2'))
  [void]$r.Add((New-ReglaSecreto -Tipo 'PASSWORD' -Pistas @('passw', 'pwd') -IgnoraMayus $true `
        -Patron '(?i)((?<![A-Za-z0-9_.-])[a-z0-9_.-]*(?:password|passwd|pwd)(?>[ \t]*)[:=](?!=)(?>[ \t]*))(?!\[REDACTED_)(?!["''])(?:\$\{[A-Za-z0-9_.-]+:[^}\s"''`\r\n]{12,}\}|(?!\$\{)(?>[^\s&;,)}\]"''`(\[\r\n]+))(?![\[(])' `
        -Reemplazo '$1[REDACTED_PASSWORD]'))
  foreach ($g in @(
      @('CLIENT_SECRET', 'client[_-]?secret', 'secret'),
      @('ACCESS_KEY', 'access[_-]?key', 'access'),
      @('API_KEY', 'api[_-]?key|apikey', 'api'),
      @('TOKEN', 'token', 'token'),
      @('SECRET', 'secret', 'secret'))) {
    foreach ($conComillas in @($true, $false)) {
      $sustituto = '$1[REDACTED_' + $g[0] + ']'
      if ($conComillas) { $sustituto = '$1$2[REDACTED_' + $g[0] + ']$2' }
      [void]$r.Add((New-ReglaSecreto -Tipo $g[0] -Pistas @($g[2]) -IgnoraMayus $true -Patron (Get-PatronGenerico -Clave $g[1] -ConComillas $conComillas) -Reemplazo $sustituto))
    }
  }
  [void]$r.Add((New-ReglaSecreto -Tipo 'PRIVATE_IP' -Pistas @('10.', '172.', '192.168.') -IgnoraMayus $false `
        -Patron ('(?<![A-Za-z0-9_.])(?:10\.' + $octeto + '\.' + $octeto + '\.' + $octeto + '|172\.(?:1[6-9]|2[0-9]|3[01])\.' + $octeto + '\.' + $octeto + '|192\.168\.' + $octeto + '\.' + $octeto + ')(?![A-Za-z0-9_])(?!\.[0-9])(?!\.[A-Za-z_])') `
        -Reemplazo '[REDACTED_PRIVATE_IP]'))
  $script:ReglasSecretos = @($r)
  return $script:ReglasSecretos
}

$script:RegexEtiquetaPem = New-Object System.Text.RegularExpressions.Regex('\G[A-Z0-9 ]*', [System.Text.RegularExpressions.RegexOptions]::CultureInvariant)

# Si en -Desde empieza la etiqueta de una clave privada PEM (letras mayusculas, cifras y espacios con PRIVATE KEY dentro, y despues cinco
# guiones), devuelve el sitio donde acaban esos guiones. Si no, -1.
function Get-FinEtiquetaPem([string]$Texto, [int]$Desde) {
  $m = $script:RegexEtiquetaPem.Match($Texto, $Desde)
  if (-not $m.Success -or -not $m.Value.Contains('PRIVATE KEY')) { return -1 }
  $fin = $Desde + $m.Length
  if ([string]::CompareOrdinal($Texto, $fin, '-----', 0, 5) -ne 0) { return -1 }
  return ($fin + 5)
}

# Cada clave privada PEM (de un BEGIN con PRIVATE KEY al primer END con PRIVATE KEY que le sigue) pasa a [REDACTED_PRIVATE_KEY].
# Va en una sola pasada con IndexOf, sin regex con retroceso: con miles de BEGIN sin END, esa regex tardaba minutos en 5 MB.
# Un BEGIN sin END no se toca. Devuelve { Texto; Cuenta }.
function Protect-ClavesPrivadas([string]$Texto) {
  $salida = New-Object System.Text.StringBuilder
  $cuenta = 0
  $copiado = 0
  $buscar = 0
  while ($buscar -lt $Texto.Length) {
    $inicio = $Texto.IndexOf('-----BEGIN ', $buscar, [System.StringComparison]::Ordinal)
    if ($inicio -lt 0) { break }
    $finCabecera = Get-FinEtiquetaPem -Texto $Texto -Desde ($inicio + 11)
    if ($finCabecera -lt 0) { $buscar = $inicio + 11; continue }
    $finClave = -1
    $e = $finCabecera
    while ($finClave -lt 0) {
      $e = $Texto.IndexOf('-----END ', $e, [System.StringComparison]::Ordinal)
      if ($e -lt 0) { break }
      $finClave = Get-FinEtiquetaPem -Texto $Texto -Desde ($e + 9)
      $e += 9
    }
    if ($finClave -lt 0) { break }
    [void]$salida.Append($Texto, $copiado, $inicio - $copiado)
    [void]$salida.Append('[REDACTED_PRIVATE_KEY]')
    $cuenta++
    $copiado = $finClave
    $buscar = $finClave
  }
  if ($cuenta -eq 0) { return [pscustomobject]@{ Texto = $Texto; Cuenta = 0 } }
  [void]$salida.Append($Texto, $copiado, $Texto.Length - $copiado)
  return [pscustomobject]@{ Texto = $salida.ToString(); Cuenta = $cuenta }
}

# Lleva el texto alguna de las pistas literales de una regla?
function Test-PistasSecreto([string]$Texto, [string[]]$Pistas, [bool]$IgnoraMayus) {
  $modo = [System.StringComparison]::Ordinal
  if ($IgnoraMayus) { $modo = [System.StringComparison]::OrdinalIgnoreCase }
  foreach ($p in $Pistas) {
    if ($Texto.IndexOf($p, $modo) -ge 0) { return $true }
  }
  return $false
}

# La regex de una regla, hecha la primera vez que se pide. Para un texto grande se compila, que tarda mas en crearse y menos en correr.
function Get-RegexSecreto($Regla, [bool]$Grande) {
  $opciones = [System.Text.RegularExpressions.RegexOptions]::CultureInvariant
  if ($Grande) {
    if ($null -eq $Regla.RegexRapida) {
      $Regla.RegexRapida = New-Object System.Text.RegularExpressions.Regex($Regla.Patron, ($opciones -bor [System.Text.RegularExpressions.RegexOptions]::Compiled))
    }
    return $Regla.RegexRapida
  }
  if ($null -eq $Regla.Regex) { $Regla.Regex = New-Object System.Text.RegularExpressions.Regex($Regla.Patron, $opciones) }
  return $Regla.Regex
}

# Cada secreto del texto pasa a [REDACTED_<TIPO>]. Devuelve { Texto; Cuenta; Tipos }.
function Protect-Secretos([string]$Texto) {
  if ([string]::IsNullOrEmpty($Texto)) { return [pscustomobject]@{ Texto = ''; Cuenta = 0; Tipos = @() } }
  $actual = $Texto
  $total = 0
  $tipos = @()
  if ($actual.IndexOf('PRIVATE KEY', [System.StringComparison]::Ordinal) -ge 0) {
    $claves = Protect-ClavesPrivadas -Texto $actual
    if ($claves.Cuenta -gt 0) { $actual = $claves.Texto; $total += $claves.Cuenta; $tipos += 'PRIVATE_KEY' }
  }
  foreach ($regla in (Get-ReglasSecretos)) {
    if (-not (Test-PistasSecreto -Texto $actual -Pistas $regla.Pistas -IgnoraMayus $regla.IgnoraMayus)) { continue }
    $regex = Get-RegexSecreto -Regla $regla -Grande ($actual.Length -ge 500000)
    $n = $regex.Matches($actual).Count
    if ($n -eq 0) { continue }
    $actual = $regex.Replace($actual, $regla.Reemplazo)
    $total += $n
    if ($tipos -notcontains $regla.Tipo) { $tipos += $regla.Tipo }
  }
  return [pscustomobject]@{ Texto = $actual; Cuenta = $total; Tipos = @($tipos) }
}

# Los tipos de secreto que hay en el texto, sin repetir. La puerta lo usa para fallar en cerrado.
function Find-Secretos([string]$Texto) {
  return @((Protect-Secretos -Texto $Texto).Tipos)
}
