# Monitoring

| Where | Numbers | Alerts |
| --- | --- | --- |
| This computer | Prometheus collects, Grafana shows | On the Prometheus **Alerts** page |
| AWS | CloudWatch | By email |

Both are defined in the repository. Nothing is set up by hand.

## On this computer

With Docker Desktop running, in Windows PowerShell:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\start-monitoring.ps1
```

| Page | Address |
| --- | --- |
| Dashboard | <http://localhost:3030> |
| Alerts | <http://localhost:9090/alerts> |

Use the application for a minute, then look at the dashboard. Stop everything with
`docker compose --profile monitoring stop`. A normal `docker compose stop` leaves Prometheus and
Grafana running.

The numbers are kept for 7 days. It costs nothing.

## Test

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\test-monitoring.ps1
```

This starts a separate copy, checks that 20 requests are counted exactly, loads every chart through
Grafana, stops the database of the copy, waits for the alert, and starts it again. GitHub runs the
same test for every pull request. On a computer with 8 GB of RAM, stop the application first.

## Alerts

| Alert | Meaning | Starts after |
| --- | --- | --- |
| `ApiDown` | The API does not answer | 1 minute |
| `DatabaseDown` | The API cannot reach the database | 1 minute |
| `ManyServerErrors` | More than 5% of the requests fail, and more than 5 in 5 minutes | 2 minutes |
| `SlowAnswers` | 5% of the requests take longer than one second | 5 minutes |

`prometheus/alerts.test.yml` tests the rules with invented numbers, including cases that must
**not** cause an alert.

## Design decisions

- **`/metrics` is off by default** and is on only in Docker Compose. The web server passes on only
  `/api`, so it cannot be opened from outside.
- **No personal data.** The numbers contain address patterns such as
  `/api/projects/<uuid:project_id>`, never IDs or users.
- **Several processes.** Each API process counts its own requests. They share files in memory, so the
  total is correct whichever process answers.
- **Grafana has no password** because nobody can sign in. It listens only on this computer, and
  visitors can only look.
- Prometheus and Grafana share no network with the database.

## On AWS

Terraform creates 6 CloudWatch alarms and a dashboard with 4 charts, see
[`modules/monitoring`](../infrastructure/terraform/modules/monitoring/main.tf). They fit in the free
quota. Prometheus does not run on AWS, because it would need another container that is billed all the
time.
