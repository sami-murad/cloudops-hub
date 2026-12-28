# Phase 3: backend

Recorded on 28 December 2026 on Windows 11 with Python 3.14.11. Selected lines from the real
output:

```text
Image postgres:17-alpine     Pulled
Container cloudops-hub-db-1  Healthy
Running upgrade  -> 0001, create users, projects, tasks and refresh tokens
RESULT: BACKEND READY

==> Lint
All checks passed!
==> Format
41 files already formatted
==> Tests and coverage
Required test coverage of 90.0% reached. Total coverage: 98.90%
69 passed in 11.95s
==> Known vulnerabilities
No known vulnerabilities found
RESULT: PASSED
```

The tests apply every migration, undo it, and apply it again.
