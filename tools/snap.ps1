# Takes a picture of a screen rectangle and saves it as PNG. Used by screenshot_test.ahk on the test branch.
param([int]$x, [int]$y, [int]$w, [int]$h, [string]$out)
Add-Type -AssemblyName System.Drawing
$b = New-Object System.Drawing.Bitmap $w, $h
$g = [System.Drawing.Graphics]::FromImage($b)
$g.CopyFromScreen($x, $y, 0, 0, $b.Size)
$b.Save($out, [System.Drawing.Imaging.ImageFormat]::Png)
$g.Dispose()
$b.Dispose()
