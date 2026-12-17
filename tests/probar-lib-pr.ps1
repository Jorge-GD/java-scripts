# probar-lib-pr.ps1 - Pruebas de lib/jacoco.ps1, lib/pom.ps1 y lib/veredicto.ps1 (contrato 5.8). Solo ASCII.
param([string]$Dir = '', [string]$Solo = '', [switch]$Conservar)
. (Join-Path $PSScriptRoot 'comun-pruebas.ps1')

# ============================== AYUDAS DE ESTE BANCO ==============================
# Un jacoco.csv de un modulo, con las columnas de JaCoCo y una sola fila.
function Escribe-Csv([string]$Repo, [string]$Modulo, [int]$LineaPerdida, [int]$LineaCubierta, [int]$RamaPerdida, [int]$RamaCubierta) {
  $rel = 'target/site/jacoco/jacoco.csv'
  if ($Modulo -ne '') { $rel = $Modulo + '/' + $rel }
  Escribe $Repo $rel ("GROUP,PACKAGE,CLASS,INSTRUCTION_MISSED,INSTRUCTION_COVERED,BRANCH_MISSED,BRANCH_COVERED,LINE_MISSED,LINE_COVERED`nprueba,com.ejemplo,Clase,0,9,$RamaPerdida,$RamaCubierta,$LineaPerdida,$LineaCubierta`n")
  return (Join-Ruta $Repo $rel)
}

function Pon-Hora([string]$Ruta, [DateTime]$Hora) { [System.IO.File]::SetLastWriteTimeUtc($Ruta, $Hora.ToUniversalTime()) }

