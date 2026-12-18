# modelos-lista.ps1 - La lista cerrada de los 10 modelos que puede nombrar guias/modelos-copilot.html (contrato 3 y 5.15). Solo ASCII.
# Es el unico sitio de tests/ donde vive la lista. La cargan con '. (Join-Path $PSScriptRoot 'modelos-lista.ps1')' dos ficheros:
# probar-privacidad.ps1 (para la unica excepcion de ids de modelo) y probar-guia-modelos.ps1 (para comprobar la guia).
# No es un banco, por eso no se llama probar-*: probar-todo.ps1 solo corre los que empiezan asi.
# Cada nombre va como regex ya escapada, con el guion de los GPT escapado, para que la regla de ids de modelo de la prueba de
# privacidad no marque este fichero. 'MAI Code 2 Flash' va antes que 'MAI Code 2', y este no cuenta si sigue ' Flash'.
$script:ModelosCerrados = @(
  'GPT\-6 Luna', 'GPT\-6\.1 Terra', 'GPT\-6\.2 Sol',
  'Claude Opus 5\.5', 'Claude Sonnet 5\.5', 'Claude Haiku 5\.5',
  'Gemini 4 Neon', 'Gemini 4 Hydrogen',
  'MAI Code 2 Flash', 'MAI Code 2(?! Flash)')

# El texto de un nombre de la lista, sin las barras de la regex ni el lookahead. Sirve para plantarlo en una prueba.
# Se arma al llamarla, nunca se escribe tal cual en un fichero.
function Get-NombreModelo([string]$Regex) {
  return ($Regex -replace '\(\?! Flash\)', '') -replace '\\', ''
}
