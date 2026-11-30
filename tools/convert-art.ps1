# Format conversion only: preserve generated transparency in WoW-compatible TGA.
Add-Type -AssemblyName System.Drawing
$root = Split-Path $PSScriptRoot -Parent
foreach ($item in @(@('ForeverPilot', 2048, 2048), @('JourneyCasing', 2048, 1024))) {
    $name, $width, $height = $item
    $source = [System.Drawing.Image]::FromFile((Join-Path $root "Art\$name-source.png"))
    $bitmap = New-Object System.Drawing.Bitmap($width, $height)
    $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
    $graphics.Clear([System.Drawing.Color]::Transparent)
    $graphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $graphics.DrawImage($source, 0, 0, $width, $height)
    $graphics.Dispose()
    $source.Dispose()
    $rect = New-Object System.Drawing.Rectangle(0, 0, $width, $height)
    $data = $bitmap.LockBits($rect, [System.Drawing.Imaging.ImageLockMode]::ReadOnly, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $pixels = New-Object byte[] ($width * $height * 4)
    [System.Runtime.InteropServices.Marshal]::Copy($data.Scan0, $pixels, 0, $pixels.Length)
    $bitmap.UnlockBits($data)
    $bitmap.Dispose()
    $header = New-Object byte[] 18
    $header[2] = 2
    $header[12] = $width -band 255; $header[13] = $width -shr 8
    $header[14] = $height -band 255; $header[15] = $height -shr 8
    $header[16] = 32; $header[17] = 40
    $stream = [IO.File]::Create((Join-Path $root "Art\$name.tga"))
    $stream.Write($header, 0, 18)
    $stream.Write($pixels, 0, $pixels.Length)
    $stream.Dispose()
    Write-Output "Converted $name ($width x $height, BGRA with alpha)"
}
