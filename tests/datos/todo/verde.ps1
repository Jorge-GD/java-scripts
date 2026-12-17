# Banco de prueba para TOD-01 y TOD-02: dos casos en verde. Solo ASCII.
param([string]$Dir = '', [string]$Solo = '', [switch]$Conservar)
. (Join-Path $PSScriptRoot 'comun-pruebas.ps1')
$casos = [ordered]@{
  'AAA-01 uno en verde' = { Igual 'uno' 1 1 }
  'AAA-02 dos en verde' = { Igual 'dos' 2 2 }
}
Invoke-Banco $casos
