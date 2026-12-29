# Terraform

The design is explained in [AWS design](../../docs/aws-design.md).

> **Do not run `terraform apply` yet.** The AWS account setup, state storage and cost approval come
> in Phases 7, 10 and 11.

## Check the code

This needs no AWS account and creates nothing:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\test-terraform.ps1
```

## Folders

| Folder | Content |
| --- | --- |
| `environments/dev` | Low-cost version that can be deployed and deleted |
| `environments/prod` | Tested design with redundancy. Not deployed |
| `modules/stack` | The complete application. Both environments use it, so they cannot drift apart |
| `modules/network` | VPC, subnets, routes, optional NAT |
| `modules/secrets` | Password and signing key in Parameter Store |
| `modules/database` | RDS PostgreSQL |
| `modules/api` | Load balancer, ECS Fargate, permissions |
| `modules/frontend` | S3 and CloudFront |
| `modules/monitoring` | Alarms, dashboard, error counter |

## Rules

- Commit `.terraform.lock.hcl` in both environments. It fixes the exact provider version.
- Never commit `terraform.tfvars`, plan files or state files. Git ignores them.
- Never change AWS resources by hand. Terraform would undo the change or fail.