$casos = [ordered]@{
  'JAC-01 suma de dos modulos: porcentajes exactos con 1 decimal' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-Juguete $esc
    $fuente = Join-Ruta $repo 'src/main/java/com/ejemplo/Calculadora.java'
    Pon-Hora $fuente ([DateTime]::UtcNow.AddHours(-2))
    [void](Escribe-Csv $repo 'mod-a' 1 9 2 2)
    [void](Escribe-Csv $repo 'mod-b' 4 6 3 3)
    $j = Read-Jacoco -Repo $repo
    Comprueba 'presente' $j.Presente
    Comprueba 'no es viejo' (-not $j.Viejo)
    Igual 'lineas cubiertas' 15 $j.LineasCubiertas
    Igual 'lineas perdidas' 5 $j.LineasPerdidas
    Igual 'ramas cubiertas' 5 $j.RamasCubiertas
    Igual 'ramas perdidas' 5 $j.RamasPerdidas
    Igual 'porcentaje de lineas' '75.0' ([Math]::Round($j.PorcLineas, 1).ToString('0.0', [System.Globalization.CultureInfo]::InvariantCulture))
    Igual 'porcentaje de ramas' '50.0' ([Math]::Round($j.PorcRamas, 1).ToString('0.0', [System.Globalization.CultureInfo]::InvariantCulture))
    $sin = Nuevo-Juguete $esc 'repo2'
    $v = Read-Jacoco -Repo $sin
    Comprueba 'sin informe no esta presente' (-not $v.Presente)
    Comprueba 'sin informe tampoco es viejo' (-not $v.Viejo)
  }

  'JAC-02 un CSV mas viejo que src/main: Viejo; sin columnas: se salta' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-Juguete $esc
    $fuente = Join-Ruta $repo 'src/main/java/com/ejemplo/Calculadora.java'
    $csv = Escribe-Csv $repo '' 1 9 0 0
    Pon-Hora $csv ([DateTime]::UtcNow.AddHours(-3))
    Pon-Hora $fuente ([DateTime]::UtcNow.AddHours(-1))
    $j = Read-Jacoco -Repo $repo
    Comprueba 'presente' $j.Presente
    Comprueba 'viejo' $j.Viejo
    # Un modulo nuevo con un CSV al dia no tapa al viejo: manda el mas antiguo.
    $nuevo = Escribe-Csv $repo 'mod-b' 0 5 0 0
    Pon-Hora $nuevo ([DateTime]::UtcNow)
    Comprueba 'el mas antiguo manda' (Read-Jacoco -Repo $repo).Viejo
    # Un CSV sin las columnas de lineas y ramas se salta: si es el unico, no hay informe.
    $otro = Nuevo-Juguete $esc 'repo3'
    Escribe $otro 'target/site/jacoco/jacoco.csv' "GROUP,PACKAGE,CLASS,INSTRUCTION_MISSED,INSTRUCTION_COVERED`nprueba,com.ejemplo,Clase,0,9`n"
    Comprueba 'un CSV sin columnas se salta' (-not (Read-Jacoco -Repo $otro).Presente)
    $mezcla = Nuevo-Juguete $esc 'repo4'
    Pon-Hora (Join-Ruta $mezcla 'src/main/java/com/ejemplo/Calculadora.java') ([DateTime]::UtcNow.AddHours(-2))
    Escribe $mezcla 'a/target/site/jacoco/jacoco.csv' "GROUP,PACKAGE,CLASS,INSTRUCTION_MISSED`nprueba,com.ejemplo,Clase,0`n"
    [void](Escribe-Csv $mezcla 'b' 2 8 1 3)
    $m = Read-Jacoco -Repo $mezcla
    Comprueba 'con uno bueno y uno sin columnas, cuenta el bueno' ($m.Presente -and $m.LineasCubiertas -eq 8 -and $m.LineasPerdidas -eq 2) "$($m.LineasCubiertas)/$($m.LineasPerdidas)"
  }

  'POM-01 comparar versiones: 2.7.18 >= 2.7.0, 10.0 > 9.9, 3.1.0-SNAPSHOT = 3.1.0' = {
    Igual '2.7.18 contra 2.7.0' 1 (Compare-Version '2.7.18' '2.7.0')
    Igual '2.7.0 contra 2.7.18' -1 (Compare-Version '2.7.0' '2.7.18')
    Igual '10.0 contra 9.9' 1 (Compare-Version '10.0' '9.9')
    Igual '3.1.0-SNAPSHOT contra 3.1.0' 0 (Compare-Version '3.1.0-SNAPSHOT' '3.1.0')
    Igual '2.7.18.RELEASE contra 2.7.18' 0 (Compare-Version '2.7.18.RELEASE' '2.7.18')
    Igual '3.1 contra 3.1.0' 0 (Compare-Version '3.1' '3.1.0')
    Igual '3.1.1 contra 3.1' 1 (Compare-Version '3.1.1' '3.1')
    Igual '2.9.9 contra 3.0.0' -1 (Compare-Version '2.9.9' '3.0.0')
    Igual '1.0.0-RC1 contra 1.0.1' -1 (Compare-Version '1.0.0-RC1' '1.0.1')
  }

  'POM-02 sin parent o sin version: $null; con parent saca artifactId, version y linea' = {
    $pom = "<project>`n  <modelVersion>4.0.0</modelVersion>`n  <!-- <parent><artifactId>comentado</artifactId><version>1.0</version></parent> -->`n  <parent>`n    <groupId>org.ejemplo</groupId>`n    <artifactId>padre-prueba</artifactId>`n    <version>2.7.18</version>`n    <relativePath/>`n  </parent>`n  <artifactId>hijo</artifactId>`n  <version>9.9.9</version>`n</project>`n"
    $p = Get-ParentPom -Texto $pom
    Igual 'artifactId del parent' 'padre-prueba' $p.ArtifactId
    Igual 'version del parent' '2.7.18' $p.Version
    Igual 'linea de la version' 7 $p.LineaVersion
    Comprueba 'sin <parent>: $null' ($null -eq (Get-ParentPom -Texto "<project>`n  <artifactId>x</artifactId>`n  <version>1</version>`n</project>`n"))
    Comprueba 'un parent solo en un comentario: $null' ($null -eq (Get-ParentPom -Texto "<project>`n<!-- <parent><artifactId>a</artifactId><version>1</version></parent> -->`n</project>`n"))
    Comprueba 'un parent sin <version>: $null' ($null -eq (Get-ParentPom -Texto "<project>`n  <parent>`n    <artifactId>padre-prueba</artifactId>`n  </parent>`n  <version>3</version>`n</project>`n"))
    Comprueba 'un texto vacio: $null' ($null -eq (Get-ParentPom -Texto ''))
  }

  'VER-01 guardar y leer el veredicto; en otro repo da $null' = {
    $esc = Nuevo-Escenario
    $repo = Nuevo-Juguete $esc
    $otro = Nuevo-Juguete $esc 'repo2'
    Comprueba 'antes de guardar, $null' ($null -eq (Get-Veredicto -Repo $repo))
    $huella = ('ab' * 32)
    Save-Veredicto -Repo $repo -Huella $huella -Estado 'BIEN' -Resumen "build verde`nsobre este arbol"
    $v = Get-Veredicto -Repo $repo
    Comprueba 'se lee' ($null -ne $v)
    Igual 'huella' $huella $v.Huella
    Igual 'estado' 'BIEN' $v.Estado
    Igual 'el resumen se queda en una linea' 'build verde sobre este arbol' $v.Resumen
    Comprueba 'la fecha es ISO en UTC' ($v.Fecha -match '^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(\.\d+)?Z$') $v.Fecha
    $fichero = Join-Path (Get-DirRepoTrabajo -Repo $repo) 'veredicto.txt'
    Comprueba 'el fichero es veredicto.txt en la carpeta del repo' (Test-Path -LiteralPath $fichero)
    $lineas = @([System.IO.File]::ReadAllLines($fichero) | Where-Object { $_ })
    Igual 'cuatro lineas clave=valor' 4 $lineas.Count
    $claves = (@($lineas | ForEach-Object { ($_ -split '=')[0] }) -join ',')
    Igual 'con las claves del contrato' 'huella,estado,fecha,resumen' $claves
    Comprueba 'en otro repo da $null' ($null -eq (Get-Veredicto -Repo $otro))
    Save-Veredicto -Repo $repo -Huella ('cd' * 32) -Estado 'MAL' -Resumen 'FALLA'
    Igual 'guardar otra vez pisa' 'MAL' (Get-Veredicto -Repo $repo).Estado
  }
}

Invoke-Banco $casos
