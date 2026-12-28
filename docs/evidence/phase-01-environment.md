# Phase 1: environment check

Recorded on 28 December 2026 at 15:38 (Asia/Karachi). Selected lines from the real output
of `check-environment.ps1`:

```text
OK     Windows            Microsoft Windows 11 Pro, build 26200, 64-bit
OK     Git                git version 2.55.0.windows.5
OK     Python             Python 3.14.11
OK     Node.js            v24.22.3
OK     npm                12.2.1
OK     GitHub CLI         gh version 2.108.0 (2026-12-16)
OK     Docker CLI         Docker version 29.6.2, build dfc4efb
OK     Docker Compose     Docker Compose version v5.3.1
OK     Terraform          Terraform v1.17.3
OK     AWS CLI            aws-cli/2.44.8 Python/3.14.10 Windows/11 exe/AMD64
OK     WSL                WSL version: 2.6.1.0
OK     Docker engine      running, 29.6.2 linux
WARN   5432               in use by wslrelay (needed for PostgreSQL)
```

`docker run --rm hello-world` also completed and printed `Hello from Docker!`.

**Result:** passed. Port 5432 was already in use, so this project uses port 5433 for
PostgreSQL on the development computer.
