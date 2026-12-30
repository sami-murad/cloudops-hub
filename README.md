# CloudOps Hub

[![CI](https://github.com/sami-murad/cloudops-hub/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/sami-murad/cloudops-hub/actions/workflows/ci.yml)

A project and task management application, built to practise the full path from
local development to a tested AWS deployment.

> **Status:** in development. The table below shows what exists today. AWS runs
> only during demonstrations, to save money.

| Phase | Work | Status |
| --- | --- | --- |
| 1 | Development tools | Done ([evidence](docs/evidence/phase-01-environment.md)) |
| 2 | Repository | Done ([evidence](docs/evidence/phase-02-repository.md)) |
| 3 | Flask API, database, authentication | Done ([guide](backend/README.md), [evidence](docs/evidence/phase-03-backend.md)) |
| 4 | React frontend | Done ([guide](frontend/README.md), [evidence](docs/evidence/phase-04-frontend.md)) |
| 5 | Docker and Docker Compose | Done ([guide](docker/README.md), [evidence](docs/evidence/phase-05-docker.md)) |
| 6 | Automated tests and security scans | Done ([guide](docs/ci.md), [evidence](docs/evidence/phase-06-ci.md)) |
| 8 to 9 | AWS design and Terraform code | Done ([design](docs/aws-design.md), [guide](infrastructure/terraform/README.md), [evidence](docs/evidence/phase-08-09-terraform.md)) |
| 7, 10 | AWS account and GitHub OIDC | Done ([guide](docs/aws-account.md), [evidence](docs/evidence/phase-07-10-aws-access.md)) |
| 11 | AWS ECS deployment | In review ([guide](docs/deployment.md)) |
| 13 | Monitoring with Prometheus, Grafana and CloudWatch | In review ([guide](monitoring/README.md)) |
| 14 | Backup, restore and security testing | Planned |
| 15 | Kubernetes with kind and Helm | Planned |
| 16 to 17 | Load and failure tests, release | Planned |

Phase 12 (custom domain) is skipped because the project has no domain.

## Run it locally

With Docker Desktop running, in Windows PowerShell:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\setup-backend.ps1
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\start-app.ps1
```

Then open <http://localhost:8080>. To change the code, use `scripts\dev.ps1` instead. [Windows setup](docs/setup-windows.md) lists the tools you need.

## Planned stack

React, Vite, TypeScript, Flask, PostgreSQL, Docker, Terraform, GitHub Actions,
Amazon ECS Fargate, CloudWatch, Prometheus, Grafana, Kubernetes and Helm.

## Repository

| Folder | Purpose |
| --- | --- |
| `backend/` | Flask REST API |
| `frontend/` | React application |
| `database/` | Local database setup and demo data |
| `docker/` | Image definitions |
| `infrastructure/terraform/` | AWS infrastructure |
| `kubernetes/` | Local cluster and Helm chart |
| `monitoring/` | Prometheus and Grafana |
| `scripts/` | PowerShell commands for Windows |
| `tests/` | Integration, smoke and load tests |
| `docs/` | Guides and recorded evidence |

## Documentation

- [Architecture](docs/architecture.md)
- [Windows setup](docs/setup-windows.md)
- [Backend](backend/README.md)
- [Frontend](frontend/README.md)
- [Docker](docker/README.md)
- [AWS design](docs/aws-design.md)
- [Automated checks](docs/ci.md)
- [Costs](docs/costs.md)
- [Security](SECURITY.md)

## Author

Sami Murad ([sami-murad](https://github.com/sami-murad)). Licensed under [MIT](LICENSE).
