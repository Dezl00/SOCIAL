# Regenerate the Nasaq launcher icon set from the geometry of the Flutter mark.
Add-Type -AssemblyName System.Drawing
function Write-NasaqIcon([string]$File,[int]$Size) {
  $bmp = [System.Drawing.Bitmap]::new($Size,$Size)
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
  $g.Clear([System.Drawing.Color]::White)
  $g.ScaleTransform($Size/50.0,$Size/50.0)
  $g.TranslateTransform(5,5)
  foreach ($k in @(2,1,0)){
    $color = @('#43d7b0','#009876','#005845')[$k]
    $brush = [System.Drawing.SolidBrush]::new([System.Drawing.ColorTranslator]::FromHtml($color))
    $y=5+$k*8
    $points = [System.Drawing.PointF[]]@([System.Drawing.PointF]::new(2,$y+7),[System.Drawing.PointF]::new(20,$y-2),[System.Drawing.PointF]::new(38,$y+7),[System.Drawing.PointF]::new(20,$y+16))
    $g.FillPolygon($brush,$points)
    $brush.Dispose()
  }
  $bmp.Save([System.IO.Path]::GetFullPath($File),[System.Drawing.Imaging.ImageFormat]::Png)
  $g.Dispose()
  $bmp.Dispose()
}
Write-NasaqIcon 'web/favicon.png' 48
foreach($size in @(192,512)){
  Write-NasaqIcon "web/icons/Icon-$size.png" $size
  Write-NasaqIcon "web/icons/Icon-maskable-$size.png" $size
}
$folder = 'ios/Runner/Assets.xcassets/AppIcon.appiconset'
foreach($icon in (Get-Content "$folder/Contents.json" -Raw | ConvertFrom-Json).images){
  if($icon.filename){
    Write-NasaqIcon "$folder/$($icon.filename)" ([int]([double]($icon.size.Split('x')[0])*[int]$icon.scale.TrimEnd('x')))
  }
}
foreach($pair in @{mdpi=48;hdpi=72;xhdpi=96;xxhdpi=144;xxxhdpi=192}.GetEnumerator()){
 Write-NasaqIcon "android/app/src/main/res/mipmap-$($pair.Key)/ic_launcher.png" $pair.Value
}
