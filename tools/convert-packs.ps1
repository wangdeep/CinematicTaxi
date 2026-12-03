# Encoding/resizing only. Background cleanup is done with the image tool.
Add-Type -AssemblyName System.Drawing
$root = Split-Path $PSScriptRoot -Parent
$sources = Get-ChildItem -Path (Join-Path $root 'Art\Zones\*-source.png'), (Join-Path $root 'Art\FX\*-source.png'), (Join-Path $root 'Art\Options\*-source.png')
foreach ($sourcePath in $sources) {
    $target = $sourcePath.FullName.Replace('-source.png', '.tga')
    if ((Test-Path -LiteralPath $target) -and (Get-Item -LiteralPath $target).LastWriteTimeUtc -ge $sourcePath.LastWriteTimeUtc) { continue }
    $source = [System.Drawing.Image]::FromFile($sourcePath.FullName)
    $width = 1024; $height = 1024
    $bitmap = New-Object System.Drawing.Bitmap($width, $height)
    $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
    $graphics.Clear([System.Drawing.Color]::Transparent)
    $graphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $graphics.DrawImage($source, 0, 0, $width, $height)
    $graphics.Dispose(); $source.Dispose()
    $rect = New-Object System.Drawing.Rectangle(0, 0, $width, $height)
    $data = $bitmap.LockBits($rect, [System.Drawing.Imaging.ImageLockMode]::ReadOnly, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $pixels = New-Object byte[] ($width * $height * 4)
    [System.Runtime.InteropServices.Marshal]::Copy($data.Scan0, $pixels, 0, $pixels.Length)
    $bitmap.UnlockBits($data); $bitmap.Dispose()
    $header = New-Object byte[] 18
    $header[2] = 2; $header[13] = 4; $header[15] = 4
    $header[16] = 32; $header[17] = 40
    $stream = [IO.File]::Create($target)
    $stream.Write($header, 0, 18); $stream.Write($pixels, 0, $pixels.Length)
    $stream.Dispose()
    Write-Output $sourcePath.BaseName
}
