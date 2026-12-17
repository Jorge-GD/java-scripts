# comun.ps1 - Carga todos los ficheros de lib/ menos este, por orden alfabetico. Lo carga cada script con
# '. (Join-Path $PSScriptRoot 'lib/comun.ps1')'. Nadie lo edita despues del paso 0: un fichero nuevo en lib/ se carga solo.
# Solo ASCII.
$script:KitRaiz = Split-Path -Parent $PSScriptRoot
# El filtro '*.ps1' de Windows casa tambien con .ps1xml (nombres cortos 8.3): se comprueba la extension exacta.
foreach ($f in (Get-ChildItem -LiteralPath $PSScriptRoot -Filter '*.ps1' | Where-Object { $_.Name -ne 'comun.ps1' -and $_.Extension -ceq '.ps1' } | Sort-Object Name)) {
  . $f.FullName
}
