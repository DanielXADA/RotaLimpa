$ErrorActionPreference = 'Stop'
. 'D:\Desenvolvimento\ambiente.ps1'
$env:PATH = 'D:\Desenvolvimento\ferramentas\node-v24.21.0-win-x64;' + $env:PATH
$env:npm_config_cache = 'D:\Desenvolvimento\caches\npm'
$env:FIREBASE_EMULATORS_PATH = 'D:\Desenvolvimento\caches\firebase-emulators'
$previousRulesPath = $env:RULES_PATH
$previousJavaOptions = $env:JAVA_TOOL_OPTIONS
$env:RULES_PATH = (Resolve-Path (Join-Path $PSScriptRoot '../../firestore.rules')).Path
$env:JAVA_TOOL_OPTIONS = "$previousJavaOptions -Duser.language=en -Duser.country=US".Trim()
Push-Location $PSScriptRoot
try {
  & .\node_modules\.bin\firebase.cmd emulators:exec --config ../../firebase.security-tests.json --only firestore --project demo-rotalimpa-security 'node --test --test-concurrency=1 --test-timeout=30000 rules.test.mjs daily-execution.test.mjs driver-claims.test.mjs weekly-reservations.test.mjs admin-security.test.mjs'
  if ($LASTEXITCODE -ne 0) { throw 'Testes de segurança falharam.' }
} finally {
  Pop-Location
  $env:RULES_PATH = $previousRulesPath
  $env:JAVA_TOOL_OPTIONS = $previousJavaOptions
}
