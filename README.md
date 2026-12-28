# CloudOps Hub

A project and task management application, built to practise the full path from
local development to a tested AWS deployment.

> **Status:** in development. The table below shows what exists today. Nothing is
> deployed to AWS yet.

| Phase | Work | Status |
| --- | --- | --- |
| 1 | Development tools | Done ([evidence](docs/evidence/phase-01-environment.md)) |
| 2 | Repository | Done ([evidence](docs/evidence/phase-02-repository.md)) |
| 3 | Flask API, database, authentication | In review ([guide](backend/README.md)) |
| 4 | React frontend | Planned |
| 5 | Docker and Docker Compose | Planned |
| 6 | Automated tests and security scans | Planned |
| 7 to 11 | Terraform, GitHub OIDC, AWS ECS deployment | Planned |
| 13 to 14 | Monitoring, backup and restore | Planned |
| 15 | Kubernetes with kind and Helm | Planned |
| 16 to 17 | Load and failure tests, release | Planned |

Phase 12 (custom domain) is skipped because the project has no domain.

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
- [Costs](docs/costs.md)
- [Security](SECURITY.md)

## License

[MIT](LICENSE)
