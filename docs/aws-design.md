# AWS design

This is the design for region `us-east-1`. `dev` exists only while it is needed, see
[Deployment](deployment.md). The code is in
[`infrastructure/terraform`](../infrastructure/terraform/README.md).

## Who can reach what

```mermaid
flowchart LR
  user([Browser]) -->|HTTPS| cf[CloudFront]
  cf -->|signed requests| s3[(S3 bucket<br/>React files)]
  cf -->|"/api/* with a secret header"| alb
  subgraph vpc [VPC 10.20.0.0/16, two zones]
    subgraph pub [Public subnets]
      alb[Load balancer]
      api[API container<br/>Fargate]
    end
    subgraph data [Database subnets, no internet route]
      db[(PostgreSQL)]
    end
    alb -->|port 5000| api -->|port 5432, encrypted| db
  end
  api -->|port 443| aws[ECR, Parameter Store, CloudWatch]
```

Each step accepts traffic only from the step before it:

| Part | Accepts traffic from | How it is enforced |
| --- | --- | --- |
| S3 bucket | This CloudFront distribution | Bucket policy; all public access is blocked |
| Load balancer | CloudFront addresses, and only with the secret header | Security group and a default answer of 403 |
| API | The load balancer | Security group |
| Database | The API | Security group; no public address; no internet route |

In `dev`, the API container has a public address because it needs a way to reach AWS without a paid
NAT Gateway. Nobody can connect to it, because its security group accepts only the load balancer.

## Parts

| Part | Why it is needed | `dev` | `prod` |
| --- | --- | --- | --- |
| VPC, subnets, routes | Separate network in two zones | Free | Free |
| NAT Gateway | Lets private containers reach AWS | None | 2 |
| Load balancer | Health checks and updates without downtime | 1 | 1, with HTTPS |
| ECS Fargate | Runs the API container without servers | 1 task | 2 tasks |
| RDS PostgreSQL | Database with automatic backups | 1 server, 1 day of backups | Standby copy, 14 days |
| Parameter Store | Database password and signing key | No charge for standard parameters | Same |
| S3 and CloudFront | Website files and the public HTTPS address | Small, by use | Own domain |
| CloudWatch and SNS | Logs, 6 alarms, 1 dashboard | Within the free quota | More logs |

`dev` costs about $51 a month if it runs all the time, and `prod` about $144. See
[Costs](costs.md). `prod` is tested code but will not be deployed.

## Permissions

- **ECS start role:** pull one image repository, write to one log group, read two secrets.
- **The API itself:** no AWS permissions, because it does not call AWS.
- **GitHub Actions:** gets a short-lived role after a manual approval. No access keys. See [AWS account](aws-account.md).

## Secrets

The database password and signing key are created while Terraform runs and stored only in Parameter
Store. They are not in the Terraform state. One value is: the header that CloudFront sends to the
load balancer, because CloudFront keeps it in its settings. The state file is therefore private.

## Updates

1. Terraform registers the new image version but does not switch to it.
2. A one-time task updates the database tables.
3. The service starts the new version beside the old one. If it does not become healthy, ECS goes
   back to the old version by itself.

## Known limits

- Without a domain, traffic between CloudFront and the load balancer uses HTTP. Use demo data only.
- The connection to PostgreSQL is encrypted, but the API does not check the server's certificate.
- The API uses the main database user. A separate user with fewer rights would be safer.
- Sign-in limits are counted in each server process, so the real limit is a few times higher.

## Accepted scan findings

Trivy reports three points that this design needs. Each exception is written beside the code.

| Finding | Reason |
| --- | --- |
| The load balancer is public | CloudFront is outside the VPC. Everybody else is refused |
| The load balancer uses HTTP | HTTPS needs a domain. `prod` uses HTTPS |
| The API may connect to any address on port 443 | AWS services have no fixed addresses. Private endpoints are billed every hour |
