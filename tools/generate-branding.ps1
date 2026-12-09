# Regenerate native branding from the supplied source artwork (Windows).
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$projectRoot = Split-Path -Parent $PSScriptRoot
$iconSource = [System.Drawing.Image]::FromFile((Join-Path $projectRoot 'assets/branding/app_icon.jpg'))
$startupSource = [System.Drawing.Image]::FromFile((Join-Path $projectRoot 'assets/branding/startup_logo.jpg'))

function Write-BrandImage($source, [string]$relativePath, [int]$size, [double]$inset = 0, [string]$background = '#FFFFFF') {
    $outputPath = Join-Path $projectRoot $relativePath
    [IO.Directory]::CreateDirectory((Split-Path -Parent $outputPath)) | Out-Null
    $bitmap = New-Object System.Drawing.Bitmap $size, $size, ([System.Drawing.Imaging.PixelFormat]::Format24bppRgb)
    $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
    try {
        $graphics.Clear([System.Drawing.ColorTranslator]::FromHtml($background))
        $graphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
        $graphics.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
        $available = $size * (1 - 2 * $inset)
        $scale = [Math]::Min($available / $source.Width, $available / $source.Height)
        $width = [single]($source.Width * $scale)
        $height = [single]($source.Height * $scale)
        $rect = New-Object System.Drawing.RectangleF ([single](($size - $width) / 2)), ([single](($size - $height) / 2)), $width, $height
        $graphics.DrawImage($source, $rect)
        $bitmap.Save($outputPath, [System.Drawing.Imaging.ImageFormat]::Png)
    } finally {
        $graphics.Dispose()
        $bitmap.Dispose()
    }
}

try {
    foreach ($density in @(
        @{ name = 'mdpi'; scale = 1 }, @{ name = 'hdpi'; scale = 1.5 },
        @{ name = 'xhdpi'; scale = 2 }, @{ name = 'xxhdpi'; scale = 3 },
        @{ name = 'xxxhdpi'; scale = 4 }
    )) {
        Write-BrandImage $iconSource ('android/app/src/main/res/mipmap-' + $density.name + '/ic_launcher.png') ([int](48 * $density.scale)) 0 '#F7F8F2'
        Write-BrandImage $iconSource ('android/app/src/main/res/drawable-' + $density.name + '/ic_launcher_foreground.png') ([int](108 * $density.scale)) (1.0 / 6) '#F7F8F2'
        Write-BrandImage $startupSource ('android/app/src/main/res/drawable-' + $density.name + '/startup_logo.png') ([int](160 * $density.scale))
        # Android 12+ masks splash icons: fit the artwork within its safe circle.
        Write-BrandImage $startupSource ('android/app/src/main/res/drawable-' + $density.name + '/startup_logo_android12.png') ([int](288 * $density.scale)) 0.18
    }
    $catalogPath = Join-Path $projectRoot 'ios/Runner/Assets.xcassets/AppIcon.appiconset/Contents.json'
    $catalog = Get-Content -LiteralPath $catalogPath -Raw | ConvertFrom-Json
    foreach ($asset in $catalog.images) {
        $pointSize = [double]($asset.size.Split('x')[0])
        $scale = [double]($asset.scale.TrimEnd('x'))
        Write-BrandImage $iconSource ('ios/Runner/Assets.xcassets/AppIcon.appiconset/' + $asset.filename) ([int]($pointSize * $scale)) 0 '#F7F8F2'
    }
    Write-BrandImage $startupSource 'ios/Runner/Assets.xcassets/LaunchImage.imageset/LaunchImage.png' 200
    Write-BrandImage $startupSource 'ios/Runner/Assets.xcassets/LaunchImage.imageset/LaunchImage@2x.png' 400
    Write-BrandImage $startupSource 'ios/Runner/Assets.xcassets/LaunchImage.imageset/LaunchImage@3x.png' 600
    Write-Output 'Generated Android launcher and startup assets, plus iOS asset catalogs.'
} finally {
    $iconSource.Dispose()
    $startupSource.Dispose()
}
