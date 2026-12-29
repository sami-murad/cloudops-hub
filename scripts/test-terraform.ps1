# CloudOps Hub - check the infrastructure code. Needs no AWS account and creates nothing.
#   powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\test-terraform.ps1
# The first run downloads the AWS provider (about 800 MB on disk).

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$terraform = Join-Path (Join-Path $root 'infrastructure') 'terraform'
$environments = Join-Path $terraform 'environments'
$modules = Join-Path $terraform 'modules'
$lockName = '.terraform.lock.hcl'
$devLock = Join-Path (Join-Path $environments 'dev') $lockName
$prodLock = Join-Path (Join-Path $environments 'prod') $lockName
$failed = @()

# One shared folder, so the large provider is stored once and not once for each module.
$oldData = $env:TF_DATA_DIR
$env:TF_DATA_DIR = Join-Path $terraform '.terraform'
$env:TF_IN_AUTOMATION = '1'

function Invoke-Terraform {
    param([string]$Folder, [string[]]$Arguments)
    Push-Location $Folder
    try { & terraform @Arguments | Out-Host; return ($LASTEXITCODE -eq 0) }
    finally { Pop-Location }
}

try {
    '==> Format'
    if (-not (Invoke-Terraform $terraform @('fmt', '-check', '-recursive', '-diff'))) { $failed += 'Format' }

    foreach ($name in 'dev', 'prod') {
        ''
        "==> Environment $name"
        # Both environments use the same providers, so they start with the same lock file.
        if ($name -eq 'prod' -and -not (Test-Path $prodLock) -and (Test-Path $devLock)) {
            Copy-Item $devLock $prodLock
        }
        $folder = Join-Path $environments $name
        # Terraform installs the locked versions and fails if a checksum is wrong. On another
        # operating system it may add that system's checksum to the lock file. That is harmless.
        $ready = Invoke-Terraform $folder @('init', '-backend=false', '-input=false', '-no-color')
        if (-not $ready) { $failed += "$name (init)"; continue }
        if (-not (Invoke-Terraform $folder @('validate', '-no-color'))) { $failed += "$name (validate)" }
    }

    ''
    '==> Account setup (bootstrap)'
    $folder = Join-Path $terraform 'bootstrap'
    if (-not (Invoke-Terraform $folder @('init', '-backend=false', '-input=false', '-no-color'))) { $failed += 'bootstrap (init)' }
    elseif (-not (Invoke-Terraform $folder @('test', '-no-color'))) { $failed += 'bootstrap (test)' }

    foreach ($name in 'network', 'api', 'stack') {
        ''
        "==> Tests of module $name"
        $folder = Join-Path $modules $name
        $lock = Join-Path $folder $lockName
        try {
            if (Test-Path $devLock) { Copy-Item $devLock $lock -Force }
            $ready = Invoke-Terraform $folder @('init', '-backend=false', '-input=false', '-no-color')
            if (-not $ready) { $failed += "$name (init)"; continue }
            if (-not (Invoke-Terraform $folder @('test', '-no-color'))) { $failed += "$name (test)" }
        }
        finally {
            # Lock files belong only in the environments.
            if (Test-Path $lock) { Remove-Item $lock -Force }
        }
    }
}
finally { $env:TF_DATA_DIR = $oldData }

''
if ($failed.Count -eq 0) { 'RESULT: PASSED'; exit 0 }
"RESULT: FAILED - $($failed -join ', ')"
exit 1
