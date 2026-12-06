param(
  [Parameter(Mandatory = $true)][string]$Version,
  [Parameter(Mandatory = $true)][int]$BuildNumber,
  [string]$ReleaseNotes = "Performance improvements, AI filtration updates, and bug fixes.",
  [string]$SigningSha256 = "ADD6042919A3E7EDD7EB33938ED7D7B25FA3B847A2518183114F840DBE247C80",
  [switch]$PushUpdaterRepo
)

$ErrorActionPreference = "Stop"

$rootDir = Split-Path -Parent $PSScriptRoot
$updaterRepoDir = Join-Path (Split-Path -Parent $rootDir) "tempshot-apk-updater"
$updaterRemoteUrl = "https://github.com/Abhijith-web-dev/tempshot-apk-updater.git"

function Stop-GradleDaemon {
  if (Test-Path ".\android\gradlew.bat") {
    .\android\gradlew.bat --stop | Out-Null
  }
}

Write-Host "1/3 Stopping Gradle daemon & building split-per-ABI release APKs..."
Stop-GradleDaemon
flutter build apk --release --split-per-abi --build-name=$Version --build-number=$BuildNumber
if ($LASTEXITCODE -ne 0) {
  throw "flutter build apk --split-per-abi failed with exit code $LASTEXITCODE"
}

Write-Host "2/3 Copying ABI-split APKs (<100 MB) into $updaterRepoDir..."
if (-not (Test-Path $updaterRepoDir)) {
  New-Item -ItemType Directory -Force -Path $updaterRepoDir | Out-Null
}
if (-not (Test-Path (Join-Path $updaterRepoDir ".git"))) {
  Push-Location $updaterRepoDir
  try {
    git init -b main | Out-Null
    git remote add origin $updaterRemoteUrl
  } finally {
    Pop-Location
  }
}

$apkOutDir = "build\app\outputs\flutter-apk"
New-Item -ItemType Directory -Force -Path "release" | Out-Null
Copy-Item -Force "$apkOutDir\app-arm64-v8a-release.apk"   "release\tempshot-arm64-v8a-release.apk"
Copy-Item -Force "$apkOutDir\app-armeabi-v7a-release.apk" "release\tempshot-armeabi-v7a-release.apk"
Copy-Item -Force "$apkOutDir\app-x86_64-release.apk"      "release\tempshot-x86_64-release.apk"

Copy-Item -Force "$apkOutDir\app-arm64-v8a-release.apk"   "$updaterRepoDir\tempshot-arm64-v8a-release.apk"
Copy-Item -Force "$apkOutDir\app-armeabi-v7a-release.apk" "$updaterRepoDir\tempshot-armeabi-v7a-release.apk"
Copy-Item -Force "$apkOutDir\app-x86_64-release.apk"      "$updaterRepoDir\tempshot-x86_64-release.apk"

$arm64Size = (Get-Item "$updaterRepoDir\tempshot-arm64-v8a-release.apk").Length
$armv7Size = (Get-Item "$updaterRepoDir\tempshot-armeabi-v7a-release.apk").Length
$x86Size   = (Get-Item "$updaterRepoDir\tempshot-x86_64-release.apk").Length

$cleanSha = $SigningSha256.Replace(":", "").Trim().ToUpper()

$manifest = [ordered]@{
  version             = $Version
  buildNumber         = $BuildNumber
  releaseDate         = (Get-Date -Format "yyyy-MM-dd")
  releaseNotes        = $ReleaseNotes
  isMandatory         = $false
  minSupportedVersion = "1.0.0"
  htmlUrl             = "https://github.com/Abhijith-web-dev/tempshot-apk-updater/tree/main"
  signingSha256       = $cleanSha
  downloadUrls        = [ordered]@{
    "arm64-v8a"   = "https://github.com/Abhijith-web-dev/tempshot-apk-updater/raw/main/tempshot-arm64-v8a-release.apk"
    "armeabi-v7a" = "https://github.com/Abhijith-web-dev/tempshot-apk-updater/raw/main/tempshot-armeabi-v7a-release.apk"
    "x86_64"      = "https://github.com/Abhijith-web-dev/tempshot-apk-updater/raw/main/tempshot-x86_64-release.apk"
  }
  fileSizes           = [ordered]@{
    "arm64-v8a"   = $arm64Size
    "armeabi-v7a" = $armv7Size
    "x86_64"      = $x86Size
  }
}

$manifestJson = $manifest | ConvertTo-Json -Depth 5
Set-Content -Path "$updaterRepoDir\version.json" -Value $manifestJson -Encoding UTF8
Set-Content -Path "version.json" -Value $manifestJson -Encoding UTF8
Write-Host "Updated version.json ($Version+$BuildNumber) | SHA256=$cleanSha | arm64=$arm64Size armv7=$armv7Size x86_64=$x86Size"

if ($PushUpdaterRepo) {
  Write-Host "3/3 Pushing APKs + version.json to $updaterRemoteUrl..."
  Push-Location $updaterRepoDir
  try {
    git add -A
    git commit -m "feat(release): publish v$Version (Build $BuildNumber)"
    git push -u origin main
  } finally {
    Pop-Location
  }
}
