<#
.SYNOPSIS
Arregla con Copilot un test que falla, y lo decide el test. Nunca hace commit.

.DESCRIPTION
Pasa el test con Maven. Si ya pasa, no gasta nada. Si falla, llama a Copilot con la guia de pasos medida, la tarea y la orden
de Maven que decide. Despues del intento deshace cualquier cambio en src/test, pom.xml, .mvn o el wrapper de Maven (mvnw), aunque git los
ignore, y vuelve a pasar el test original.
Para si el test pasa, si dos intentos seguidos fallan por lo mismo, si se acaban los intentos o si se acaba el tope de creditos.
Si Copilot mueve una rama o un ref, para y no lo toca. El kit no hace add, commit, stash ni checkout: el cambio queda en el
arbol de trabajo para que lo revises. Todo lo que genera (prompts, JSONL, logs y la foto del arbol) va a la carpeta de trabajo.
El modelo y el tope de creditos son obligatorios y no tienen valor por defecto: se ponen en config.local.psd1 o por parametro.

.PARAMETER Test
El test que decide: Clase, Clase#metodo o una lista separada por comas, sin espacios. Obligatorio.

.PARAMETER Tarea
Lo que quieres que haga Copilot. Por defecto: Haz que pase el test que decide sin cambiar el test. Puede llevar comillas y saltos de linea.

.PARAMETER Repo
La carpeta del repo de git. Por defecto, la carpeta actual.

.PARAMETER Modulo
El modulo de Maven donde esta el test (se pasa como -pl <modulo> -am). Por defecto, ninguno.

.PARAMETER Modelo
El id del modelo de Copilot. Por defecto, la clave Modelo de config.local.psd1. Nunca vale auto.

.PARAMETER TopeCreditos
El tope de creditos de toda la orden, entre 1 y 10000. Por defecto, la clave TopeCreditos de config.local.psd1.

.PARAMETER Intentos
Cuantas veces como mucho se llama a Copilot, de 1 a 3. Por defecto, 3.

.PARAMETER Sobrantes
No se usa: recoge lo que no es un parametro de este script para dar el codigo 2 y no el 1 de PowerShell.

.EXAMPLE
.\arreglar.ps1 -Test CalculadoraTest

.EXAMPLE
.\arreglar.ps1 -Test 'CalculadoraTest#sumaDosNumeros' -Repo C:\repos\mi-proyecto -Modelo mi-modelo -TopeCreditos 6 -Intentos 2

.NOTES
Codigos de salida:
  0  el test pasa.
  1  no pasa: se acabaron los intentos, dos intentos fallan por lo mismo o se acabo el tope de creditos.
  2  uso: falta un parametro o un ajuste, o no vale. No se ha gastado nada.
  3  entorno: falta un programa, Maven no llega a su repositorio o Copilot no tiene sesion, cuota o modelo.
  4  parada de seguridad: Copilot movio una rama o un ref, cambio .git/config o los hooks, tocaba la foto o se cambiaron los protegidos al juzgar.
  5  el test ya pasaba: no hay nada que arreglar y no se llamo a Copilot.
  9  defecto del kit: un error inesperado. El mensaje dice donde esta el log.
Al final escribe un bloque fijo (RESULTADO, Intentos, Ficheros cambiados, Notas, Carpeta) y la linea CREDITOS.
#>
[CmdletBinding()]
param(
  [string]$Test = '',
  [string]$Tarea = '',
  [string]$Repo = '',
  [string]$Modulo = '',
  [string]$Modelo = '',
  [string]$TopeCreditos = '',
  [string]$Intentos = '3',
  [Parameter(ValueFromRemainingArguments = $true)][string[]]$Sobrantes = @()
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'lib/comun.ps1')

# Lo que el bloque final necesita saber. Pendiente avisa de que Copilot esta trabajando y hay que revisar los protegidos al salir.
$script:St = @{
  Resultado = ''
  Hechos = 0
  Max = 3
  Motivo = ''
  Cambiados = @()
  Notas = (New-Object System.Collections.ArrayList)
  Carpeta = ''
  Libro = $null
  Foto = $null
  Raiz = ''
  Pendiente = $false
}

