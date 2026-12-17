<#
.SYNOPSIS
Corre todos los bancos tests/probar-*.ps1 del kit, uno detras de otro, y suma sus resultados.

.DESCRIPTION
Antes de empezar crea una carpeta de cunas con copilot, gh y mvn, y la pone la primera en el PATH. Cada cuna escribe
FALSO NO CONFIGURADO y sale con 97: si una prueba llama a uno de esos programas por nombre, no llega al real.
Cada banco corre en otro proceso, con la misma PowerShell, con un tope de 600 s. Escribe una linea por banco, los casos
que fallan y, al final, la linea PRUEBAS.

.PARAMETER Dir
Carpeta de las pruebas. Por defecto, <kit>/.trabajo/pruebas/<fecha>-<pid>. Nunca va a la carpeta temporal del sistema.
Si ya existe, se crea dentro una subcarpeta pruebas-<fecha>-<pid> y solo esa se borra al terminar.

.PARAMETER Solo
Solo corren los casos cuyo nombre lleva este texto (por ejemplo un ID: SUR-02).

.PARAMETER Conservar
Deja la carpeta de las pruebas al terminar. Si no, se borra.

.EXAMPLE
pwsh -NoProfile -File tests/probar-todo.ps1

.EXAMPLE
pwsh -NoProfile -File tests/probar-todo.ps1 -Solo MVN-01 -Conservar

.NOTES
Codigos de salida: 0 si se corrio algun caso y ninguno esta mal; 1 si alguno falla, si un banco sale con un codigo distinto de 0
o si no se corrio ningun caso (por ejemplo, un -Solo que no coincide con nada).
Solo cuenta la ultima linea de cada banco que empieza por RESUMEN. Si -Dir ya existe, las pruebas van a una subcarpeta nueva
dentro y solo esa se borra.
#>
param([string]$Dir = '', [string]$Solo = '', [switch]$Conservar)
$ErrorActionPreference = 'Stop'
. (Join-Path (Join-Path (Split-Path -Parent $PSScriptRoot) 'lib') 'comun.ps1')

$topeBanco = 600
# La carpeta de la tanda: si -Dir ya existe, una subcarpeta nueva dentro. Al acabar solo se borra esa carpeta, nunca lo que ya habia.
$Dir = New-DirPruebas $Dir

# Las cunas: copilot, gh y mvn, que no hacen nada y salen con 97.
$dirCunas = Join-Path $Dir 'cunas'
[void](New-Item -ItemType Directory -Path $dirCunas -Force)
foreach ($nombre in @('copilot', 'gh', 'mvn')) {
  if (Test-EsWindows) {
    Write-TextoUtf8 -Ruta (Join-Path $dirCunas ($nombre + '.cmd')) -Texto ("@echo off`r`necho FALSO NO CONFIGURADO`r`nexit /b 97`r`n")
  }
  else {
    $ruta = Join-Path $dirCunas $nombre
    Write-TextoUtf8 -Ruta $ruta -Texto ("#!/bin/sh`necho 'FALSO NO CONFIGURADO'`nexit 97`n")
    [void](Invoke-Proceso -Exe 'chmod' -Argumentos @('+x', $ruta) -Dir '' -Segundos 30)
  }
}
$env:PATH = $dirCunas + [System.IO.Path]::PathSeparator + $env:PATH

$bancos = @(Get-ChildItem -LiteralPath $PSScriptRoot -Filter 'probar-*.ps1' | Where-Object { $_.Name -ne 'probar-todo.ps1' -and $_.Extension -ceq '.ps1' } | Sort-Object Name)
$bien = 0
$mal = 0
$omitidas = 0
$fallas = @()
Write-Host ('Pruebas en: ' + $Dir)
foreach ($banco in $bancos) {
  $nombre = [System.IO.Path]::GetFileNameWithoutExtension($banco.Name)
  $argumentos = @('-Dir', (Join-Path $Dir $nombre))
  if ($Solo) { $argumentos += @('-Solo', $Solo) }
  if ($Conservar) { $argumentos += '-Conservar' }
  $r = Invoke-Proceso -Exe $banco.FullName -Argumentos $argumentos -Dir '' -Segundos $topeBanco -Log (Join-Path $Dir ($nombre + '.log'))
  # Solo vale la ULTIMA linea que EMPIEZA por 'RESUMEN ': un RESUMEN en el detalle de un fallo (con sangria) o en mitad de una linea no cuenta.
  $lineaResumen = ''
  foreach ($l in @($r.Texto -split "`r?`n")) { if ($l.StartsWith('RESUMEN ', [System.StringComparison]::Ordinal)) { $lineaResumen = $l } }
  $resumen = [regex]::Match($lineaResumen, '^RESUMEN \S+: (\d+) bien, (\d+) mal, (\d+) omitidas\s*$')
  if ($r.Agotado -or -not $resumen.Success) {
    $mal++
    $motivo = 'no dio RESUMEN (codigo ' + $r.Codigo + ')'
    if ($r.Agotado) { $motivo = 'no termino en ' + $topeBanco + ' s' }
    Write-Host ($banco.Name + ': ' + $motivo)
    $fallas += ('FALLA ' + $banco.Name + ': ' + $motivo)
    foreach ($l in @(($r.Texto -split "`r?`n") | Select-Object -Last 8)) { $fallas += ('        ' + $l) }
    continue
  }
  $b = [int]$resumen.Groups[1].Value
  $m = [int]$resumen.Groups[2].Value
  $o = [int]$resumen.Groups[3].Value
  if ($r.Codigo -ne 0 -and $m -eq 0) {
    # Un banco que sale con un codigo distinto de 0 no esta en verde, diga lo que diga su RESUMEN.
    $m = 1
    $fallas += ('FALLA ' + $banco.Name + ': salio con el codigo ' + $r.Codigo + ' aunque su RESUMEN dice 0 mal')
    foreach ($l in @(($r.Texto -split "`r?`n") | Select-Object -Last 8)) { $fallas += ('        ' + $l) }
  }
  $bien += $b
  $mal += $m
  $omitidas += $o
  Write-Host ($banco.Name + ': ' + $b + ' bien, ' + $m + ' mal, ' + $o + ' omitidas (' + [int]$r.Segundos + ' s)')
  $dentro = $false
  foreach ($l in @($r.Texto -split "`r?`n")) {
    if ($l.StartsWith('FALLA ')) { $dentro = $true; $fallas += $l }
    elseif ($dentro -and $l.StartsWith('        ')) { $fallas += $l }
    else { $dentro = $false }
  }
}
foreach ($l in $fallas) { Write-Host $l }

if (-not $Conservar) {
  try { Remove-Item -LiteralPath $Dir -Recurse -Force } catch { $null = $_ }
}
$sinCasos = (($bien + $mal + $omitidas) -eq 0)
if ($sinCasos -and $Solo) { Write-Host ('Ningun caso coincide con -Solo ' + $Solo + ': no se corrio nada. Eso no cuenta como verde.') }
elseif ($sinCasos) { Write-Host 'No se corrio ningun caso: no hay bancos en tests/. Eso no cuenta como verde.' }
Write-Host ('PRUEBAS: ' + $bien + ' bien, ' + $mal + ' mal, ' + $omitidas + ' omitidas (PowerShell ' + $PSVersionTable.PSVersion.ToString() + ' ' + $PSVersionTable.PSEdition + ')')
if ($mal -gt 0 -or $sinCasos) { exit 1 }
exit 0
