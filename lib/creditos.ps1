# creditos.ps1 - El libro de creditos de las llamadas a Copilot: reservas, cierres y la linea final. Solo ASCII.

# Un libro nuevo. Tope es el total de la orden; TopePorLlamada, si es mayor que 0, el maximo de cada llamada.
# Abiertas guarda las reservas que aun no se cerraron. Un TopePorLlamada mayor que el tope de la orden, o entre 0 y 1 (no deja hacer ni una
# llamada), da el codigo 2 antes de gastar nada.
function New-LibroCreditos([double]$Tope, [double]$TopePorLlamada = 0) {
  if ($TopePorLlamada -gt $Tope -or ($TopePorLlamada -gt 0 -and $TopePorLlamada -lt 1)) {
    New-ErrorKit -Codigo 2 -Mensaje ('TopePorLlamada (' + (Format-Num $TopePorLlamada) + ') tiene que ser 0 o estar entre 1 y el tope de la orden (' + (Format-Num $Tope) + '). Corrigelo en config.local.psd1.')
  }
  return [pscustomobject]@{
    Tope = $Tope
    TopePorLlamada = $TopePorLlamada
    Gastado = [double]0
    Reservado = [double]0
    Llamadas = 0
    SinDato = 0
    Abiertas = (New-Object System.Collections.ArrayList)
  }
}

# El tope entero de la siguiente llamada: floor(min(TopePorLlamada si > 0, Tope - Gastado - Reservado)). Menos de 1 es 0.
function Get-CapLlamada($Libro) {
  $cap = [double]$Libro.Tope - [double]$Libro.Gastado - [double]$Libro.Reservado
  if ([double]$Libro.TopePorLlamada -gt 0 -and [double]$Libro.TopePorLlamada -lt $cap) { $cap = [double]$Libro.TopePorLlamada }
  $entero = [Math]::Floor($cap)
  if ($entero -lt 1) { return 0 }
  return [int]$entero
}

# Aparta -Cap creditos para una llamada. Devuelve la reserva, que hay que cerrar.
function Add-Reserva($Libro, [int]$Cap) {
  $reserva = [pscustomobject]@{ Cap = $Cap }
  $Libro.Reservado = [double]$Libro.Reservado + $Cap
  [void]$Libro.Abiertas.Add($reserva)
  return $reserva
}

# Cierra una reserva (sin -Reserva, la ultima abierta) con lo gastado de verdad.
# Con -Real $null, o un valor que no es un numero no negativo, la llamada cuenta su tope y suma uno a SinDato.
function Close-Reserva($Libro, $Reserva = $null, $Real = $null) {
  if ($null -eq $Reserva) {
    if ($Libro.Abiertas.Count -eq 0) { return }
    $Reserva = $Libro.Abiertas[$Libro.Abiertas.Count - 1]
  }
  if (-not $Libro.Abiertas.Contains($Reserva)) { return }
  $Libro.Abiertas.Remove($Reserva)
  $Libro.Reservado = [Math]::Max([double]0, [double]$Libro.Reservado - $Reserva.Cap)
  $Libro.Llamadas = [int]$Libro.Llamadas + 1
  if ((Test-Numero $Real) -and [double]$Real -ge 0) { $Libro.Gastado = [double]$Libro.Gastado + [double]$Real }
  else {
    $Libro.Gastado = [double]$Libro.Gastado + $Reserva.Cap
    $Libro.SinDato = [int]$Libro.SinDato + 1
  }
}

# La linea que cierra todo script que puede llamar a Copilot. Sin libro: CREDITOS: gastados 0 en 0 llamadas.
function Format-LineaCreditos($Libro) {
  if ($null -eq $Libro) { return 'CREDITOS: gastados 0 en 0 llamadas' }
  $palabra = 'llamadas'
  if ([int]$Libro.Llamadas -eq 1) { $palabra = 'llamada' }
  $linea = 'CREDITOS: gastados ' + (Format-Num $Libro.Gastado) + ' de ' + (Format-Num $Libro.Tope) + ' en ' + [string][int]$Libro.Llamadas + ' ' + $palabra
  if ([int]$Libro.SinDato -gt 0) { $linea += ' (' + [string][int]$Libro.SinDato + ' sin dato, contadas a su tope)' }
  return $linea
}

# Suelta una reserva sin contarla: la llamada no llego a lanzarse.
function Remove-Reserva($Libro, $Reserva) {
  if ($null -eq $Reserva -or -not $Libro.Abiertas.Contains($Reserva)) { return }
  $Libro.Abiertas.Remove($Reserva)
  $Libro.Reservado = [Math]::Max([double]0, [double]$Libro.Reservado - $Reserva.Cap)
}
