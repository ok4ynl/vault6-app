Add-Type -AssemblyName System.Drawing

$size = 1024

function New-RoundedRect([float]$x, [float]$y, [float]$w, [float]$h, [float]$r) {
  $p = New-Object System.Drawing.Drawing2D.GraphicsPath
  $d = $r * 2
  $p.AddArc($x, $y, $d, $d, 180, 90)
  $p.AddArc($x + $w - $d, $y, $d, $d, 270, 90)
  $p.AddArc($x + $w - $d, $y + $h - $d, $d, $d, 0, 90)
  $p.AddArc($x, $y + $h - $d, $d, $d, 90, 90)
  $p.CloseFigure()
  return $p
}

function New-EllipsePath([float]$x, [float]$y, [float]$w, [float]$h) {
  $p = New-Object System.Drawing.Drawing2D.GraphicsPath
  $p.AddEllipse((New-Object System.Drawing.RectangleF($x, $y, $w, $h)))
  return $p
}

function Color([int]$a, [int]$r, [int]$g, [int]$b) {
  return [System.Drawing.Color]::FromArgb($a, $r, $g, $b)
}

# Arka plan katmanı: radyal lacivert zemin + cam parlaması + vinyet +
# 3D bevel + sol üst buz beyazı ve sağ alt zümrüt/altın rim light.
function Draw-Backdrop($g) {
  # 1) Radyal gece laciverti zemin
  $bgPath = New-Object System.Drawing.Drawing2D.GraphicsPath
  $bgPath.AddRectangle((New-Object System.Drawing.Rectangle(0, 0, $size, $size)))
  $bgBrush = New-Object System.Drawing.Drawing2D.PathGradientBrush($bgPath)
  $bgBrush.CenterPoint = New-Object System.Drawing.PointF(512, 430)
  $bgBrush.CenterColor = (Color 255 10 15 30)
  $bgBrush.SurroundColors = @((Color 255 4 7 13))
  $g.FillPath($bgBrush, $bgPath)
  $bgBrush.Dispose()

  # 2) Üst cam parlaması
  $glassTop = New-Object System.Drawing.Drawing2D.LinearGradientBrush((New-Object System.Drawing.Rectangle(0, 0, $size, 460)), (Color 34 255 255 255), (Color 0 255 255 255), 90)
  $g.FillRectangle($glassTop, 0, 0, $size, 460)
  $glassTop.Dispose()
  $glowPath = New-EllipsePath 112 -240 800 560
  $glowBrush = New-Object System.Drawing.Drawing2D.PathGradientBrush($glowPath)
  $glowBrush.CenterPoint = New-Object System.Drawing.PointF(512, 60)
  $glowBrush.CenterColor = (Color 30 255 255 255)
  $glowBrush.SurroundColors = @((Color 0 255 255 255))
  $g.FillPath($glowBrush, $glowPath)
  $glowBrush.Dispose(); $glowPath.Dispose()

  # 3) Vinyet (kenar karartma)
  $vigPath = New-RoundedRect 6 6 1012 1012 190
  $vigBrush = New-Object System.Drawing.Drawing2D.PathGradientBrush($vigPath)
  $vigBrush.CenterPoint = New-Object System.Drawing.PointF(512, 512)
  $vigBrush.CenterColor = (Color 0 0 0 0)
  $vigBrush.SurroundColors = @((Color 150 0 0 0))
  $g.FillPath($vigBrush, $vigPath)
  $vigBrush.Dispose()

  # 4) 3D buton bevel — dış koyu hat + iç açık hat
  $bevelOuter = New-RoundedRect 8 8 1008 1008 185
  $bevelPen = New-Object System.Drawing.Pen((Color 190 0 0 0), 9)
  $g.DrawPath($bevelPen, $bevelOuter)
  $bevelPen.Dispose()
  $bevelInner = New-RoundedRect 20 20 984 984 176
  $bevelPen2 = New-Object System.Drawing.Pen((Color 70 255 255 255), 2)
  $g.DrawPath($bevelPen2, $bevelInner)
  $bevelPen2.Dispose()
  $bevelOuter.Dispose(); $bevelInner.Dispose()

  # 5) Sol üst köşe: sol kenar ortasından üst kenar ortasına gümüş-beyaz yay
  $arcRect = New-Object System.Drawing.Rectangle(28, 28, 968, 968)
  $arcGlowPen = New-Object System.Drawing.Pen((Color 70 255 255 255), 20)
  $arcGlowPen.StartCap = [System.Drawing.Drawing2D.LineCap]::Round
  $arcGlowPen.EndCap = [System.Drawing.Drawing2D.LineCap]::Round
  $g.DrawArc($arcGlowPen, $arcRect, 180, 90)
  $arcGlowPen.Dispose()
  $arcPen = New-Object System.Drawing.Pen((Color 235 244 255 255), 10)
  $arcPen.StartCap = [System.Drawing.Drawing2D.LineCap]::Round
  $arcPen.EndCap = [System.Drawing.Drawing2D.LineCap]::Round
  $g.DrawArc($arcPen, $arcRect, 180, 90)
  $arcPen.Dispose()

  # 6) Sağ alt köşe: sağ kenar ortasından alt kenar ortasına gümüş-beyaz yay
  $arcGlowPen2 = New-Object System.Drawing.Pen((Color 70 255 255 255), 20)
  $arcGlowPen2.StartCap = [System.Drawing.Drawing2D.LineCap]::Round
  $arcGlowPen2.EndCap = [System.Drawing.Drawing2D.LineCap]::Round
  $g.DrawArc($arcGlowPen2, $arcRect, 0, 90)
  $arcGlowPen2.Dispose()
  $arcPen2 = New-Object System.Drawing.Pen((Color 235 244 255 255), 10)
  $arcPen2.StartCap = [System.Drawing.Drawing2D.LineCap]::Round
  $arcPen2.EndCap = [System.Drawing.Drawing2D.LineCap]::Round
  $g.DrawArc($arcPen2, $arcRect, 0, 90)
  $arcPen2.Dispose()
}

