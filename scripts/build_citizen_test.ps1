$ErrorActionPreference = 'Stop'
. D:\Desenvolvimento\ambiente.ps1
Push-Location (Split-Path -Parent $PSScriptRoot)
try {
    flutter build apk --flavor cidadao --target lib/main_citizen.dart --release --dart-define=PROXIMITY_TEST_ENABLED=true
    if ($LASTEXITCODE -ne 0) { throw 'Falha ao gerar APK de teste.' }
    Copy-Item -LiteralPath 'build\app\outputs\flutter-apk\app-cidadao-release.apk' -Destination 'D:\Desenvolvimento\entregas\rotalimpa\rotalimpa-cidadao-teste-proximidade.apk' -Force
} finally {
    Pop-Location
}
