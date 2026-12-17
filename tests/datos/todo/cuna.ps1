# Banco de prueba para TOD-03: llamar por nombre a copilot, gh o mvn llega a la cuna (salida 97). Solo ASCII.
param([string]$Dir = '', [string]$Solo = '', [switch]$Conservar)
. (Join-Path $PSScriptRoot 'comun-pruebas.ps1')
$casos = [ordered]@{
  'CUN-01 copilot, gh y mvn por nombre dan la cuna' = {
    foreach ($programa in @('copilot', 'gh', 'mvn')) {
      $r = Invoke-Proceso -Exe $programa -Argumentos @('--version') -Dir '' -Segundos 30
      Igual ($programa + ': codigo') 97 $r.Codigo
      Comprueba ($programa + ': dice FALSO NO CONFIGURADO') ($r.Texto -match 'FALSO NO CONFIGURADO') $r.Texto
    }
  }
}
Invoke-Banco $casos
