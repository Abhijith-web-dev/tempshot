param(
  [Parameter(Mandatory = $true)][string]$Version,
  [Parameter(Mandatory = $true)][int]$BuildNumber,
  [string]$ReleaseNotes = "Performance improvements, AI filtration updates, and bug fixes.",
  [string]$SigningSha256 = ""
)

$ErrorActionPreference = "Stop"

Write-Host "Stopping Gradle daemon before release build..."
if (Test-Path ".\android\gradlew.bat") {
  .\android\gradlew.bat --stop | Out-Null
}

flutter build apk --release --split-per-abi --build-name=$Version --build-number=$BuildNumber
if ($LASTEXITCODE -ne 0) {
  throw "flutter build apk --split-per-abi failed with exit code $LASTEXITCODE"
}

New-Item -ItemType Directory -Force -Path release | Out-Null
Move-Item -Force build\app\outputs\flutter-apk\app-arm64-v8a-release.apk release\tempshot-arm64-v8a-release.apk
Move-Item -Force build\app\outputs\flutter-apk\app-armeabi-v7a-release.apk release\tempshot-armeabi-v7a-release.apk
Move-Item -Force build\app\outputs\flutter-apk\app-x86_64-release.apk release\tempshot-x86_64-release.apk

$arm64Size = (Get-Item release\tempshot-arm64-v8a-release.apk).Length
$armv7Size = (Get-Item release\tempshot-armeabi-v7a-release.apk).Length
$x86Size   = (Get-Item release\tempshot-x86_64-release.apk).Length

$manifest = [ordered]@{
  version             = $Version
  buildNumber         = $BuildNumber
  releaseDate         = (Get-Date -Format "yyyy-MM-dd")
  releaseNotes        = $ReleaseNotes
  isMandatory         = $false
  minSupportedVersion = "1.0.0"
  htmlUrl             = "https://github.com/Abhijith-web-dev/tempshot/tree/main/release"
  downloadUrls        = [ordered]@{
    "arm64-v8a"   = "https://github.com/Abhijith-web-dev/tempshot/raw/main/release/tempshot-arm64-v8a-release.apk"
    "armeabi-v7a" = "https://github.com/Abhijith-web-dev/tempshot/raw/main/release/tempshot-armeabi-v7a-release.apk"
    "x86_64"      = "https://github.com/Abhijith-web-dev/tempshot/raw/main/release/tempshot-x86_64-release.apk"
  }
  fileSizes           = [ordered]@{
    "arm64-v8a"   = $arm64Size
    "armeabi-v7a" = $armv7Size
    "x86_64"      = $x86Size
  }
}

if ($SigningSha256 -ne "") {
  $manifest["signingSha256"] = $SigningSha256.Replace(":", "").ToUpper()
}

$manifest | ConvertTo-Json -Depth 5 | Set-Content -Path version.json -Encoding UTF8
Write-Host "Updated version.json ($Version+$BuildNumber) with sizes: arm64=$arm64Size, armv7=$armv7Size, x86_64=$x86Size"
