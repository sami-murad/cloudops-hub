# Backend

Flask REST API with PostgreSQL. Run every command in Windows PowerShell from the
repository's main folder, with Docker Desktop running.

## Set up and test

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\setup-backend.ps1
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\test-backend.ps1
```

## Run

```powershell
cd backend
.\.venv\Scripts\python.exe -m flask create-admin
.\.venv\Scripts\python.exe -m flask run --debug
```

- API documentation: <http://127.0.0.1:5000/api/docs>
- Press `Ctrl+C` to stop the API. `docker compose stop` stops PostgreSQL and keeps its data.

## Endpoints

| Method | Path | Access |
| --- | --- | --- |
| GET | `/health` | Public. The process is running |
| GET | `/ready` | Public. The database is reachable |
| POST | `/api/auth/register`, `/login`, `/refresh`, `/logout` | Public |
| GET | `/api/auth/me` | Signed in |
| GET, POST | `/api/projects` | Signed in |
| GET, PATCH, DELETE | `/api/projects/{id}` | Owner or administrator |
| GET, POST | `/api/projects/{id}/tasks` | Owner or administrator |
| GET, PATCH, DELETE | `/api/tasks/{id}` | Owner or administrator |
| GET | `/api/stats` | Signed in |
| GET, PATCH | `/api/users`, `/api/users/{id}` | Administrator |

Administrators can add `?scope=all` to the project list and statistics.

## Security design

- Passwords are hashed with Argon2id.
- Access tokens last 15 minutes. Refresh tokens work once and are kept in an HttpOnly,
  SameSite=Strict cookie. Using an old one ends the session.
- After sign-out, an access token that was already issued still works until it expires.
  Deactivating an account blocks it at once.
- Data that a user may not see returns 404, the same as data that does not exist.
- Rate limits are counted per process. Several processes each keep their own count.
- Logs contain no request bodies, headers or query strings.

## Change the database

Edit the models, create a migration, and read the generated file before using it:

```powershell
cd backend
.\.venv\Scripts\python.exe -m flask db migrate -m "describe the change"
.\.venv\Scripts\python.exe -m flask db upgrade
```

`flask db downgrade` undoes the last migration. Undoing the first one deletes all tables.

## Change a dependency

Edit `pyproject.toml`, then create both lock files again with [uv](https://docs.astral.sh/uv/):

```powershell
cd backend
uv pip compile --universal --python-version 3.14 --generate-hashes --no-header pyproject.toml -o requirements.txt
uv pip compile --universal --python-version 3.14 --generate-hashes --no-header --group dev -c requirements.txt pyproject.toml -o requirements-dev.txt
```

## Problems

| Message | Fix |
| --- | --- |
| `Check Docker failed` | Start Docker Desktop and wait until it is running |
| `port is already allocated` | Change `DB_PORT` in `.env`, for example to 5434 |
| `password authentication failed` | The database was created with an older `.env`. Put the old password back, or reset the database |
| `database "cloudops_test" does not exist` | Run `docker compose exec db createdb -U cloudops cloudops_test` |

**Reset the database.** This permanently deletes all local CloudOps Hub data:
`docker compose down --volumes`, then run the setup script again.
