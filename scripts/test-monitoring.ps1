# CloudOps Hub - test Prometheus, the alerts and Grafana. Takes about 5 minutes.
#   powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\test-monitoring.ps1
# Uses its own copy (project "cloudops-hub-monitoring-test") and deletes only that copy at the
# end. It really stops the database of this copy, to see whether the alert works.

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$root = Split-Path -Parent $PSScriptRoot
$project = 'cloudops-hub-monitoring-test'
$web = 'http://localhost:8082'
$prometheus = 'http://localhost:9092'
$grafana = 'http://localhost:3032'
$failures = 0

function Write-Check {
    param([bool]$Passed, [string]$Message)
    if ($Passed) { "PASS  $Message" }
    else { "FAIL  $Message"; $script:failures++ }
}

# Repeats a check until it is true or the time is over. Problems count as "not yet".
function Wait-Until {
    param([int]$Seconds, [scriptblock]$Check)
    $end = (Get-Date).AddSeconds($Seconds)
    while ((Get-Date) -lt $end) {
        try { if (& $Check) { return $true } } catch { Write-Verbose "$_" }
        Start-Sleep -Seconds 3
    }
    return $false
}

function Get-StatusCode {
    param([string]$Url, [string]$Method = 'Get', [string]$Body)
    $options = @{ Uri = $Url; Method = $Method; UseBasicParsing = $true; TimeoutSec = 10 }
    if ($Body) { $options.Body = $Body; $options.ContentType = 'application/json' }
    try { return [int](Invoke-WebRequest @options).StatusCode }
    catch {
        if ($_.Exception.Response) { return [int]$_.Exception.Response.StatusCode }
        return 0
    }
}

# Returns the first number of a query, or nothing.
function Get-Number {
    param([string]$Query, [string]$Address = $prometheus)
    $answer = Invoke-RestMethod "$Address/api/v1/query?query=$([uri]::EscapeDataString($Query))" -TimeoutSec 10
    if ($answer.data.result.Count -eq 0) { return $null }
    return [double]::Parse($answer.data.result[0].value[1], [Globalization.CultureInfo]::InvariantCulture)
}

function Test-Alert {
    param([string]$Name)
    return $null -ne (Get-Number "ALERTS{alertname=`"$Name`",alertstate=`"firing`"}")
}

Push-Location $root
$settings = @{ WEB_PORT = '8082'; DB_PORT = '5436'; PROMETHEUS_PORT = '9092'; GRAFANA_PORT = '3032' }
$old = @{}
foreach ($name in $settings.Keys) { $old[$name] = [Environment]::GetEnvironmentVariable($name) }
$started = $false
try {
    if (-not (Test-Path '.env')) { 'RESULT: FAILED - run scripts\setup-backend.ps1 first'; exit 1 }
    foreach ($name in $settings.Keys) { [Environment]::SetEnvironmentVariable($name, $settings[$name]) }

    '==> Build and start'
    $started = $true
    docker compose -p $project --profile monitoring up --build --detach --wait
    if ($LASTEXITCODE -ne 0) {
        docker compose -p $project --profile monitoring logs --tail 30 migrate api prometheus grafana
        'RESULT: FAILED - the containers did not start'
        exit 1
    }

    ''
    '==> Alert rules'
    docker compose -p $project exec -T prometheus promtool test rules /etc/prometheus/alerts.test.yml
    Write-Check ($LASTEXITCODE -eq 0) 'the alert rules work with test numbers'

    ''
    '==> Numbers from the API'
    $read = Wait-Until 60 { (Get-Number 'up{job="api"}') -eq 1 -and (Get-Number 'cloudops_database_up') -eq 1 }
    Write-Check $read 'Prometheus reads the API, and the database is up'
    foreach ($number in 1..20) { Get-StatusCode "$web/api/projects" | Out-Null }
    $query = 'sum(http_requests_total{route="/api/projects",status="401"})'
    $counted = Wait-Until 60 { (Get-Number $query) -eq 20 }
    Write-Check $counted "20 requests are counted exactly, over all processes (found $(Get-Number $query))"
    # Charts need changes over time, so send a little more.
    foreach ($number in 1..10) {
        Get-StatusCode "$web/api/projects" | Out-Null
        Get-StatusCode "$web/api/openapi.json" | Out-Null
        Start-Sleep -Seconds 2
    }

    ''
    '==> Protection'
    $page = Invoke-WebRequest "$web/metrics" -UseBasicParsing
    Write-Check ("$($page.Content)" -notlike '*http_requests_total*') 'the public address does not show the numbers'
    $members = "$(docker network inspect "${project}_data" --format '{{range .Containers}}{{.Name}} {{end}}')"
    Write-Check ($members -like '*-db-*' -and $members -notlike '*prometheus*' -and $members -notlike '*grafana*') 'Prometheus and Grafana share no network with the database'

    ''
    '==> Grafana'
    Write-Check (Wait-Until 120 { (Get-StatusCode "$grafana/api/health") -eq 200 }) 'Grafana runs'
    $dashboard = $null
    $loaded = Wait-Until 60 {
        $script:dashboard = (Invoke-RestMethod "$grafana/api/dashboards/uid/cloudops-hub").dashboard
        $script:dashboard.panels.Count -eq 10
    }
    Write-Check $loaded 'the dashboard with 10 charts is there'
    $empty = @()
    foreach ($panel in $script:dashboard.panels) {
        foreach ($target in $panel.targets) {
            $proxy = "$grafana/api/datasources/proxy/uid/prometheus"
            if (-not (Wait-Until 30 { $null -ne (Get-Number $target.expr $proxy) })) { $empty += $panel.title }
        }
    }
    Write-Check ($loaded -and $empty.Count -eq 0) "every chart receives data through Grafana $($empty -join ', ')"
    $change = Get-StatusCode "$grafana/api/dashboards/db" 'Post' '{"dashboard":{"title":"x"},"overwrite":true}'
    Write-Check ($change -in 401, 403) "a visitor cannot change dashboards (answer $change)"

    ''
    '==> Stop the database and wait for the alert (up to 3 minutes)'
    docker compose -p $project stop db
    $start = Get-Date
    $fired = Wait-Until 180 { Test-Alert 'DatabaseDown' }
    Write-Check $fired "the alert DatabaseDown started after $([int]((Get-Date) - $start).TotalSeconds) seconds"
    Write-Check (-not (Test-Alert 'ApiDown')) 'the API itself still answers, so ApiDown stays quiet'
    docker compose -p $project start db
    $start = Get-Date
    $ended = Wait-Until 120 { -not (Test-Alert 'DatabaseDown') -and (Get-Number 'cloudops_database_up') -eq 1 }
    Write-Check $ended "the alert ended $([int]((Get-Date) - $start).TotalSeconds) seconds after the database came back"

    if ($failures -gt 0) {
        ''
        '==> Last messages'
        docker compose -p $project --profile monitoring logs --tail 40 prometheus grafana
    }
    ''
    '==> Memory'
    docker stats --no-stream --format '{{.Name}}  {{.MemUsage}}' | Select-String $project | ForEach-Object { $_.Line }
}
catch { ''; "FAIL  $($_.Exception.Message)"; $failures++ }
finally {
    if ($started) {
        ''
        '==> Delete the test copy'
        docker compose -p $project --profile monitoring down --volumes
    }
    foreach ($name in $old.Keys) { [Environment]::SetEnvironmentVariable($name, $old[$name]) }
    Pop-Location
}

''
if ($failures -eq 0) { 'RESULT: PASSED'; exit 0 }
"RESULT: FAILED ($failures)"
exit 1
