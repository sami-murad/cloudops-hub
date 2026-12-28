# Database

PostgreSQL 17 runs in Docker for local development. It listens only on this computer, on the
port set by `DB_PORT` in `.env` (5433 by default).

- `init/` runs once, when the database volume is first created. It adds the test database.
- Tables are created by the migrations in `backend/migrations/`.