function Add-Nota([string]$Texto) {
  if (@($script:St.Notas) -notcontains $Texto) { [void]$script:St.Notas.Add($Texto) }
}

# El consejo para cada categoria de un build de Maven que no llega a juzgar el test.
function Get-ConsejoMaven([string]$Categoria) {
  if ($Categoria -eq 'certificado') { return 'Maven no se fia del certificado del repositorio: instala el certificado de la empresa en el almacen de Java y prueba otra vez.' }
  if ($Categoria -eq 'proxy') { return 'El proxy pide autenticacion: pon el proxy y sus credenciales en settings.xml de Maven.' }
  if ($Categoria -eq 'sin red') { return 'Maven no tiene red: revisa la conexion, la VPN o el proxy.' }
  if ($Categoria -eq 'no esta') { return 'Maven no encuentra una dependencia: revisa el repositorio configurado en settings.xml.' }
  if ($Categoria -eq 'tiempo') { return 'Maven tardo demasiado: sube MinutosMaven en config.local.psd1 o revisa por que se queda parado.' }
  return 'El build fallo antes de llegar al test: mira el log de Maven.'
}

# Pasa el test con Maven y lo juzga. Devuelve el resultado de Get-ResultadoMaven.
function Invoke-Juicio([string]$Raiz, [string[]]$ArgsTest, [string]$Log) {
  $ejecucion = Invoke-Maven -Repo $Raiz -Argumentos $ArgsTest -Log $Log
  return (Get-ResultadoMaven -Ejecucion $ejecucion -Repo $Raiz)
}

# Las lineas clave de un resultado de Maven. Sin ninguna, el resumen.
function Get-LineasDelFallo($Resultado, [string]$Raiz) {
  $lineas = @(Get-LineasClave -Resultado $Resultado -Repo $Raiz -Max 40)
  if ($lineas.Count -eq 0) { $lineas = @([string]$Resultado.Resumen) }
  return $lineas
}

# Ensena las lineas clave, sin secretos y como mucho -Max.
function Show-Lineas([string[]]$Lineas, [int]$Max = 12) {
  $texto = (Protect-Secretos -Texto (@($Lineas | Select-Object -First $Max) -join "`n")).Texto
  foreach ($l in @($texto -split "`n")) { Write-Info ('  ' + $l) }
  if (@($Lineas).Count -gt $Max) { Write-Info ('  ... y ' + [string](@($Lineas).Count - $Max) + ' mas en el log de Maven') }
}

# El prompt de un intento: la guia literal, la tarea, el intento anterior si lo hay y, al final, el sufijo medido.
function Get-PromptIntento([string]$Guia, [string]$TareaTexto, $Anterior, [string]$Sufijo) {
  $p = $Guia + "`n`n## La tarea`n" + $TareaTexto + "`n"
  if ($null -ne $Anterior) {
    $seccion = @('Estado: ' + $Anterior.Estado + ' - ' + $Anterior.Resumen) + @($Anterior.Lineas)
    $p += "`n## El intento anterior no basto`n" + (Protect-Secretos -Texto ($seccion -join "`n")).Texto + "`n"
    if (@($Anterior.Tocados).Count -gt 0) {
      $p += 'En el intento anterior cambiaste ' + (@($Anterior.Tocados) -join ', ') + '; se ha deshecho. No toques src/test, pom.xml ni .mvn.' + "`n"
    }
  }
  return ($p + "`n" + $Sufijo + "`n")
}

# Los ficheros que cambio el agente (los que no son protegidos), en orden ordinal.
function Get-CambiadosFoto($Comparacion) {
  $todos = [string[]]@(@($Comparacion.Nuevos) + @($Comparacion.Cambiados) + @($Comparacion.Borrados))
  [System.Array]::Sort($todos, [System.StringComparer]::Ordinal)
  return @($todos)
}

