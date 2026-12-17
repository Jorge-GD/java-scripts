# Variantes de las construcciones prohibidas (EST-09). No se ejecuta. Cada linea acaba en '# MALO <regla>'.
$m = "valor: $($x ?? 'nada')" # MALO 3
$m = "$($y ??= 1)" # MALO 3
$m = "anidado $("dentro $($z ?? 1)")" # MALO 3
$m = "largo: $(${x}?.Length)" # MALO 4
$m = "indice: $(${x}?[0])" # MALO 4
saps -FilePath 'notepad' # MALO 23
start 'notepad' # MALO 23
Microsoft.PowerShell.Management\Start-Process 'notepad' # MALO 23
[System.Diagnostics.Process]::Start('git', 'status') # MALO 23
[Diagnostics.Process]::Start('git') # MALO 23
Microsoft.PowerShell.Utility\Invoke-Expression 'x' # MALO 21
iex 'x' # MALO 21
curl 'https://example.invalid' # MALO 22
wget 'https://example.invalid' # MALO 22
iwr 'https://example.invalid' # MALO 22
irm 'https://example.invalid' # MALO 22
Microsoft.PowerShell.Utility\Invoke-WebRequest 'https://example.invalid' # MALO 22
$c = [Net.Http.HttpClient]::new() # MALO 22
$w = [Net.WebClient]::new() # MALO 22
$w = New-Object Net.WebClient # MALO 22
1..3 | measure -AllStats # MALO 16
'a' | sls -Raw 'a' # MALO 16
$t = [Text.Json.JsonDocument]::Parse('{}') # MALO 19
$r = [Range]::new(0, 1) # MALO 19
$i = [Index]::new(0) # MALO 19
if ($global:IsWindows) { 'w' } # MALO 17
if ($script:IsLinux) { 'l' } # MALO 17
$r = Join-Path -Path 'a' -ChildPath 'b' 'c' # MALO 11
$r = Join-Path 'a' -ChildPath 'b' 'c' # MALO 11
$r = Join-Path -Path 'a' 'b' 'c' # MALO 11
$r = Join-Path 'a' 'b' 'c' -ErrorAction Stop # MALO 11
$f = [System.IO.Path]::GetTempFileName() # MALO 26
$t = $env:TEMP # MALO 26
$t = $env:TMP # MALO 26
$t = "$env:TEMP\x" # MALO 26
