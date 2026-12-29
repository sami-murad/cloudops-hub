# Phase 6: automated checks

Recorded on 29 December 2026 from pull request 4 on GitHub.

The image scan failed twice before it passed. Both findings were real and were fixed, not ignored:

| Run | Finding | Source | Fix |
| --- | --- | --- | --- |
| 1 | 1 high: `CVE-2025-47273` in setuptools 70.3.0 | Bundled inside `pip` in the Python base image | Removed `pip` from the final image |
| 2 | 3 high in BusyBox: `CVE-2026-124747`, `CVE-2026-140044`, `CVE-2026-38754` | Alpine packages in the nginx base image | Installed Alpine's update, 1.37.0-r31 to r35 |
| 3 | None | | |

```text
CI/Backend (pull_request)                      43s
CI/Containers (pull_request)                   1m55s
CI/Frontend (pull_request)                     23s
CI/Secrets and configuration (pull_request)    13s
All checks were successful
```

After the merge, the rule `Protect main` became `active`.
