# Banco de prueba para TOD-02: un caso en verde y uno en rojo a posta. Solo ASCII.
param([string]$Dir = '', [string]$Solo = '', [switch]$Conservar)
. (Join-Path $PSScriptRoot 'comun-pruebas.ps1')
$casos = [ordered]@{
  'ROJ-01 este pasa' = { Igual 'uno' 1 1 }
  'ROJ-02 este falla a posta' = { Igual 'dos' 2 3 }
}
Invoke-Banco $casos
