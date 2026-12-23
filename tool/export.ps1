# Bundle reproducible sources, a built web preview and UI review. Do not ship local data.
$ErrorActionPreference = 'Stop'
$root = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$dest = Join-Path $root 'Nasaq-Production-Starter.zip'
$paths=@('lib','assets','server','docs','tool','web','deployment','android/app/src','android/gradle','ios/Runner','ios/RunnerTests','ios/Runner.xcodeproj','ios/Runner.xcworkspace','test','build/web')
$inputs=@('server/whysms.env.example','pubspec.yaml','pubspec.lock','analysis_options.yaml','README.md','.gitignore','.dockerignore','.metadata',
'android/.gitignore','android/app/build.gradle.kts','android/settings.gradle.kts','android/build.gradle.kts','android/gradle.properties','android/gradlew','android/gradlew.bat','ios/.gitignore','ios/Flutter/AppFrameworkInfo.plist','ios/Flutter/Debug.xcconfig','ios/Flutter/Release.xcconfig')
foreach ($dir in $paths) {
 foreach ($f in Get-ChildItem -LiteralPath (Join-Path $root $dir) -Recurse -File -Force){
  $name = [System.IO.Path]::GetRelativePath($root,$f.FullName).Replace('\','/')
  if ($name -match '(\.sqlite|\.log$|\.env|local.properties|GeneratedPluginRegistrant|xcuserdata|\.symbols$|\.last_build_id|\.iml$|\.jks$|key\.properties|\.keystore|\.p12)'){continue}
  if ($dir -eq 'server' -and $f.Extension -ne '.mjs'){continue}
  $inputs += $name
 }
}
if(Test-Path $dest){Remove-Item -LiteralPath $dest}
$zip = [System.IO.Compression.ZipFile]::Open($dest,[System.IO.Compression.ZipArchiveMode]::Create)
try{
 foreach ($name in $inputs) {
  $file = Join-Path $root $name
  if (Test-Path $file -PathType Leaf) {
   [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip,$file,$name,[System.IO.Compression.CompressionLevel]::Fastest) | Out-Null
  }
 }
}finally{$zip.Dispose()}
Get-Item $dest | Select-Object FullName,Length

