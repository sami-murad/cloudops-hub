# CloudOps Hub - remove everything that setup-aws.ps1 created.
#   powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\remove-aws.ps1
# Delete the dev environment first. This script checks that and stops if anything is left.

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$bootstrap = Join-Path (Join-Path (Join-Path $root 'infrastructure') 'terraform') 'bootstrap'
. (Join-Path $PSScriptRoot 'aws-common.ps1')

try {
    $aws = Connect-Aws
    $repository = Get-GitHubRepository $root
    $bucket = "cloudops-hub-state-$($aws.Account)"

    if (-not (Test-Native { aws s3api head-bucket --bucket $bucket --expected-bucket-owner $aws.Account })) {
        throw "Bucket $bucket was not found, or you may not open it. Nothing was changed."
    }

    # Without the state file, Terraform could no longer find and delete the dev environment.
    $copy = [IO.Path]::GetTempFileName()
    try {
        $keys = aws s3api list-objects-v2 --bucket $bucket --prefix 'dev/' --query 'Contents[].Key' --output json
        if ($LASTEXITCODE -ne 0) { throw 'Could not read the state bucket.' }
        if (($keys -join '') -like '*dev/terraform.tfstate"*') {
            Invoke-Checked 'read the dev state' { aws s3api get-object --bucket $bucket --key 'dev/terraform.tfstate' $copy --output text }
            $state = Get-Content $copy -Raw | ConvertFrom-Json
            $left = @($state.resources | Where-Object { $_.mode -eq 'managed' })
            if ($left.Count -gt 0) { throw "The dev environment still has $($left.Count) resources. Delete it first." }
        }
    }
    finally { Remove-Item $copy -Force }

    ''
    'This deletes the budget, all API images, the GitHub sign-in and the deployment role.'
    'Terraform now shows the list and asks for your confirmation.'
    $env:TF_VAR_alert_email = 'unused@example.com'
    $env:TF_VAR_github_subject = $repository.Subject
    $env:TF_VAR_state_bucket = $bucket
    Push-Location $bootstrap
    try {
        Invoke-Checked 'start Terraform' { terraform init -reconfigure -input=false "-backend-config=bucket=$bucket" }
        terraform destroy
        if ($LASTEXITCODE -ne 0) { 'RESULT: STOPPED - Terraform did not finish. The state bucket was kept.'; exit 1 }
    }
    finally { Pop-Location }

    ''
    "The last step deletes bucket $bucket with the complete Terraform history. This cannot be undone."
    if ((Read-Host 'Type delete to continue') -ne 'delete') { 'RESULT: STOPPED - only the state bucket is left'; exit 0 }
    while ($true) {
        $page = aws s3api list-object-versions --bucket $bucket --max-items 500 --output json
        if ($LASTEXITCODE -ne 0) { throw 'Could not list the files in the bucket.' }
        $page = ($page -join "`n") | ConvertFrom-Json
        $objects = @(@($page.Versions) + @($page.DeleteMarkers) | Where-Object { $_ } | ForEach-Object { @{ Key = $_.Key; VersionId = $_.VersionId } })
        if ($objects.Count -eq 0) { break }
        Use-JsonFile @{ Objects = $objects; Quiet = $true } {
            param($file) Invoke-Checked 'empty the bucket' { aws s3api delete-objects --bucket $bucket --delete "file://$file" --output text }
        }
    }
    Invoke-Checked 'delete the bucket' { aws s3api delete-bucket --bucket $bucket }

    ''
    '==> GitHub'
    foreach ($name in 'AWS_ROLE_ARN', 'AWS_STATE_BUCKET', 'ALERT_EMAIL') {
        if (Test-Native { gh secret delete $name --repo $repository.FullName }) { "Deleted secret $name" }
    }

    ''
    '==> Check'
    $left = @()
    if (Test-Native { aws s3api head-bucket --bucket $bucket }) { $left += 'state bucket' }
    if (Test-Native { aws ecr describe-repositories --repository-names cloudops-hub-api }) { $left += 'image repository' }
    if (Test-Native { aws iam get-role --role-name cloudops-hub-github-deploy }) { $left += 'deployment role' }
    if (Test-Native { aws budgets describe-budget --account-id $aws.Account --budget-name cloudops-hub-monthly }) { $left += 'budget' }
    if ($left.Count -gt 0) { throw "Still there: $($left -join ', ')" }
    'RESULT: REMOVED - check the AWS bill again tomorrow, because it is updated with a delay'
}
catch {
    ''
    "RESULT: FAILED - $($_.Exception.Message)"
    exit 1
}
finally { Restore-Environment }
