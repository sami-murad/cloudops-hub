# CloudOps Hub - build and start the complete application in Docker.
#   powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\start-app.ps1
# Stop it with "docker compose stop". Your data is kept.

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Push-Location $root
try {
    if (-not (Test-Path '.env')) { 'RESULT: FAILED - run scripts\setup-backend.ps1 first'; exit 1 }
    docker compose up --build --detach --wait
    if ($LASTEXITCODE -ne 0) {
        ''
        'The last messages from the containers:'
        docker compose logs --tail 20 migrate api web
        'RESULT: FAILED - the application did not start'
        exit 1
    }
    docker compose ps
    $address = docker compose port web 8080
    ''
    "RESULT: RUNNING - open http://localhost:$($address.Split(':')[-1])"
}
finally { Pop-Location }
