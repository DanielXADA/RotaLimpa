param(
  [ValidateSet('original','caminhao','cidadao','admin')]
  [string]$Produto = 'admin',
  [switch]$Compilar
)
$ErrorActionPreference = 'Stop'
$environmentFile = 'D:\Desenvolvimento\ambiente.ps1'
if (Test-Path -LiteralPath $environmentFile) { . $environmentFile }
Push-Location (Split-Path $PSScriptRoot -Parent)
try {
  $entradas = @{ original='lib/main.dart'; caminhao='lib/main_driver.dart'; cidadao='lib/main_citizen.dart'; admin='lib/main_admin.dart' }
  if ($Produto -eq 'admin') {
    if ($Compilar) { flutter build web --no-pub -t $entradas[$Produto] }
    else { flutter run -d chrome --no-pub -t $entradas[$Produto] }
  } else {
    $variante = if ($Produto -eq 'original') { 'legacy' } else { $Produto }
    if ($Compilar) { flutter build apk --debug --no-pub --flavor $variante -t $entradas[$Produto] }
    else { flutter run --no-pub --flavor $variante -t $entradas[$Produto] }
  }
  if ($LASTEXITCODE -ne 0) { throw 'Não foi possível executar ou compilar o produto.' }
} finally { Pop-Location }
