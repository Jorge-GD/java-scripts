# Muestra de la regla 5: bloque clean. No se ejecuta.
function Limpia {
  process { 1 }
  clean { 2 } # MALO
}
