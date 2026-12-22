# Connects NutriScan AI to your own Firebase project. Safe to run again.
$ErrorActionPreference = 'Stop'
$Project = 'foodrecipe-c1c33-98731'
$Package = 'com.tosiq.MicroMinds'
$DbUrl   = "https://$Project-default-rtdb.firebaseio.com"

function Step($text) { Write-Host "`n=== $text ===" -ForegroundColor Cyan }
function Check($what) {
  if ($LASTEXITCODE -ne 0) { Write-Host "STOPPED: $what failed. Copy the text above and send it." -ForegroundColor Red; exit 1 }
}
function Need($cmd, $help) {
  if (-not (Get-Command $cmd -ErrorAction SilentlyContinue)) { Write-Host "STOPPED: $help" -ForegroundColor Red; exit 1 }
}

if (-not (Test-Path 'pubspec.yaml')) { Write-Host 'STOPPED: put this file in the MicroMinds folder and run it there.' -ForegroundColor Red; exit 1 }
Need 'npm'  'Install Node.js LTS from https://nodejs.org, open a new window and run this again.'
Need 'dart' 'Flutter is not in PATH. Open a new window and run this again.'

Step '1/6 Installing Firebase tools'
npm install -g firebase-tools@14; Check 'Firebase tools install'
dart pub global activate flutterfire_cli; Check 'FlutterFire install'

Step '2/6 Sign in (your browser opens; use the account that owns the project)'
firebase login; Check 'Sign in'

Step '3/6 Connecting the app'
dart pub global run flutterfire_cli:flutterfire configure "--project=$Project" --platforms=android "--android-package-name=$Package" --yes
Check 'Connecting the app'
$config = Get-Content 'android/app/google-services.json' -Raw | ConvertFrom-Json
if ($config.project_info.project_id -ne $Project) { Write-Host 'STOPPED: google-services.json still points to another project.' -ForegroundColor Red; exit 1 }

Step '4/6 Setting the database address'
$file = Join-Path (Get-Location).Path 'lib/src/services/firebase_kitchen_store.dart'
$text = [IO.File]::ReadAllText($file)
$text = [regex]::Replace($text, 'https://[a-z0-9-]+-default-rtdb\.firebaseio\.com', $DbUrl)
[IO.File]::WriteAllText($file, $text)
if (-not $text.Contains($DbUrl)) { Write-Host 'STOPPED: database address not found in the code.' -ForegroundColor Red; exit 1 }
Write-Host $DbUrl

Step '5/6 Adding SHA keys for Google sign-in'
$keytool = Get-ChildItem 'C:\Program Files\Eclipse Adoptium\jdk-*\bin\keytool.exe' -ErrorAction SilentlyContinue | Select-Object -Last 1
$store = Join-Path $HOME '.android/debug.keystore'
if ($keytool -and (Test-Path $store)) {
  $appId = ($config.client | Where-Object { $_.client_info.android_client_info.package_name -eq $Package } | Select-Object -First 1).client_info.mobilesdk_app_id
  $info = & $keytool.FullName -list -v -keystore $store -alias androiddebugkey -storepass android
  foreach ($line in $info) {
    if ($line -match '^\s*SHA(1|256):\s*([0-9A-F:]+)\s*$') {
      firebase apps:android:sha:create $appId ($Matches[2] -replace ':', '') --project $Project
      if ($LASTEXITCODE -ne 0) { Write-Host 'Key not added (fine if it was already there).' -ForegroundColor Yellow }
    }
  }
} else { Write-Host 'Skipped: Java or the debug key was not found.' -ForegroundColor Yellow }

Step '6/6 Uploading security rules and the admin panel'
firebase deploy --only 'firestore:rules,database,hosting' --project $Project; Check 'Upload'

Write-Host "`nDONE. Admin panel: https://$Project.web.app" -ForegroundColor Green
