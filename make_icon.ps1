Add-Type -AssemblyName System.Drawing

$size = 1024
$srcPath = 'C:\butce_app\assets\icon\indir.jpeg'

# JPEG'i oku
$src = New-Object System.Drawing.Bitmap($srcPath)
$srcWidth = $src.Width
$srcHeight = $src.Height

# Merkezden ~%11 yakınlaştır: dıştaki koyu boşluğu kırp, köşe çerçevesi tam otursun
$cropRatio = 0.885
$cropW = [int]($srcWidth * $cropRatio)
$cropH = [int]($srcHeight * $cropRatio)
$offX = [int](($srcWidth - $cropW) / 2)
$offY = [int](($srcHeight - $cropH) / 2)
$srcRect = New-Object System.Drawing.Rectangle($offX, $offY, $cropW, $cropH)
$dstRect = New-Object System.Drawing.Rectangle(0, 0, $size, $size)

function Save-Cropped([string]$path) {
  $bmp = New-Object System.Drawing.Bitmap($size, $size, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
  $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
  $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
  $g.DrawImage($src, $dstRect, $srcRect, [System.Drawing.GraphicsUnit]::Pixel)
  $g.Dispose()
  $bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
  $bmp.Dispose()
}

Save-Cropped 'C:\butce_app\assets\icon\app_icon.png'
Save-Cropped 'C:\butce_app\assets\icon\app_icon_bg.png'

# Adaptive foreground: tamamen şeffaf (görsel zaten arka plan katmanında)
$fg = New-Object System.Drawing.Bitmap($size, $size, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$fg.Save('C:\butce_app\assets\icon\app_icon_fg.png', [System.Drawing.Imaging.ImageFormat]::Png)
$fg.Dispose()

$src.Dispose()
Write-Output 'Icons generated from indir.jpeg: app_icon.png + app_icon_bg.png + app_icon_fg.png'
