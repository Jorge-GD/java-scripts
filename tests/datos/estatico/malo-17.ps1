# Muestra de la regla 17: variables que solo hay en 6 y 7. No se ejecuta.
if ($IsWindows) { 1 } # MALO
if ($IsLinux) { 1 } # MALO
if ($IsMacOS) { 1 } # MALO
if ($IsCoreCLR) { 1 } # MALO
$PSStyle.OutputRendering = 'PlainText' # MALO
$PSNativeCommandArgumentPassing = 'Legacy' # MALO
