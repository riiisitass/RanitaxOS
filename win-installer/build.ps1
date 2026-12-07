[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$outDir = Join-Path $root 'out'
$tmpDir = Join-Path $outDir 'win-installer'
New-Item -ItemType Directory -Force $tmpDir | Out-Null

$csc = 'C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe'
$wpf = 'C:\Windows\Microsoft.NET\Framework64\v4.0.30319\WPF'
if (-not (Test-Path $csc)) { throw "No se encontró csc.exe en $csc" }
if (-not (Test-Path (Join-Path $wpf 'PresentationFramework.dll'))) { throw "No se encontraron librerías WPF en $wpf" }

$logoCandidates = @(
    (Join-Path $PSScriptRoot 'assets\installer-logo.png'),
    (Join-Path $root 'pkgs\ranitax-sddm-theme\root\usr\share\sddm\themes\ranitax\avatar.png'),
    (Join-Path $root 'out\art\ranitax-logo.png'),
    (Join-Path $root 'art\src\ranita\ranita.png')
)
$logoPng = $logoCandidates | Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $logoPng) { throw "No se encontró ninguna imagen PNG del logo de RanitaxOS." }

$icoPath = Join-Path $tmpDir 'ranitax.ico'
$resLogo = Join-Path $tmpDir 'ranitax-logo.png'
Copy-Item -Force $logoPng $resLogo

Add-Type -AssemblyName System.Drawing
$srcImg = [System.Drawing.Image]::FromFile($logoPng)
try {
    $sizes = @(256, 64, 48, 32, 16)
    $entries = New-Object System.Collections.Generic.List[object]
    $ia = New-Object System.Drawing.Imaging.ImageAttributes
    $ia.SetWrapMode([System.Drawing.Drawing2D.WrapMode]::TileFlipXY)
    try {
        foreach ($sz in $sizes) {
            $bmp = New-Object System.Drawing.Bitmap($sz, $sz)
            try {
                $g = [System.Drawing.Graphics]::FromImage($bmp)
                $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
                $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
                $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
                $g.CompositingQuality = [System.Drawing.Drawing2D.CompositingQuality]::HighQuality
                $g.Clear([System.Drawing.Color]::Transparent)
                $dest = New-Object System.Drawing.Rectangle(0, 0, $sz, $sz)
                $g.DrawImage($srcImg, $dest, 0, 0, $srcImg.Width, $srcImg.Height, [System.Drawing.GraphicsUnit]::Pixel, $ia)
                $g.Dispose()

                $ms = New-Object System.IO.MemoryStream
                $bmp.Save($ms, [System.Drawing.Imaging.ImageFormat]::Png)
                $entries.Add(@{ Size = $sz; Bytes = $ms.ToArray() }) | Out-Null
                $ms.Dispose()
            }
            finally {
                $bmp.Dispose()
            }
        }
    }
    finally {
        $ia.Dispose()
    }

    # ICO header + multi-resolution PNG entries (256, 64, 48, 32, 16)
    $fs = [System.IO.File]::Create($icoPath)
    $bw = New-Object System.IO.BinaryWriter($fs)
    try {
        $bw.Write([uint16]0)                 # reserved
        $bw.Write([uint16]1)                 # type = icon
        $bw.Write([uint16]$entries.Count)    # image count

        $offset = 6 + (16 * $entries.Count)
        foreach ($e in $entries) {
            $dimByte = if ($e.Size -ge 256) { [byte]0 } else { [byte]$e.Size }
            $bw.Write($dimByte)              # width
            $bw.Write($dimByte)              # height
            $bw.Write([byte]0)               # color count
            $bw.Write([byte]0)               # reserved
            $bw.Write([uint16]1)             # planes
            $bw.Write([uint16]32)            # bpp
            $bw.Write([uint32]$e.Bytes.Length)
            $bw.Write([uint32]$offset)
            $offset += $e.Bytes.Length
        }
        foreach ($e in $entries) {
            $bw.Write($e.Bytes)
        }
    }
    finally {
        $bw.Dispose()
        $fs.Dispose()
    }
}
finally {
    $srcImg.Dispose()
}

$exeOut = Join-Path $outDir 'Instalar-RanitaxOS.exe'
$sources = Get-ChildItem (Join-Path $PSScriptRoot 'src\*.cs') | ForEach-Object { $_.FullName }

$args = @(
    '/nologo',
    '/target:winexe',
    '/optimize+',
    '/platform:x64',
    "/out:$exeOut",
    "/win32icon:$icoPath",
    "/win32manifest:$(Join-Path $PSScriptRoot 'app.manifest')",
    "/resource:$resLogo,ranitax-logo.png",
    '/reference:System.dll',
    '/reference:System.Core.dll',
    '/reference:System.Xaml.dll',
    "/reference:$(Join-Path $wpf 'WindowsBase.dll')",
    "/reference:$(Join-Path $wpf 'PresentationCore.dll')",
    "/reference:$(Join-Path $wpf 'PresentationFramework.dll')"
) + $sources

& $csc @args
if ($LASTEXITCODE -ne 0) { throw "Falló csc.exe con código $LASTEXITCODE" }

$fi = Get-Item $exeOut
Write-Host ("Compilado correctamente: {0} ({1:0.0} KB)" -f $fi.FullName, ($fi.Length / 1KB))