# El flujo entero. Devuelve el codigo de salida; los errores del kit salen como excepcion y los traduce el try de abajo.
function Invoke-FlujoArreglar([string]$Test, [string]$Tarea, [string]$Repo, [string]$Modulo, [string]$Modelo, [string]$TopeCreditos, [string]$Intentos, [string[]]$Sobrantes = @()) {
  $st = $script:St
  $cfg = Get-ConfigKit

  # 1. Comprobaciones previas: uso (2), entorno (3) y kit (9).
  if (@($Sobrantes).Count -gt 0) { New-ErrorKit -Codigo 2 -Mensaje ('Parametro desconocido: ' + (@($Sobrantes) -join ' ') + '. Mira los parametros con Get-Help .\arreglar.ps1.') }
  if ($Test -eq '') { New-ErrorKit -Codigo 2 -Mensaje 'Falta -Test: la clase o el metodo que decide, por ejemplo -Test CalculadoraTest.' }
  $argsTest = Get-ArgsTest -Test $Test -Modulo $Modulo
  $modeloOk = Resolve-Modelo -Valor $Modelo -Config $cfg
  $tope = Resolve-Tope -Valor $TopeCreditos -Config $cfg
  if ($Intentos -notmatch '^[1-3]\z') { New-ErrorKit -Codigo 2 -Mensaje ('-Intentos debe ser 1, 2 o 3: ' + $Intentos) }
  if ([string]$cfg.Esfuerzo -ne '') { Assert-FlagEsfuerzo ([string]$cfg.FlagEsfuerzo) }
  $st.Max = [int]$Intentos
  $st.Libro = New-LibroCreditos -Tope $tope -TopePorLlamada $cfg.TopePorLlamada
  if ($Repo -eq '') { $Repo = (Get-Location).Path }
  $raiz = Get-RaizRepo -Repo $Repo
  $st.Raiz = $raiz
  $mvnExe = Get-Mvn -Repo $raiz
  foreach ($programa in @($mvnExe, $cfg.CopilotExe)) {
    $lanzable = Get-Lanzable $programa
    if ($lanzable.Ruta -eq '') { New-ErrorKit -Codigo 3 -Mensaje $lanzable.Mensaje }
  }
  $rutaGuia = Join-Ruta $script:KitRaiz 'guias/java-arreglar.md'
  if (-not (Test-Path -LiteralPath $rutaGuia -PathType Leaf)) { New-ErrorKit -Codigo 9 -Mensaje ('Falta la guia ' + $rutaGuia + ': el kit esta incompleto.') }
  $guia = [System.IO.File]::ReadAllText($rutaGuia, (New-Object System.Text.UTF8Encoding($false)))
  $orden = [System.IO.Path]::GetFileNameWithoutExtension($mvnExe) + ' ' + ((@($argsTest) | ForEach-Object { ConvertTo-ArgWin $_ }) -join ' ')
  $sufijo = 'El test que decide es este: ' + $orden + '. Tiene que pasar. No lo cambies.'
  $tareaTexto = $Tarea
  if ($tareaTexto.Trim() -eq '') { $tareaTexto = 'Haz que pase el test que decide sin cambiar el test.' }

  $dirOrden = New-DirOrden 'arreglar'
  $st.Carpeta = $dirOrden
  Write-Info ('Arreglo del test ' + $Test + ' en ' + $raiz)
  Write-Info ('Modelo ' + $modeloOk + ', tope de ' + (Format-Num $tope) + ' creditos, como mucho ' + [string]$st.Max + ' intento(s).')

  # 2. Antes de gastar: el test tiene que fallar.
  Write-Info 'Paso 1: paso el test para ver si falla.'
  $previo = Invoke-Juicio -Raiz $raiz -ArgsTest $argsTest -Log (Join-Ruta $dirOrden 'maven-previo.log')
  if ($previo.Estado -eq 'PASA') {
    Write-Bien 'El test ya pasa: no hay nada que arreglar. No se ha llamado a Copilot.'
    $st.Resultado = 'YA_PASA'
    $st.Motivo = 'el test ya pasaba'
    return 5
  }
  if ($previo.Estado -eq 'SIN_TESTS') {
    New-ErrorKit -Codigo 2 -Mensaje ('Maven no encontro ningun test con -Test ' + $Test + '. Revisa el nombre de la clase (sin .java) y el modulo.')
  }
  if ($previo.Estado -eq 'FALLO_BUILD' -or $previo.Estado -eq 'TIEMPO') {
    $categoria = $previo.Categoria
    if ($previo.Estado -eq 'TIEMPO') { $categoria = 'tiempo' }
    $st.Resultado = 'ENTORNO'
    $st.Motivo = 'Maven no llega a juzgar el test'
    New-ErrorKit -Codigo 3 -Mensaje ('Maven no puede juzgar el test (' + $categoria + '). ' + (Get-ConsejoMaven $categoria) + ' Log: ' + (Join-Ruta $dirOrden 'maven-previo.log'))
  }
  if ($previo.Estado -eq 'NO_COMPILA') { Write-Info 'El codigo no compila: cuenta como rojo y se sigue.' }
  else { Write-Info ('El test falla: ' + $previo.Resumen) }
  Show-Lineas -Lineas (Get-LineasDelFallo -Resultado $previo -Raiz $raiz)

  # 3. La foto del arbol, antes de que trabaje el agente.
  $fuera = Get-PrefijosFueraFoto -Raiz $raiz -Carpetas @($cfg.DirTrabajo)
  $sucios = 0
  foreach ($s in @(Get-FicherosSucios -Repo $raiz)) {
    $ajeno = $false
    foreach ($f in $fuera) { if ($s.Ruta.StartsWith($f, [System.StringComparison]::Ordinal)) { $ajeno = $true } }
    if (-not $ajeno) { $sucios++ }
  }
  if ($sucios -gt 0) {
    Write-Aviso ('El arbol tiene cambios sin commit (' + [string]$sucios + ' fichero(s)). Se sigue: la lista final distingue lo que haga Copilot.')
  }
  $foto = New-Foto -Repo $raiz -Dir (Join-Ruta $dirOrden 'foto')
  $st.Foto = $foto

  # 4. Los intentos.
  $anterior = $null
  $firmaAnterior = ''
  $huellaAnterior = Get-HuellaArbol $foto.Manifiesto
  for ($i = 1; $i -le $st.Max; $i++) {
    Write-Info ''
    Write-Info ('Intento ' + [string]$i + ' de ' + [string]$st.Max + ': llamo a Copilot.')
    $prompt = Get-PromptIntento -Guia $guia -TareaTexto $tareaTexto -Anterior $anterior -Sufijo $sufijo
    $st.Pendiente = $true
    $llamada = Invoke-Copilot -Perfil 'edita' -Prompt $prompt -Repo $raiz -Libro $st.Libro -DirLlamada (Join-Ruta $dirOrden ('intento-' + [string]$i)) -Modelo $modeloOk
    if ($llamada.Estado -eq 'TOPE') {
      $st.Pendiente = $false
      $st.Resultado = 'NO_PASA'
      $st.Motivo = 'tope'
      Write-Fallo 'Se acabo el tope de creditos: no se lanza otra llamada.'
      return 1
    }
    Write-Info ('Copilot termino (' + $llamada.Estado + ') en ' + (Format-Num $llamada.Segundos) + ' s y ' + (Format-Num $llamada.Creditos) + ' credito(s).')
    if (@($llamada.Ignoradas).Count -gt 0) {
      Write-Aviso ('Opciones de CopilotArgsExtra ignoradas (no estan en la lista blanca): ' + (@($llamada.Ignoradas) -join ' '))
      Add-Nota 'opciones ignoradas'
    }
    if ($null -ne $llamada.ModeloUsado -and $llamada.ModeloUsado -ne $modeloOk) { Add-Nota 'Copilot uso otro modelo' }

    # Lo que haya tocado el agente en los ficheros protegidos se deshace, pase lo que pase. Si la foto no es la de antes, se para.
    try { $tocados = @(Restore-Protegidos -Foto $foto -Repo $raiz) }
    catch {
      if ((Get-CodigoKit $_) -eq 4) {
        $st.Pendiente = $false
        $st.Hechos = $st.Hechos + 1
        $st.Resultado = 'PARADA_SEGURIDAD'
        $st.Motivo = 'foto manipulada'
        if (-not $_.Exception.Message.StartsWith('Foto manipulada', [System.StringComparison]::Ordinal)) { $st.Motivo = 'protegido que no es un fichero normal' }
      }
      throw
    }
    if ($tocados.Count -gt 0) {
      Add-Nota 'Copilot toco tests: se deshizo'
      Write-Aviso ('Copilot cambio ficheros protegidos y se han deshecho: ' + ($tocados -join ', '))
    }
    $comparacion = Compare-Foto -Foto $foto -Repo $raiz
    $st.Pendiente = $false
    $st.Cambiados = @(Get-CambiadosFoto $comparacion)

    if ($llamada.Estado -eq 'ENTORNO') {
      $st.Resultado = 'ENTORNO'
      $st.Motivo = 'Copilot no puede trabajar (' + $llamada.Categoria + ')'
      New-ErrorKit -Codigo 3 -Mensaje ('Copilot no puede trabajar: ' + $llamada.Categoria + '. ' + $llamada.Detalle)
    }
    $st.Hechos = $st.Hechos + 1
    if ($llamada.Estado -eq 'VIOLACION') {
      $st.Resultado = 'PARADA_SEGURIDAD'
      $st.Motivo = 'Copilot movio refs'
      Write-Fallo ('Copilot movio estos refs y se para todo: ' + (@($llamada.RefsMovidas) -join ', ') + '. El kit no los toca: revisalos con git.')
      if ($llamada.IndiceCambiado) { Write-Aviso 'Tambien cambio el indice de git.' }
      return 4
    }
    if ($llamada.Estado -ne 'OK') { Write-Aviso ('Copilot no termino bien (' + $llamada.Estado + '): se juzga igual el test.') }
    if ($llamada.IndiceCambiado) { Write-Aviso 'Copilot cambio el indice de git (el kit no lo toca).' }

    # Se juzga siempre el test original, ya restaurado. Si algo lo cambia mientras se juzga, el resultado no vale.
    Write-Info 'Paso el test otra vez.'
    $st.Pendiente = $true
    $despues = Invoke-Juicio -Raiz $raiz -ArgsTest $argsTest -Log (Join-Ruta $dirOrden ('maven-' + [string]$i + '.log'))
    $cambiadosAlJuzgar = @(Get-ProtegidosTocados -Foto $foto -Repo $raiz)
    if ($cambiadosAlJuzgar.Count -gt 0) {
      $st.Resultado = 'PARADA_SEGURIDAD'
      $st.Motivo = 'protegidos cambiados durante el juicio'
      Write-Fallo ('Los ficheros protegidos cambiaron mientras se juzgaba (' + ($cambiadosAlJuzgar -join ', ') + '): el resultado no vale y se para todo.')
      try { [void](Restore-Protegidos -Foto $foto -Repo $raiz) }
      catch { Write-Aviso ('No pude restaurar los ficheros protegidos: ' + $_.Exception.Message) }
      $st.Pendiente = $false
      return 4
    }
    $st.Pendiente = $false
    if ($despues.Estado -eq 'PASA') {
      $st.Resultado = 'PASA'
      $st.Motivo = 'test pasa'
      Write-Bien 'Arreglo hecho: el test pasa. No se ha hecho commit: revisa el cambio con git diff.'
      return 0
    }
    if ($despues.Estado -eq 'FALLO_BUILD' -and @('certificado', 'proxy', 'sin red') -contains $despues.Categoria) {
      $st.Resultado = 'ENTORNO'
      $st.Motivo = 'Maven no llega a su repositorio'
      New-ErrorKit -Codigo 3 -Mensaje ('Maven no puede juzgar el test (' + $despues.Categoria + '). ' + (Get-ConsejoMaven $despues.Categoria) + ' Log: ' + (Join-Ruta $dirOrden ('maven-' + [string]$i + '.log')))
    }
    $lineas = Get-LineasDelFallo -Resultado $despues -Raiz $raiz
    Write-Info ('El test sigue rojo: ' + $despues.Resumen)
    Show-Lineas -Lineas $lineas
    $firma = Get-FirmaFallo -Lineas $lineas -Repo $raiz
    $huella = Get-HuellaArbol $comparacion.Actual
    if ($i -gt 1 -and $huella -eq $huellaAnterior -and $firma -ne $firmaAnterior) {
      Add-Nota 'el test parece inestable: el codigo no cambio entre intentos y el fallo si'
    }
    if ($i -gt 1 -and $firma -eq $firmaAnterior) {
      $st.Resultado = 'NO_PASA'
      $st.Motivo = 'misma firma'
      Write-Fallo 'Dos intentos seguidos fallan por lo mismo: se para para no gastar mas.'
      return 1
    }
    $firmaAnterior = $firma
    $huellaAnterior = $huella
    $anterior = [pscustomobject]@{ Estado = $despues.Estado; Resumen = $despues.Resumen; Lineas = @($lineas); Tocados = @($tocados) }
  }
  $st.Resultado = 'NO_PASA'
  $st.Motivo = 'intentos agotados'
  Write-Fallo 'Se acabaron los intentos y el test sigue rojo.'
  return 1
}

