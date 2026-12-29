# Costs

Local development costs $0. The application costs money only between a run of **Deploy** and a run of
**Delete environment**. See [Deployment](deployment.md).

The [account setup](aws-account.md) has no hourly cost. The budget and the GitHub sign-in are free.
The state bucket holds a few kilobytes, which costs less than $0.01 a month. Stored images cost
about $0.10 per GB and month after the first deployment.

These are estimates in USD for US East (N. Virginia), checked on 30 December 2026 with 730
hours in a month. Check current prices again before every deployment.

| Component | Hourly rate | `dev` per month |
| --- | --- | --- |
| Application Load Balancer | 0.0225 | 16.43 |
| Load balancer capacity (0.1 LCU) | 0.0008 | 0.58 |
| Fargate task, 0.25 vCPU and 0.5 GB | 0.01234 | 9.01 |
| RDS db.t4g.micro, Single-AZ | 0.016 | 11.68 |
| RDS storage, 20 GB | 0.115 per GB-month | 2.30 |
| Public IPv4, 3 addresses | 0.015 | 10.95 |
| ECR, 1 GB | 0.10 per GB-month | 0.10 |
| **Total** | **about 0.07** | **51.05** |

- An 8-hour session costs about $0.56.
- The load balancer is billed for every started hour.
- The RDS rates come from several independent lists that quote the AWS price list of November and
  December 2026. The [AWS Pricing Calculator](https://calculator.aws/) shows the current rate.
- Tax, data transfer, S3 and CloudFront usage are not included.
- A budget sends alerts. It does not stop spending. Destroying resources does.

Sources: [load balancer](https://aws.amazon.com/elasticloadbalancing/pricing/),
[Fargate](https://aws.amazon.com/fargate/pricing/),
[public IPv4](https://aws.amazon.com/vpc/pricing/),
[ECR](https://aws.amazon.com/ecr/pricing/).