# Zümrüt kasa + altın '6' grubunu tasarım koordinatlarında çizer.
function Draw-Vault($g, [float]$ox, [float]$oy, [float]$s) {
  $state = $g.Save()
  $g.TranslateTransform($ox, $oy)
  $g.ScaleTransform($s, $s)

  # Zemindeki yumuşak gölge
  $shadowPath = New-EllipsePath 352 700 320 64
  $shadowBrush = New-Object System.Drawing.Drawing2D.PathGradientBrush($shadowPath)
  $shadowBrush.CenterPoint = New-Object System.Drawing.PointF(512, 732)
  $shadowBrush.CenterColor = (Color 120 0 0 0)
  $shadowBrush.SurroundColors = @((Color 0 0 0 0))
  $g.FillPath($shadowBrush, $shadowPath)
  $shadowBrush.Dispose(); $shadowPath.Dispose()

  # Kasa gövdesi (zümrüt geçiş)
  $bodyPath = New-RoundedRect 370 385 284 320 46
  $bodyBrush = New-Object System.Drawing.Drawing2D.LinearGradientBrush((New-Object System.Drawing.Rectangle(370, 385, 284, 320)), (Color 255 52 211 153), (Color 255 4 120 87), 90)
  $g.FillPath($bodyBrush, $bodyPath)
  $bodyBrush.Dispose()
  $bodyPen = New-Object System.Drawing.Pen((Color 255 6 95 70), 5)
  $g.DrawPath($bodyPen, $bodyPath)
  $bodyPen.Dispose()

  # Altın kapak
  $lidPath = New-RoundedRect 398 330 228 70 18
  $lidBrush = New-Object System.Drawing.Drawing2D.LinearGradientBrush((New-Object System.Drawing.Rectangle(398, 330, 228, 70)), (Color 255 253 230 138), (Color 255 217 119 6), 0)
  $g.FillPath($lidBrush, $lidPath)
  $lidBrush.Dispose()
  $lidPen = New-Object System.Drawing.Pen((Color 255 146 64 14), 4)
  $g.DrawPath($lidPen, $lidPath)
  $lidPen.Dispose()

  # Cam parlaması (gövde sol taraf)
  $glassPath = New-RoundedRect 398 425 54 215 22
  $glassBrush = New-Object System.Drawing.Drawing2D.LinearGradientBrush((New-Object System.Drawing.Rectangle(398, 425, 54, 215)), (Color 130 255 255 255), (Color 0 255 255 255), 90)
  $g.FillPath($glassBrush, $glassPath)
  $glassBrush.Dispose(); $glassPath.Dispose()

  # Altın '6' — önce koyu bronz gölge, sonra metalik geçiş
  $font = New-Object System.Drawing.Font('Segoe UI', 210, [System.Drawing.FontStyle]::Bold, [System.Drawing.GraphicsUnit]::Pixel)
  $format = New-Object System.Drawing.StringFormat
  $format.Alignment = [System.Drawing.StringAlignment]::Center
  $format.LineAlignment = [System.Drawing.StringAlignment]::Center
  $shadowFontBrush = New-Object System.Drawing.SolidBrush((Color 210 120 53 15))
  $g.DrawString('6', $font, $shadowFontBrush, (New-Object System.Drawing.PointF(524, 560)), $format)
  $shadowFontBrush.Dispose()
  $goldBrush = New-Object System.Drawing.Drawing2D.LinearGradientBrush((New-Object System.Drawing.Rectangle(400, 400, 224, 300)), (Color 255 253 230 138), (Color 255 217 119 6), 65)
  $g.DrawString('6', $font, $goldBrush, (New-Object System.Drawing.PointF(512, 548)), $format)
  $goldBrush.Dispose()
  $format.Dispose(); $font.Dispose()

  $bodyPen2 = New-Object System.Drawing.Pen((Color 255 6 95 70), 5)
  $g.DrawPath($bodyPen2, $bodyPath)
  $bodyPen2.Dispose(); $bodyPath.Dispose()

  $g.Restore($state)
}

