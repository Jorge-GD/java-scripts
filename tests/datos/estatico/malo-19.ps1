# Muestra de la regla 19: metodos y tipos que no valen en .NET Framework. No se ejecuta.
$t = 'a,b'
$x = $t.Split(',') # MALO
$r = [System.IO.Path]::GetRelativePath('a', 'a/b') # MALO
$j = [System.IO.Path]::Join('a', 'b') # MALO
$psi = New-Object System.Diagnostics.ProcessStartInfo
$psi.ArgumentList.Add('x') # MALO
$o = [System.Text.Json.JsonSerializer]::Serialize(1) # MALO
$rg = [System.Range]::All # MALO
$ix = [System.Index]::Start # MALO
$w = $psi.WriteAsync('x') # MALO
