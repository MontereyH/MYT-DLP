param(
    [string]$OutputPath = (Join-Path $PSScriptRoot "..\src\MYTDLP\Assets\AppIcon.ico")
)

$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Drawing

function New-RoundedRectPath {
    param([float]$x, [float]$y, [float]$w, [float]$h, [float]$r)
    $path = New-Object System.Drawing.Drawing2D.GraphicsPath
    $d = [Math]::Max(1.0, $r * 2.0)
    $path.AddArc($x, $y, $d, $d, 180, 90)
    $path.AddArc($x + $w - $d, $y, $d, $d, 270, 90)
    $path.AddArc($x + $w - $d, $y + $h - $d, $d, $d, 0, 90)
    $path.AddArc($x, $y + $h - $d, $d, $d, 90, 90)
    $path.CloseFigure()
    return $path
}

function Render-NeoIconPngBytes {
    param([int]$size)

    $bmp = New-Object System.Drawing.Bitmap($size, $size, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
    $g.Clear([System.Drawing.Color]::Transparent)

    $s = [float]$size
    $margin = $s * 0.08
    $shadowOffset = [Math]::Max(1.5, $s * 0.06)
    $cardSize = $s - ($margin * 2.0) - $shadowOffset
    $corner = $s * 0.14
    $border = [Math]::Max(1.5, $s * 0.045)

    $blackBrush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::Black)
    $yellowBrush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, 255, 229, 0))
    $coralBrush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, 255, 82, 82))
    $whiteBrush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::White)

    # Hard offset black shadow
    $shadowPath = New-RoundedRectPath ($margin + $shadowOffset) ($margin + $shadowOffset) $cardSize $cardSize $corner
    $g.FillPath($blackBrush, $shadowPath)
    $shadowPath.Dispose()

    # Yellow background card
    $cardPath = New-RoundedRectPath $margin $margin $cardSize $cardSize $corner
    $g.FillPath($yellowBrush, $cardPath)
    $cardPen = New-Object System.Drawing.Pen([System.Drawing.Color]::Black, $border)
    $g.DrawPath($cardPen, $cardPath)
    $cardPen.Dispose()
    $cardPath.Dispose()

    # Coral inner square badge with hard shadow
    $innerSize = $cardSize * 0.56
    $cardMidX = $margin + $cardSize / 2.0
    $cardMidY = $margin + $cardSize / 2.0
    $innerX = $cardMidX - ($innerSize / 2.0) - ($s * 0.015)
    $innerY = $cardMidY - ($innerSize / 2.0) - ($s * 0.02)
    $innerShadow = [Math]::Max(1.0, $s * 0.032)
    $innerCorner = $corner * 0.45

    $innerShadowPath = New-RoundedRectPath ($innerX + $innerShadow) ($innerY + $innerShadow) $innerSize $innerSize $innerCorner
    $g.FillPath($blackBrush, $innerShadowPath)
    $innerShadowPath.Dispose()

    $innerPath = New-RoundedRectPath $innerX $innerY $innerSize $innerSize $innerCorner
    $g.FillPath($coralBrush, $innerPath)
    $innerPen = New-Object System.Drawing.Pen([System.Drawing.Color]::Black, [Math]::Max(1.0, $border * 0.8))
    $g.DrawPath($innerPen, $innerPath)
    $innerPen.Dispose()
    $innerPath.Dispose()

    # Bold download arrow inside coral square
    $cx = $innerX + $innerSize / 2.0
    $cy = $innerY + $innerSize / 2.0
    $shaftW = $innerSize * 0.22
    $shaftTop = $innerY + $innerSize * 0.18
    $shaftBottom = $cy + $innerSize * 0.04
    $headHalfW = $innerSize * 0.28
    $headTipY = $innerY + $innerSize - $innerSize * 0.18

    [System.Drawing.PointF[]]$pts = @(
        (New-Object System.Drawing.PointF(($cx - $shaftW / 2.0), $shaftTop)),
        (New-Object System.Drawing.PointF(($cx + $shaftW / 2.0), $shaftTop)),
        (New-Object System.Drawing.PointF(($cx + $shaftW / 2.0), $shaftBottom)),
        (New-Object System.Drawing.PointF(($cx + $headHalfW), $shaftBottom)),
        (New-Object System.Drawing.PointF($cx, $headTipY)),
        (New-Object System.Drawing.PointF(($cx - $headHalfW), $shaftBottom)),
        (New-Object System.Drawing.PointF(($cx - $shaftW / 2.0), $shaftBottom))
    )
    $arrowPath = New-Object System.Drawing.Drawing2D.GraphicsPath
    $arrowPath.AddPolygon($pts)
    $g.FillPath($whiteBrush, $arrowPath)
    $arrowPen = New-Object System.Drawing.Pen([System.Drawing.Color]::Black, [Math]::Max(1.0, $border * 0.65))
    $arrowPen.LineJoin = [System.Drawing.Drawing2D.LineJoin]::Miter
    $g.DrawPath($arrowPen, $arrowPath)
    $arrowPen.Dispose()
    $arrowPath.Dispose()

    $blackBrush.Dispose()
    $yellowBrush.Dispose()
    $coralBrush.Dispose()
    $whiteBrush.Dispose()
    $g.Dispose()

    $ms = New-Object System.IO.MemoryStream
    $bmp.Save($ms, [System.Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose()
    $bytes = $ms.ToArray()
    $ms.Dispose()
    return ,$bytes
}

$sizes = @(16, 32, 48, 64, 128, 256)
$frames = @()
foreach ($sz in $sizes) {
    $frames += ,@($sz, (Render-NeoIconPngBytes -size $sz))
}

$outDir = Split-Path -Parent $OutputPath
if (-not (Test-Path $outDir)) {
    New-Item -ItemType Directory -Path $outDir -Force | Out-Null
}

$fs = [System.IO.File]::Create($OutputPath)
$bw = New-Object System.IO.BinaryWriter($fs)

# ICO header: reserved=0, type=1 (ICO), count
$bw.Write([UInt16]0)
$bw.Write([UInt16]1)
$bw.Write([UInt16]$frames.Count)

$offset = 6 + (16 * $frames.Count)
foreach ($frame in $frames) {
    $sz = [int]$frame[0]
    [byte[]]$data = $frame[1]
    $dimByte = if ($sz -ge 256) { [byte]0 } else { [byte]$sz }
    $bw.Write($dimByte)        # width
    $bw.Write($dimByte)        # height
    $bw.Write([byte]0)         # color palette
    $bw.Write([byte]0)         # reserved
    $bw.Write([UInt16]1)       # color planes
    $bw.Write([UInt16]32)      # bits per pixel
    $bw.Write([UInt32]$data.Length)
    $bw.Write([UInt32]$offset)
    $offset += $data.Length
}

foreach ($frame in $frames) {
    [byte[]]$data = $frame[1]
    $bw.Write($data)
}

$bw.Flush()
$bw.Dispose()
$fs.Dispose()

Write-Output "Generated Neo-Brutalist AppIcon.ico at $OutputPath ($($frames.Count) sizes)"
