# Shared by setup-aws.ps1 and remove-aws.ps1. Do not run it directly.

$script:oldEnvironment = @{}
foreach ($name in 'AWS_PROFILE', 'AWS_REGION', 'AWS_PAGER', 'TF_VAR_alert_email', 'TF_VAR_monthly_budget', 'TF_VAR_github_subject', 'TF_VAR_state_bucket') {
    $script:oldEnvironment[$name] = [Environment]::GetEnvironmentVariable($name)
}

function Restore-Environment {
    foreach ($name in $script:oldEnvironment.Keys) {
        [Environment]::SetEnvironmentVariable($name, $script:oldEnvironment[$name])
    }
}

# Runs a program and stops the script when it fails.
function Invoke-Checked {
    param([string]$Purpose, [scriptblock]$Command)
    & $Command | Out-Host
    if ($LASTEXITCODE -ne 0) { throw "Could not $Purpose. Read the message above." }
}

# Runs a program that is allowed to fail and hides its messages.
function Test-Native {
    param([scriptblock]$Command)
    $ErrorActionPreference = 'Continue'
    & $Command 2>&1 | Out-Null
    return ($LASTEXITCODE -eq 0)
}

# Windows PowerShell damages JSON on a command line, so JSON always goes through a file.
function Use-JsonFile {
    param($Content, [scriptblock]$Command)
    $file = [IO.Path]::GetTempFileName()
    try {
        [IO.File]::WriteAllText($file, (ConvertTo-Json $Content -Depth 10))
        & $Command $file
    }
    finally { Remove-Item $file -Force }
}

function Connect-Aws {
    foreach ($name in 'AWS_ACCESS_KEY_ID', 'AWS_SECRET_ACCESS_KEY') {
        if ([Environment]::GetEnvironmentVariable($name)) { throw "$name is set in this window. Open a new window. This project uses no access keys." }
    }
    $env:AWS_PROFILE = 'cloudops-hub'
    $env:AWS_REGION = 'us-east-1'
    $env:AWS_PAGER = ''
    $identity = aws sts get-caller-identity --output json
    if ($LASTEXITCODE -ne 0) { throw 'You are not signed in. Run: aws login --profile cloudops-hub' }
    $identity = ($identity -join "`n") | ConvertFrom-Json
    if ($identity.Arn -like '*:root') { throw 'You are signed in as the root user. Run: aws logout --profile cloudops-hub   Then sign in as your own user.' }
    "Signed in to AWS as $($identity.Arn.Split('/')[-1]), account ending in $($identity.Account.Substring(8))" | Out-Host
    return $identity
}

function Get-GitHubRepository {
    param([string]$Folder)
    Push-Location $Folder
    try {
        $values = @(gh api 'repos/{owner}/{repo}' --jq '.owner.login, .owner.id, .name, .id, .full_name')
        if ($LASTEXITCODE -ne 0 -or $values.Count -ne 5) { throw 'Could not read the GitHub repository. Run: gh auth status' }
        # GitHub's own answer for the first part of the identity in its sign-in tokens.
        $prefix = gh api "repos/$($values[4])/actions/oidc/customization/sub" --jq '.sub_claim_prefix'
        if ($LASTEXITCODE -ne 0) { throw 'Could not read the sign-in settings of the GitHub repository.' }
    }
    finally { Pop-Location }
    if ($prefix -ne "repo:$($values[0])@$($values[1])/$($values[2])@$($values[3])") {
        throw "GitHub uses an unexpected identity for this repository: '$prefix'. Nothing was changed."
    }
    "GitHub repository: $($values[4])" | Out-Host
    return @{ OwnerId = $values[1]; FullName = $values[4]; Subject = "${prefix}:environment:aws-dev" }
}
