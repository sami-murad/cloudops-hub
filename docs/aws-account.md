# AWS account and GitHub access

This connects the project to AWS without storing an access key anywhere.

| Who | How they sign in | What they may do |
| --- | --- | --- |
| You | `aws login` opens the browser. Password and MFA. Temporary credentials | Administrator |
| GitHub Actions | Short-lived token (OIDC). No stored key | Only the `dev` environment of this project |
| Root user | Not used for daily work. MFA is on | Everything |

## Your own user

Do this once in the [AWS console](https://console.aws.amazon.com/), signed in as root:

1. Open your account name (top right) > **Account**. Under **IAM user and role access to Billing
   information**, choose **Edit** and activate it. Without this, only root can create the budget.
2. Open **IAM** > **Users** > **Create user**. Name: `sami-admin`. Allow console access.
3. Choose **Attach policies directly** and select `AdministratorAccess`.
4. Do not create an access key.
5. Sign out. Sign in as `sami-admin`, change the password if asked, then add MFA under
   **Security credentials**.

Then sign in on the computer. Choose the region `us-east-1`:

```powershell
aws login --profile cloudops-hub
```

## Set up

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\setup-aws.ps1 -Email you@example.com
```

| Created | Purpose |
| --- | --- |
| S3 bucket `cloudops-hub-state-<account>` | Terraform state. Private, encrypted, old versions kept for 30 days |
| Budget `cloudops-hub-monthly` | Emails at 20%, 50% and 100% of $10, and when the forecast passes $10 |
| ECR repository `cloudops-hub-api` | API images. Tags cannot be overwritten. Keeps the newest 5 |
| GitHub sign-in and role `cloudops-hub-github-deploy` | Accepts only this repository and its environment `aws-dev` |
| Policy `cloudops-hub-boundary` | The most that a role created by a deployment can ever do |
| GitHub environment `aws-dev` | Accepts only `main`. Every run waits for your approval |

The budget counts costs before credits. Otherwise it would show $0 until the credits were gone.
It sends emails but does not stop anything.

## Limits of the deployment role

It cannot create servers, disks, NAT Gateways, users or access keys. It cannot create a database
larger than `db.t4g.micro`, use another region, or read the state of the account setup. Roles that
it creates must carry the permission limit, so it cannot give itself more rights.

It can still manage networks, load balancers, databases, containers and CloudFront distributions
that belong to other projects in the same account. AWS cannot limit all of these by name. For a
company, use a separate AWS account.

## Prove that it works

Open **Actions** > **AWS access** > **Run workflow**, then approve the run. The workflow signs in,
tries five forbidden actions, and confirms that AWS refuses a job outside the environment. It
creates nothing.

## Remove everything

Delete the `dev` environment first. The script checks this, shows the list and asks twice:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\remove-aws.ps1
```

Sign out of AWS on this computer with `aws logout --profile cloudops-hub`.
