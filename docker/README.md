# Docker

The complete application in containers. Run the commands from the repository's main folder in
Windows PowerShell, with Docker Desktop running and
[the backend set up](../backend/README.md) (it creates `.env`).

## Start and stop

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\start-app.ps1
docker compose stop
```

Open <http://localhost:8080>. The containers use the same database as `scripts\dev.ps1`, so you see
the same projects. Create the first administrator with:

```powershell
docker compose exec api python -m flask create-admin
```

## Test

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\test-containers.ps1
```

This starts a separate copy on port 8081, tests it in a real browser, restarts it, and deletes that
copy. It does not touch your own data. On a computer with 8 GB of RAM, run `docker compose stop`
first.

## Containers

| Name | Purpose | Reachable from |
| --- | --- | --- |
| `web` | nginx: serves React and passes `/api` on | Your browser, port 8080 |
| `api` | Flask with gunicorn | `web` only |
| `migrate` | Updates the database tables once, then stops | Nothing |
| `db` | PostgreSQL 17 | `api`, and this computer on port 5433 |
| `prometheus`, `grafana` | Optional, see [Monitoring](../monitoring/README.md) | This computer, ports 9090 and 3030 |

`migrate` showing `Exited (0)` is correct. If it fails, the API does not start.

## Security

- `web` and `api` run as normal users, with a read-only disk and no Linux capabilities.
- `web` and `db` share no network, so a fault in the web server does not expose the database.
- Secrets arrive as environment variables when a container starts. They are never in an image.
- Python packages are checked against the hashes in `requirements.txt`. npm uses its lock file.
- A Content Security Policy lets the browser load scripts and styles only from this application.

## Useful commands

```powershell
docker compose ps
docker compose logs --follow api
docker compose up --build --detach --wait
docker builder prune
```

`docker builder prune` frees disk space by deleting saved build steps for **all** your Docker
projects. The next build of each one is slower.

**Do not** use `docker compose down --volumes` unless you want to delete all local data.
