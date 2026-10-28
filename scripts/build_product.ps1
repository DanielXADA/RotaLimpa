param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('admin', 'cidadao', 'caminhao')]
    [string]$Produto
)

$ErrorActionPreference = 'Stop'
$environmentFile = 'D:\Desenvolvimento\ambiente.ps1'
if (Test-Path -LiteralPath $environmentFile) { . $environmentFile }
Push-Location (Split-Path -Parent $PSScriptRoot)
try {
    $targets = @{
        admin = 'lib/main_admin.dart'
        cidadao = 'lib/main_citizen.dart'
        caminhao = 'lib/main_driver.dart'
    }
    if ($Produto -eq 'admin') {
        flutter build web --target $targets[$Produto] --release
    } else {
        flutter build apk --flavor $Produto --target $targets[$Produto] --release
    }
    if ($LASTEXITCODE -ne 0) { throw "Falha ao compilar o produto $Produto." }
    Write-Output "Compilação de $Produto concluída. Nenhuma publicação foi executada."
} finally {
    Pop-Location
}