$codigo = 9
try {
  $devuelto = @(Invoke-FlujoArreglar -Test $Test -Tarea $Tarea -Repo $Repo -Modulo $Modulo -Modelo $Modelo -TopeCreditos $TopeCreditos -Intentos $Intentos -Sobrantes $Sobrantes)
  $codigo = [int]$devuelto[$devuelto.Count - 1]
}
catch {
  $codigo = Get-CodigoKit $_
  Write-Fallo $_.Exception.Message
  if ($codigo -eq 3 -and $script:St.Resultado -eq '') {
    $script:St.Resultado = 'ENTORNO'
    $script:St.Motivo = 'falta algo en el entorno'
  }
  if ($codigo -eq 9) {
    try {
      $carpetaLog = $script:St.Carpeta
      if ($carpetaLog -eq '') { $carpetaLog = New-DirOrden 'arreglar' }
      $rutaLog = Join-Ruta $carpetaLog 'error.log'
      Write-TextoUtf8 -Ruta $rutaLog -Texto ($_.Exception.ToString() + "`n" + $_.ScriptStackTrace + "`n")
      Write-Info ('Defecto del kit: el detalle esta en ' + $rutaLog)
    }
    catch { Write-Info 'Defecto del kit: no pude escribir el log.' }
  }
}
finally {
  # Si Copilot estaba trabajando y algo fallo, los protegidos vuelven a su sitio antes de salir.
  if ($script:St.Pendiente -and $null -ne $script:St.Foto) {
    try { [void](Restore-Protegidos -Foto $script:St.Foto -Repo $script:St.Raiz) }
    catch { Write-Aviso ('No pude restaurar los ficheros protegidos: ' + $_.Exception.Message) }
  }
}

if ($script:St.Resultado -ne '') {
  $cambiados = 'ninguno'
  if (@($script:St.Cambiados).Count -gt 0) { $cambiados = @($script:St.Cambiados) -join ', ' }
  $notas = 'ninguna'
  if ($script:St.Notas.Count -gt 0) { $notas = @($script:St.Notas) -join '; ' }
  Write-Info ''
  Write-Info ('RESULTADO: ' + $script:St.Resultado)
  Write-Info ('Intentos: ' + [string]$script:St.Hechos + ' de ' + [string]$script:St.Max + '   Motivo: ' + $script:St.Motivo)
  Write-Info ('Ficheros cambiados: ' + $cambiados)
  Write-Info ('Notas: ' + $notas)
  if ($script:St.Carpeta -ne '') { Write-Info ('Carpeta: ' + $script:St.Carpeta) }
}
Write-Info (Format-LineaCreditos $script:St.Libro)
exit $codigo
