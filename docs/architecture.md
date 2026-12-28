# Architecture

This is the design. The README shows which parts exist.

```mermaid
flowchart LR
  dev[GitHub repository] --> ci[GitHub Actions<br/>tests and scans]
  ci -->|OIDC, short-lived role| aws[AWS]
  ci -->|image| ecr[ECR]
  ci -->|React build| s3[S3, private]
  user[Browser] -->|HTTPS| cf[CloudFront]
  cf --> s3
  cf -->|/api| alb[Load balancer]
  subgraph vpc [AWS VPC, two zones]
    alb --> ecs[ECS Fargate<br/>Flask API]
    ecs --> rds[(RDS PostgreSQL<br/>private subnets)]
  end
  ecr --> ecs
  ssm[Parameter Store] --> ecs
  ecs --> cw[CloudWatch]
```

## Main decisions

| Decision | Reason | Trade-off |
| --- | --- | --- |
| React on S3 and CloudFront | No extra container to pay for | Docker Compose serves it with nginx instead |
| Fargate in public subnets for `dev` | Avoids a NAT Gateway | Tasks have a public IP. Inbound traffic is allowed only from the load balancer |
| `prod` is validated and planned, not applied | Shows the design without the cost | It is not a tested deployment |
| Prometheus and Grafana run locally | No extra AWS cost | CloudWatch is the only cloud monitoring |
| Parameter Store for secrets | Standard parameters have no charge | No built-in rotation |

## Known limit

Without a custom domain, traffic from CloudFront to the load balancer uses HTTP. The AWS
version must hold demo data only.
