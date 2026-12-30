# CloudOps Hub - start the complete application with Prometheus and Grafana.
#   powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\start-monitoring.ps1
# Stop everything with "docker compose --profile monitoring stop". Your data is kept.

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Push-Location $root
try {
    if (-not (Test-Path '.env')) { 'RESULT: FAILED - run scripts\setup-backend.ps1 first'; exit 1 }
    docker compose --profile monitoring up --build --detach --wait
    if ($LASTEXITCODE -ne 0) {
        ''
        'The last messages from the containers:'
        docker compose --profile monitoring logs --tail 20 migrate api web prometheus grafana
        'RESULT: FAILED - the containers did not start'
        exit 1
    }
    $ports = @{}
    foreach ($service in @(@('web', 8080), @('prometheus', 9090), @('grafana', 3000))) {
        $address = docker compose port $service[0] $service[1]
        $ports[$service[0]] = $address.Split(':')[-1]
    }
    ''
    'RESULT: RUNNING'
    "  Application  http://localhost:$($ports.web)"
    "  Dashboard    http://localhost:$($ports.grafana)   (ready after about 30 seconds)"
    "  Alerts       http://localhost:$($ports.prometheus)/alerts"
}
finally { Pop-Location }
