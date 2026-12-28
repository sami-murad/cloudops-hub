# CloudOps Hub - prepare the backend for local development.
# Safe to run again. It never overwrites an existing .env or deletes data.
#   powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\setup-backend.ps1

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$venvPython = Join-Path $root 'backend\.venv\Scripts\python.exe'

function Invoke-Step {
    param([string]$Name, [scriptblock]$Action)
    ''
    "==> $Name"
    $global:LASTEXITCODE = 0
    & $Action
    if ($LASTEXITCODE -ne 0) { throw "$Name failed (exit code $LASTEXITCODE)" }
}

function New-RandomHex {
    param([int]$Bytes)
    $buffer = New-Object byte[] $Bytes
    $generator = [System.Security.Cryptography.RandomNumberGenerator]::Create()
    try { $generator.GetBytes($buffer) } finally { $generator.Dispose() }
    -join ($buffer | ForEach-Object { $_.ToString('x2') })
}

Push-Location $root
try {
    Invoke-Step 'Check Docker' {
        docker version --format 'Docker engine {{.Server.Version}}'
    }

    ''
    '==> Create .env'
    $envFile = Join-Path $root '.env'
    if (Test-Path $envFile) { 'Already exists. Not changed.' }
    else {
        $lines = foreach ($line in [IO.File]::ReadAllLines((Join-Path $root '.env.example'))) {
            if ($line -match '^([A-Z_]+)=change-me$') { "$($Matches[1])=$(New-RandomHex 32)" }
            elseif ($line -notmatch '^#') { $line }
        }
        # LF line endings and no byte order mark, so every tool can read the file.
        [IO.File]::WriteAllText($envFile, (($lines -join "`n").Trim() + "`n"))
        'Created with random secrets. Git ignores this file.'
    }

    Invoke-Step 'Start PostgreSQL' { docker compose up --detach --wait db }

    if (Test-Path $venvPython) { ''; '==> Python environment already exists' }
    else {
        Invoke-Step 'Create the Python environment' { py -3.14 -m venv backend\.venv }
    }
    Invoke-Step 'Install Python packages' {
        & $venvPython -m pip install --disable-pip-version-check --quiet --require-hashes -r backend\requirements-dev.txt
    }

    Push-Location backend
    try { Invoke-Step 'Update the database tables' { & $venvPython -m flask db upgrade } }
    finally { Pop-Location }

    ''
    'RESULT: BACKEND READY'
}
catch {
    ''
    "RESULT: FAILED - $($_.Exception.Message)"
    exit 1
}
finally { Pop-Location }
