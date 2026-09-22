$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$repoRoot = Split-Path $PSScriptRoot -Parent
$iconDirectory = Join-Path $repoRoot 'ios/Resources/Assets.xcassets/AppIcon.appiconset'
New-Item -ItemType Directory -Force $iconDirectory | Out-Null
$bitmap = [System.Drawing.Bitmap]::new(1024, 1024, [System.Drawing.Imaging.PixelFormat]::Format24bppRgb)
$graphics = [System.Drawing.Graphics]::FromImage($bitmap)
$pen = [System.Drawing.Pen]::new([System.Drawing.ColorTranslator]::FromHtml('#304332'), 35)
$pen.StartCap = [System.Drawing.Drawing2D.LineCap]::Round
$pen.EndCap = [System.Drawing.Drawing2D.LineCap]::Round
$path = [System.Drawing.Drawing2D.GraphicsPath]::new()
try {
    $graphics.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $graphics.Clear([System.Drawing.ColorTranslator]::FromHtml('#D6E9A6'))
    $path.AddArc(200, 350, 130, 130, 180, 90)
    $path.AddArc(694, 350, 130, 130, 270, 90)
    $path.AddArc(694, 674, 130, 130, 0, 90)
    $path.AddArc(200, 674, 130, 130, 90, 90)
    $path.CloseFigure()
    $graphics.DrawPath($pen, $path)
    $graphics.DrawEllipse($pen, 390, 455, 245, 245)
    $points = [System.Drawing.Point[]]@([System.Drawing.Point]::new(345,350),[System.Drawing.Point]::new(405,252),[System.Drawing.Point]::new(620,252),[System.Drawing.Point]::new(680,350))
    $graphics.DrawLines($pen, $points)
    $spark = [System.Drawing.Point[]]@([System.Drawing.Point]::new(792,155),[System.Drawing.Point]::new(812,210),[System.Drawing.Point]::new(868,230),[System.Drawing.Point]::new(812,250),[System.Drawing.Point]::new(792,305),[System.Drawing.Point]::new(772,250),[System.Drawing.Point]::new(716,230),[System.Drawing.Point]::new(772,210))
    $brush = [System.Drawing.SolidBrush]::new([System.Drawing.ColorTranslator]::FromHtml('#304332'))
    try { $graphics.FillPolygon($brush, $spark) } finally { $brush.Dispose() }
    $bitmap.Save((Join-Path $iconDirectory 'AppIcon.png'), [System.Drawing.Imaging.ImageFormat]::Png)
} finally {
    $path.Dispose()
    $pen.Dispose()
    $graphics.Dispose()
    $bitmap.Dispose()
}