function New-Canvas([string]$path) {
  $bmp = New-Object System.Drawing.Bitmap($size, $size, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
  $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAlias
  return @($bmp, $g)
}

# ---------- Tam ikon (arka plan + kasa) ----------
$canvas = New-Canvas 'app_icon.png'
$bmp = $canvas[0]; $g = $canvas[1]
Draw-Backdrop $g
Draw-Vault $g -358 -418 1.7
$g.Dispose()
$bmp.Save('assets/icon/app_icon.png', [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()

# ---------- Adaptive arka plan (rim light dahil, kasa yok) ----------
$canvas2 = New-Canvas 'app_icon_bg.png'
$bmp2 = $canvas2[0]; $g2 = $canvas2[1]
Draw-Backdrop $g2
$g2.Dispose()
$bmp2.Save('assets/icon/app_icon_bg.png', [System.Drawing.Imaging.ImageFormat]::Png)
$bmp2.Dispose()

# ---------- Adaptive foreground (şeffaf, güvenli alan) ----------
$canvas3 = New-Canvas 'app_icon_fg.png'
$bmp3 = $canvas3[0]; $g3 = $canvas3[1]
$scale = 1.45
$offsetX = 512 - 512 * $scale
$offsetY = 512 - 547 * $scale
Draw-Vault $g3 $offsetX $offsetY $scale
$g3.Dispose()
$bmp3.Save('assets/icon/app_icon_fg.png', [System.Drawing.Imaging.ImageFormat]::Png)
$bmp3.Dispose()

Write-Output 'Icons generated: app_icon.png + app_icon_bg.png + app_icon_fg.png'
