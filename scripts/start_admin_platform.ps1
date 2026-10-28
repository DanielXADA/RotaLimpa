param([string]$Python = 'C:\Users\edwar\.cache\codex-runtimes\codex-primary-runtime\dependencies\python\python.exe')
$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
$webRoot = Join-Path $projectRoot 'build\web'
if (-not (Test-Path -LiteralPath (Join-Path $webRoot 'index.html'))) { throw 'Compile a plataforma administrativa antes de iniciar.' }
$listener = Get-NetTCPConnection -LocalPort 8090 -State Listen -ErrorAction SilentlyContinue
if ($listener) { Write-Output 'Já existe um servidor na porta 8090; nenhum processo foi substituído.'; return }
$logRoot = 'D:\Desenvolvimento\temporarios'
New-Item -ItemType Directory -Path $logRoot -Force | Out-Null
$adminServer = Start-Process -FilePath $Python -ArgumentList @('-u', '-m', 'http.server', '8090', '--bind', '127.0.0.1', '--directory', $webRoot) -WindowStyle Hidden -RedirectStandardOutput (Join-Path $logRoot 'rotalimpa-admin-web.out.log') -RedirectStandardError (Join-Path $logRoot 'rotalimpa-admin-web.err.log') -PassThru
Write-Output "Servidor administrativo iniciado. Processo: $($adminServer.Id). Endereço: http://127.0.0.1:8090/"
