# CloudOps Hub - run every backend check. Uses only the separate test database.
#   powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\test-backend.ps1

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$python = Join-Path $root 'backend\.venv\Scripts\python.exe'
if (-not (Test-Path $python)) {
    'RESULT: FAILED - run scripts\setup-backend.ps1 first'
    exit 1
}

$checks = [ordered]@{
    'Lint'                  = @('-m', 'ruff', 'check', '.')
    'Format'                = @('-m', 'ruff', 'format', '--check', '.')
    'Tests and coverage'    = @('-m', 'pytest', '--cov')
    'Known vulnerabilities' = @('-m', 'pip_audit', '-r', 'requirements-dev.txt', '--disable-pip')
}
$failed = @()

Push-Location (Join-Path $root 'backend')
try {
    foreach ($name in $checks.Keys) {
        ''
        "==> $name"
        $arguments = $checks[$name]
        & $python @arguments
        if ($LASTEXITCODE -ne 0) { $failed += $name }
    }
}
finally { Pop-Location }

''
if ($failed.Count -eq 0) { 'RESULT: PASSED'; exit 0 }
"RESULT: FAILED - $($failed -join ', ')"
exit 1
