# CloudOps Hub - start the application for development.
#   powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\dev.ps1

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$backend = Join-Path $root 'backend'
$frontend = Join-Path $root 'frontend'
$python = Join-Path $backend '.venv\Scripts\python.exe'

if (-not (Test-Path $python)) { throw 'Run scripts\setup-backend.ps1 first.' }

Push-Location $root
try {
    docker compose up --detach --wait db
    if ($LASTEXITCODE -ne 0) { throw 'PostgreSQL did not start. Is Docker Desktop running?' }

    Set-Location $backend
    & $python -m flask db upgrade
    if ($LASTEXITCODE -ne 0) { throw 'The database tables could not be updated.' }

    'Opening a second window for the API...'
    Start-Process -FilePath $python -ArgumentList '-m', 'flask', 'run', '--debug' -WorkingDirectory $backend

    Set-Location $frontend
    if (-not (Test-Path 'node_modules')) {
        & npm.cmd ci --no-fund --no-audit
        if ($LASTEXITCODE -ne 0) { throw 'Packages could not be installed.' }
    }
    'Open http://localhost:5173 in your browser. Press Ctrl+C here to stop the web application.'
    & npm.cmd run dev
}
finally { Pop-Location }
