# Phase 5: Docker

Recorded on 29 December 2026 on Windows 11 with Docker 29.6.2. Selected lines from the real
output of `scripts/test-containers.ps1`:

```text
PASS  api does not run as root (user 10001)
PASS  api cannot change its own files
PASS  web does not run as root (user 101)
PASS  web cannot change its own files
PASS  web can reach the API
PASS  web cannot reach the database
PASS  the API image contains no secrets or tests
PASS  a page address opens directly
PASS  security headers are sent
PASS  the API answers through the web server
PASS  a user can sign up, plan a project and sign out
PASS  everything is healthy again after a restart
PASS  data is kept (2 accounts before, 2 after)
RESULT: PASSED
```

| Container | Image size | Memory used | Memory limit |
| --- | --- | --- | --- |
| `api` | 264 MB | 180 MB | 256 MB |
| `web` | 91.1 MB | 5 MB | 64 MB |
| `db` | not measured | 26 MB | 256 MB |

Memory was measured once with `docker stats`, shortly after the start and without load.
