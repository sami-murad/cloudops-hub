# CloudOps Hub - Phase 2 repository safety check
# Run from anywhere inside the repository, after "git add".
# READ-ONLY. Exit code 0 = passed, 1 = failed.

$ErrorActionPreference = 'Continue'
$failures = 0

function Write-Check {
    param([bool]$Passed, [string]$Message)
    if ($Passed) { "PASS  $Message" }
    else { "FAIL  $Message"; $script:failures++ }
}

$root = & git rev-parse --show-toplevel 2>$null
if ($LASTEXITCODE -ne 0 -or -not $root) {
    'FAIL  This folder is not a Git repository. Run "git init -b main" first.'
    exit 1
}
Push-Location $root
try {
    $tracked = @(& git ls-files)
    Write-Check ($tracked.Count -gt 0) "$($tracked.Count) files are staged or committed"

    $required = '.gitignore', '.gitattributes', '.dockerignore', '.env.example', 'LICENSE',
        'README.md', 'SECURITY.md', 'backend/README.md', 'frontend/README.md',
        'docs/architecture.md', 'docs/costs.md', 'docs/setup-windows.md',
        'scripts/check-environment.ps1', 'scripts/verify-repository.ps1'
    $absent = @($required | Where-Object { $tracked -notcontains $_ })
    Write-Check ($absent.Count -eq 0) "required files are present $($absent -join ', ')"

    # These paths do not need to exist. Git reports whether it would ignore them.
    $secretPaths = '.env', 'backend/.env', '.env.production', 'server.pem', 'private.key',
        'infrastructure/terraform/environments/dev/terraform.tfstate',
        'infrastructure/terraform/environments/dev/terraform.tfstate.backup',
        'infrastructure/terraform/environments/dev/terraform.tfvars',
        'infrastructure/terraform/environments/dev/.terraform/providers',
        'backups/cloudops.dump'
    foreach ($path in $secretPaths) {
        & git check-ignore --quiet --no-index -- $path
        Write-Check ($LASTEXITCODE -eq 0) "Git ignores $path"
    }

    foreach ($path in '.env.example', 'infrastructure/terraform/environments/dev/.terraform.lock.hcl') {
        & git check-ignore --quiet --no-index -- $path
        Write-Check ($LASTEXITCODE -eq 1) "Git keeps $path"
    }

    $forbidden = @($tracked | Where-Object {
        $_ -match '(^|/)\.env($|\.)|\.tfstate|\.tfvars|\.(pem|key|p12|pfx|dump)$' -and
        $_ -notmatch '\.example$'
    })
    Write-Check ($forbidden.Count -eq 0) "no secret files are tracked $($forbidden -join ', ')"

    # Only file names are shown, never the matching text.
    $pattern = 'AKIA[0-9A-Z]{16}|gh[pousr]_[A-Za-z0-9]{36}|-----BEGIN [A-Z ]*PRIVATE KEY'
    $hits = @(& git grep --cached -l -I -E -e $pattern -- . ':!scripts/verify-repository.ps1')
    Write-Check ($hits.Count -eq 0) "no AWS key, GitHub token or private key found $($hits -join ', ')"

    Write-Check ($root -notlike '*OneDrive*') 'the project is outside OneDrive'
}
finally { Pop-Location }

''
if ($failures -eq 0) { 'RESULT: PASSED'; exit 0 }
"RESULT: FAILED ($failures)"
exit 1
