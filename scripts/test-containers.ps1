# CloudOps Hub - test the complete application in Docker.
#   powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\test-containers.ps1
# Uses its own copy (project "cloudops-hub-test", ports 8081 and 5434) and deletes only that
# copy at the end. Your development data is not touched.

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$project = 'cloudops-hub-test'
$url = 'http://localhost:8081'
$failures = 0
# The same script runs on Windows and in GitHub Actions on Linux.
$npm = 'npm'
if ($env:OS -eq 'Windows_NT') { $npm = 'npm.cmd' }
[Console]::OutputEncoding = New-Object System.Text.UTF8Encoding $false

function Write-Check {
    param([bool]$Passed, [string]$Message)
    if ($Passed) { "PASS  $Message" }
    else { "FAIL  $Message"; $script:failures++ }
}

# Runs a command in a container. Returns its output and sets $LASTEXITCODE.
function Invoke-InContainer {
    param([string]$Service, [string]$Command)
    $ErrorActionPreference = 'Continue'
    $output = & docker compose -p $project exec -T $Service sh -c $Command 2>$null
    return ($output -join "`n").Trim()
}

function Get-UserCount {
    return Invoke-InContainer 'db' 'PGPASSWORD=$POSTGRES_PASSWORD psql -h 127.0.0.1 -U $POSTGRES_USER -d $POSTGRES_DB -Atc ''select count(*) from users'''
}

Push-Location $root
$old = @{ WEB_PORT = $env:WEB_PORT; DB_PORT = $env:DB_PORT; E2E_BASE_URL = $env:E2E_BASE_URL }
$started = $false
try {
    if (-not (Test-Path '.env')) { 'RESULT: FAILED - run scripts\setup-backend.ps1 first'; exit 1 }
    if (-not (Test-Path 'frontend/node_modules')) { 'RESULT: FAILED - run scripts\test-frontend.ps1 first'; exit 1 }
    $env:WEB_PORT = '8081'
    $env:DB_PORT = '5434'
    $env:E2E_BASE_URL = $url

    '==> Build and start'
    $started = $true
    docker compose -p $project up --build --detach --wait
    if ($LASTEXITCODE -ne 0) {
        docker compose -p $project logs --tail 20 migrate api web
        'RESULT: FAILED - the containers did not start'
        exit 1
    }

    ''
    '==> Container checks'
    $code = @{ api = '/srv'; web = '/usr/share/nginx/html' }
    foreach ($service in 'api', 'web') {
        $user = Invoke-InContainer $service 'id -u'
        Write-Check ($user -match '^[1-9]\d*$') "$service does not run as root (user $user)"
        Invoke-InContainer $service "touch $($code[$service])/x" | Out-Null
        Write-Check ($LASTEXITCODE -ne 0) "$service cannot change its own files"
    }
    Invoke-InContainer 'web' 'getent hosts api' | Out-Null
    Write-Check ($LASTEXITCODE -eq 0) 'web can reach the API'
    Invoke-InContainer 'web' 'getent hosts db' | Out-Null
    Write-Check ($LASTEXITCODE -ne 0) 'web cannot reach the database'
    $extra = Invoke-InContainer 'api' 'find /srv -name ''.env*'' -o -name ''test_*'' -o -name ''*.pem'''
    Write-Check ($extra -eq '') 'the API image contains no secrets or tests'

    Invoke-InContainer 'api' 'python -m pip --version' | Out-Null
    Write-Check ($LASTEXITCODE -ne 0) 'the API image has no package installer'

    $page = Invoke-WebRequest "$url/projects" -UseBasicParsing
    Write-Check ($page.StatusCode -eq 200) 'a page address opens directly'
    Write-Check ("$($page.Headers['Content-Security-Policy'])" -like "*default-src 'self'*") 'security headers are sent'
    $docs = Invoke-WebRequest "$url/api/openapi.json" -UseBasicParsing
    Write-Check ($docs.StatusCode -eq 200) 'the API answers through the web server'

    ''
    '==> Browser tests'
    Push-Location frontend
    try { & $npm run test:e2e; $browser = $LASTEXITCODE } finally { Pop-Location }
    Write-Check ($browser -eq 0) 'a user can sign up, plan a project and sign out'

    ''
    '==> Restart'
    $before = Get-UserCount
    docker compose -p $project restart
    docker compose -p $project up --detach --wait
    Write-Check ($LASTEXITCODE -eq 0) 'everything is healthy again after a restart'
    $after = Get-UserCount
    Write-Check ($before -match '^[1-9]' -and $before -eq $after) "data is kept ($before accounts before, $after after)"

    ''
    '==> Image sizes'
    docker image ls --filter 'reference=cloudops-hub-*' --format '{{.Repository}}  {{.Size}}'
}
finally {
    if ($started) {
        ''
        '==> Delete the test copy'
        docker compose -p $project down --volumes
    }
    foreach ($name in $old.Keys) { [Environment]::SetEnvironmentVariable($name, $old[$name]) }
    Pop-Location
}

''
if ($failures -eq 0) { 'RESULT: PASSED'; exit 0 }
"RESULT: FAILED ($failures)"
exit 1
