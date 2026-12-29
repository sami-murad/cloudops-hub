# Deployment

Two GitHub workflows control the `dev` environment on AWS. Both start only by hand and wait for your
approval. Nothing is deployed automatically when code reaches `main`.

| Workflow | What it does | Cost |
| --- | --- | --- |
| **Deploy** | Creates or updates the application | About $0.07 an hour until it is deleted |
| **Delete environment** | Deletes the application and all its data | Stops the hourly cost |

See [Costs](costs.md) for the details.

## Deploy

1. **Actions** > **Deploy** > **Run workflow** on `main`.
2. Open the run > **Review deployments** > `aws-dev` > **Approve and deploy**.
3. The run summary shows the address of the website.

What happens, in this order:

1. Build the API image and the website. Stop if the image has a serious vulnerability with a fix.
2. Sign in to AWS and store the image with the commit as its tag.
3. Plan the infrastructure. Stop if the plan would delete the database or the website files.
4. Create or update the infrastructure.
5. Update the database tables in a one-time task. If it fails, the API stays on the old version.
6. Start the new version beside the old one. If it is not healthy, ECS goes back by itself.
7. Upload the website.
8. Test the real address: pages, API, security headers, sign-up and a project in a browser.

If a run fails, read the error and run it again. It continues where it stopped. **Resources that were
already created keep costing money**, so delete the environment if you stop working on the problem.

AWS sends one email to confirm the alarm address. Open its link, otherwise alarms are not delivered.

The browser test creates two test accounts. Use demo data only, because without a domain the
connection between CloudFront and the load balancer is not encrypted.

## Go back to an older version

ECS does this by itself when a new version is unhealthy. If a healthy version has a mistake, revert
the commit in a pull request and deploy again.

## Delete

1. **Actions** > **Delete environment** > **Run workflow**. Type `delete dev`.
2. Approve the run in the same way.
3. The last step asks AWS what is left. It must end with `RESULT: NOTHING LEFT`.

All accounts, projects and database backups are deleted. The images, the Terraform state and the
account setup stay, and cost a few cents a month at most.

If the workflow cannot delete everything, use your own AWS user:

```powershell
aws login --profile cloudops-hub
$env:AWS_PROFILE = 'cloudops-hub'
$account = aws sts get-caller-identity --query Account --output text
cd infrastructure\terraform\environments\dev
terraform init -reconfigure "-backend-config=bucket=cloudops-hub-state-$account"
terraform destroy "-var=image=000000000000.dkr.ecr.us-east-1.amazonaws.com/cloudops-hub-api:deleting"
```
