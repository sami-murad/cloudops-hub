# Phases 8 and 9: AWS design and Terraform

Recorded on 29 December 2026 with Terraform 1.17.3 on Windows, and from pull request 6 on GitHub.
No AWS resource was created.

| Check | Result |
| --- | --- |
| Format and validation of `dev` and `prod` | Passed |
| Tests of module `network` | 2 passed |
| Tests of module `api` | 4 passed |
| Tests of module `stack` | 4 passed |
| Five GitHub checks on pull request 6 | Passed |

The infrastructure check failed twice before it passed:

| Run | Cause | Fix |
| --- | --- | --- |
| 1 | Terraform on Linux added its checksum to the lock file from Windows, and the check treated every change as an error | Tried a read-only lock file |
| 2 | With a read-only lock file, validation rejected the provider on Linux | Normal start, followed by a check that the locked versions did not change |
| 3 | None | |
