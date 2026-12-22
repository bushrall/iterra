<#
.SYNOPSIS
  Builds an Iterra APK that talks to the DEPLOYED backend (public HTTPS URL).

.DESCRIPTION
  1. Refuses any address that only works on the development computer:
     anything but https://, localhost / 127.x / ::1, the emulator host
     10.0.2.2, private LAN ranges (10.x, 172.16-31.x, 192.168.x,
     169.254.x), *.local names, documentation placeholders, user names or
     passwords in the URL, and URLs with a path, query or fragment.
  2. Checks the Flutter SDK really used: the -Flutter executable must report
     Flutter 3.50.x / Dart 3.14.x, and (for -SkipLint) android/local.properties
     must point Gradle to that same SDK.
  3. Builds with --dart-define=API_BASE_URL=<url> and copies the result to
     build\deployed\Iterra_<mode>_<host>.apk (a fresh file; a stale APK from
     an earlier build is never reported as the result).

  -Mode is required, so the kind of APK is always chosen on purpose:

    debug    Debug build (as the Sprint 1 demo APK): large (about 240 MB),
             signed with the Android debug key. Source: app-debug.apk.
    release  Release build type (optimised, about 60 MB). There is no
             production keystore in this project, so it is ALSO signed with
             the Android debug key (android/app/build.gradle.kts). It is not
             a Play-Store-ready, production-signed APK. Source: app-release.apk.

  Nothing is uploaded or published. Run it only after
  https://<url>/health answers {"status":"ok"} (see DEPLOYMENT_GUIDE.md).

.PARAMETER ApiBaseUrl
  Public backend address, e.g. https://iterra-api.onrender.com

.PARAMETER Mode
  debug or release (required). See above.

