# CloudOps Hub - prepare the AWS account and connect it to GitHub.
#   powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\setup-aws.ps1 -Email you@example.com
# Sign in first: aws login --profile cloudops-hub
# Safe to run again. It shows every change and asks before it creates anything.

param(
    [Parameter(Mandatory = $true)][string]$Email,
    [int]$MonthlyBudget = 10
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$bootstrap = Join-Path (Join-Path (Join-Path $root 'infrastructure') 'terraform') 'bootstrap'
. (Join-Path $PSScriptRoot 'aws-common.ps1')

try {
    $aws = Connect-Aws
    $repository = Get-GitHubRepository $root
    $bucket = "cloudops-hub-state-$($aws.Account)"

    ''
    'This script will create:'
    "  1. S3 bucket $bucket for the Terraform state"
    "  2. Monthly budget of $MonthlyBudget USD with emails to $Email"
    '  3. Private image repository cloudops-hub-api'
    '  4. Sign-in for GitHub Actions, one deployment role and one permission limit'
    '  5. GitHub environment aws-dev (main branch only, needs your approval) and 3 GitHub secrets'
    'Nothing here runs by the hour. No server, database or load balancer is created.'
    if ((Read-Host 'Type yes to continue') -ne 'yes') { 'RESULT: STOPPED - nothing was changed'; exit 0 }

    ''
    '==> State bucket'
    if (Test-Native { aws s3api head-bucket --bucket $bucket --expected-bucket-owner $aws.Account }) { 'Already exists' }
    else { Invoke-Checked 'create the bucket' { aws s3api create-bucket --bucket $bucket --output text } }
    Invoke-Checked 'block public access' { aws s3api put-public-access-block --bucket $bucket --public-access-block-configuration 'BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true' }
    Invoke-Checked 'keep old versions' { aws s3api put-bucket-versioning --bucket $bucket --versioning-configuration 'Status=Enabled' }
    Invoke-Checked 'add tags' { aws s3api put-bucket-tagging --bucket $bucket --tagging 'TagSet=[{Key=Project,Value=cloudops-hub},{Key=Environment,Value=shared}]' }
    Use-JsonFile @{
        Version   = '2012-10-17'
        Statement = @(@{
                Sid       = 'EncryptedConnectionsOnly'
                Effect    = 'Deny'
                Principal = '*'
                Action    = 's3:*'
                Resource  = @("arn:aws:s3:::$bucket", "arn:aws:s3:::$bucket/*")
                Condition = @{ Bool = @{ 'aws:SecureTransport' = 'false' } }
            })
    } { param($file) Invoke-Checked 'require encrypted connections' { aws s3api put-bucket-policy --bucket $bucket --policy "file://$file" } }
    Use-JsonFile @{
        Rules = @(@{
                ID                          = 'delete-old-versions'
                Status                      = 'Enabled'
                Filter                      = @{ Prefix = '' }
                NoncurrentVersionExpiration = @{ NoncurrentDays = 30 }
            })
    } { param($file) Invoke-Checked 'delete old versions after 30 days' { aws s3api put-bucket-lifecycle-configuration --bucket $bucket --lifecycle-configuration "file://$file" --output text } }
    'Ready: private, versioned, encrypted'

    ''
    '==> Budget, image repository and GitHub sign-in'
    $env:TF_VAR_alert_email = $Email
    $env:TF_VAR_monthly_budget = "$MonthlyBudget"
    $env:TF_VAR_github_subject = $repository.Subject
    $env:TF_VAR_state_bucket = $bucket
    Push-Location $bootstrap
    try {
        Invoke-Checked 'start Terraform' { terraform init -reconfigure -input=false "-backend-config=bucket=$bucket" }
        # Terraform shows its plan and waits for "yes".
        terraform apply
        if ($LASTEXITCODE -ne 0) { 'RESULT: STOPPED - Terraform did not finish. Read the message above.'; exit 1 }
        $role = terraform output -raw deploy_role_name
        if ($LASTEXITCODE -ne 0) { throw 'Could not read the role name.' }
    }
    finally { Pop-Location }

    ''
    '==> GitHub environment and secrets'
    $path = "repos/$($repository.FullName)/environments/aws-dev"
    Use-JsonFile @{
        wait_timer               = 0
        prevent_self_review      = $false
        reviewers                = @(@{ type = 'User'; id = [long]$repository.OwnerId })
        deployment_branch_policy = @{ protected_branches = $false; custom_branch_policies = $true }
    } { param($file) Invoke-Checked 'create the environment' { gh api --method PUT $path --input $file --silent } }
    $branches = @(gh api "$path/deployment-branch-policies" --jq '.branch_policies[].name')
    if ($LASTEXITCODE -ne 0) { throw 'Could not read the allowed branches.' }
    if ($branches -notcontains 'main') {
        Invoke-Checked 'allow the main branch' { gh api --method POST "$path/deployment-branch-policies" -f name=main --silent }
    }
    # These are not passwords. As secrets they are hidden in the public logs.
    $secrets = @{ AWS_ROLE_ARN = "arn:aws:iam::$($aws.Account):role/$role"; AWS_STATE_BUCKET = $bucket; ALERT_EMAIL = $Email }
    foreach ($name in $secrets.Keys) {
        $value = $secrets[$name]
        Invoke-Checked "save $name" { gh secret set $name --repo $repository.FullName --body $value }
    }
    ''
    'RESULT: READY'
}
catch {
    ''
    "RESULT: FAILED - $($_.Exception.Message)"
    exit 1
}
finally { Restore-Environment }
