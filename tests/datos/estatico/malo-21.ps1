# Muestra de la regla 21: Invoke-Expression, iex y Add-Type sin -AssemblyName. No se ejecuta.
Invoke-Expression 'Get-Date' # MALO
iex 'Get-Date' # MALO
Add-Type -TypeDefinition 'public class A {}' # MALO
