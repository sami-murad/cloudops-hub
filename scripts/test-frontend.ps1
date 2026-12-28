# CloudOps Hub - run every frontend check. Needs Docker Desktop for the browser tests.
#   powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\test-frontend.ps1

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$failed = @()
[Console]::OutputEncoding = New-Object System.Text.UTF8Encoding $false

function Invoke-Npm {
    param([string]$Name, [string[]]$Arguments)
    Write-Host ''
    Write-Host "==> $Name"
    & npm.cmd @Arguments | Out-Host
    return ($LASTEXITCODE -eq 0)
}

Push-Location $root
try {
    docker compose up --detach --wait db
    if ($LASTEXITCODE -ne 0) {
        'RESULT: FAILED - PostgreSQL did not start. Is Docker Desktop running?'
        exit 1
    }
    Set-Location frontend
    if (-not (Invoke-Npm 'Install packages' @('ci', '--no-fund', '--no-audit'))) {
        'RESULT: FAILED - packages could not be installed'
        exit 1
    }
    $checks = [ordered]@{
        'Lint'                  = @('run', 'lint')
        'Format'                = @('run', 'format:check')
        'Types'                 = @('run', 'typecheck')
        'Component tests'       = @('test')
        'Known vulnerabilities' = @('audit', '--audit-level=high')
        'Browser tests'         = @('run', 'test:e2e')
    }
    foreach ($name in $checks.Keys) {
        if (-not (Invoke-Npm $name $checks[$name])) { $failed += $name }
    }
}
finally { Pop-Location }

''
if ($failed.Count -eq 0) { 'RESULT: PASSED'; exit 0 }
"RESULT: FAILED - $($failed -join ', ')"
exit 1
