# Phases 7 and 10: AWS account and GitHub access

Recorded on 29 and 30 December 2026.

| Check | Result |
| --- | --- |
| Five GitHub checks on pull request 7 | Passed |
| Command line uses an administrator user with `aws login`, not root and no access key | Yes |
| Account setup | 7 resources created: `Apply complete! Resources: 7 added, 0 changed, 0 destroyed.` |
| Budget emails | First sent to a placeholder address, then corrected: `0 added, 1 changed, 0 destroyed` |
| GitHub run waits for approval | Yes, status `Waiting` |
| [AWS access, run 3](https://github.com/sami-murad/cloudops-hub/actions/runs/52593064929) | `success` |

That run signs in without a stored key, confirms that AWS refuses five forbidden actions (list users,
create an access key, create a disk, use another region, read the state of the account setup), and
confirms that a job outside the `aws-dev` environment cannot sign in.