.PARAMETER SkipLint
  release only: build through Gradle without the Android lint tasks (they
  need JDK 21; this computer's Gradle runs on JDK 17).

.PARAMETER DryRun
  Check the address and the SDK settings and print the command, build nothing.

.EXAMPLE
  .\scripts\build_deployed_apk.ps1 -ApiBaseUrl https://iterra-api.onrender.com -Mode debug
#>
param(
  [Parameter(Mandatory = $true)][string]$ApiBaseUrl,
  [Parameter(Mandatory = $true)][ValidateSet('debug', 'release')][string]$Mode,
  [switch]$SkipLint,
  [switch]$DryRun,
  [string]$Flutter = 'C:\src\flutter\bin\flutter.bat'
)

$ErrorActionPreference = 'Stop'

function Stop-WithError([string]$Message) {
  Write-Host "ERROR: $Message" -ForegroundColor Red
  exit 1
}

function Test-ProductionApiUrl([string]$Url) {
  $u = $Url.Trim().TrimEnd('/')
  $parsed = $null
  if (-not [Uri]::TryCreate($u, [UriKind]::Absolute, [ref]$parsed)) { return "is not an absolute URL" }
  if ($parsed.Scheme -ne 'https') { return "must start with https:// (got $($parsed.Scheme)://)" }
  if ($parsed.UserInfo) { return "must not contain a user name or password" }
  $h = $parsed.Host.ToLowerInvariant().Trim('[', ']')
  if ($h -in @('localhost', '10.0.2.2', '10.0.3.2', '0.0.0.0', '::1') -or $h -match '^127\.' -or $h -match '\.localhost$') {
    return "points at the development computer or the emulator ($h)"
  }
  if ($h -match '^(10\.|192\.168\.|169\.254\.|172\.(1[6-9]|2[0-9]|3[01])\.)' -or $h -match '^(fc|fd|fe80)' -or $h -match '\.local$') {
    return "is a private LAN address ($h)"
  }
  if ($h -notmatch '\.') { return "is not a public host name ($h)" }
  if ($h -match 'your-render-service|your-domain|example\.(com|dz|org|net)$|placeholder') {
    return "is still a documentation placeholder ($h)"
  }
  if ($parsed.AbsolutePath -ne '/' -or $parsed.Query -or $parsed.Fragment) { return "must be the server root, without path, query or fragment" }
  return $null
}

# ---- 1. Address --------------------------------------------------------------
$problem = Test-ProductionApiUrl $ApiBaseUrl
if ($problem) { Stop-WithError "API base URL '$ApiBaseUrl' $problem. Pass the public HTTPS address of the deployed backend." }
$url = $ApiBaseUrl.Trim().TrimEnd('/')
$apiHost = ([Uri]$url).Host.ToLowerInvariant()
if ($SkipLint -and $Mode -ne 'release') { Stop-WithError '-SkipLint only applies to -Mode release.' }

# ---- 2. Flutter SDK ------------------------------------------------------------
$appDir = Split-Path -Parent $PSScriptRoot
if (-not (Test-Path $Flutter)) { Stop-WithError "Flutter not found at $Flutter (pass -Flutter <path to flutter.bat>)." }
$Flutter = (Resolve-Path $Flutter).Path
$versionText = (& $Flutter --version 2>$null) -join "`n"
if ($versionText -notmatch 'Flutter 3\.50\.' -or $versionText -notmatch 'Dart 3\.14\.') {
  $first = ($versionText -split "`n" | Select-Object -First 1)
  Stop-WithError "Expected Flutter 3.50.x / Dart 3.14.x at $Flutter, found: $first"
}
$sdkDir = Split-Path -Parent (Split-Path -Parent $Flutter)
if ($SkipLint) {
  # Gradle finds Flutter through android/local.properties, not through -Flutter.
  $props = Join-Path $appDir 'android\local.properties'
  $line = (Get-Content $props -ErrorAction SilentlyContinue | Where-Object { $_ -match '^flutter\.sdk=' } | Select-Object -First 1)
  $gradleSdk = if ($line) { ($line -replace '^flutter\.sdk=', '') -replace '\\\\', '\' } else { '' }
  if (-not $gradleSdk -or (Resolve-Path $gradleSdk -ErrorAction SilentlyContinue).Path -ne (Resolve-Path $sdkDir).Path) {
    Stop-WithError "android\local.properties points Gradle to '$gradleSdk', not to $sdkDir. Run '$Flutter pub get' first."
  }
}

# ---- 3. Command ------------------------------------------------------------------
if ($SkipLint) {
  $b64 = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes("API_BASE_URL=$url"))
  $exe = Join-Path $appDir 'android\gradlew.bat'
  $cmdArgs = @('assembleRelease', '-x', 'lintVitalAnalyzeRelease', '-x', 'lintVitalReportRelease', '-x', 'lintVitalRelease', "-Pdart-defines=$b64")
  $workDir = Join-Path $appDir 'android'
} else {
  $exe = $Flutter
  $cmdArgs = @('build', 'apk', "--$Mode", "--dart-define=API_BASE_URL=$url")
  $workDir = $appDir
}
$source = Join-Path $appDir "build\app\outputs\flutter-apk\app-$Mode.apk"
$target = Join-Path $appDir "build\deployed\Iterra_${Mode}_$apiHost.apk"

Write-Host "API base URL : $url  (OK)"
Write-Host "Flutter      : $Flutter  ($(($versionText -split "`n")[0].Trim()))"
Write-Host "Mode         : $Mode  (signed with the Android DEBUG key; not production-signed)"
Write-Host "Command      : $exe $($cmdArgs -join ' ')"
Write-Host "Run in       : $workDir"
Write-Host "Result       : $target"
if ($DryRun) { Write-Host 'Dry run: nothing built.'; exit 0 }

$started = Get-Date
Push-Location $workDir
try {
  & $exe @cmdArgs
  $code = $LASTEXITCODE
} finally {
  Pop-Location
}
if ($code -ne 0) { Stop-WithError "Build failed (exit $code). For a release lint failure, add -SkipLint." }
if (-not (Test-Path $source) -or (Get-Item $source).LastWriteTime -lt $started) {
  Stop-WithError "The build did not produce a new $source."
}
New-Item -ItemType Directory -Force (Split-Path -Parent $target) | Out-Null
Copy-Item $source $target -Force
$size = [Math]::Round((Get-Item $target).Length / 1MB, 1)
Write-Host "Done: $target ($size MB, $Mode, debug-signed, API $url)" -ForegroundColor Green
