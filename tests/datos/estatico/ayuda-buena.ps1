<#
.SYNOPSIS
Hace algo de ejemplo.

.DESCRIPTION
Un script de muestra con la ayuda completa.

.PARAMETER Uno
El primer parametro.

.PARAMETER Dos
El segundo parametro.

.EXAMPLE
./ayuda-buena.ps1 -Uno a

.NOTES
Codigos de salida: 0 hecho; 1 negativo; 2 uso; 3 entorno; 9 defecto del kit.
#>
param([string]$Uno = '', [int]$Dos = 0)
Write-Host 'x'
