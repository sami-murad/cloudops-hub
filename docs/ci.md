# Automated checks

GitHub Actions runs [`ci.yml`](../.github/workflows/ci.yml) on every pull request, on every change
to `main`, and once a week. It is free, because the repository is public and uses standard runners.

| Job | What it checks |
| --- | --- |
| Backend | Lint, format, tests on PostgreSQL 17, coverage of at least 90%, vulnerable packages |
| Frontend | Lint, format, types, build, component tests, vulnerable packages |
| Secrets and configuration | Secrets in the whole Git history, workflow mistakes, unsafe Docker and Terraform settings |
| Infrastructure | Terraform format, validation and tests, without an AWS account |
| Containers | Builds the images, runs `scripts/test-containers.ps1`, scans both images with Trivy |

## Safety

- This workflow can only read the code. It uses no secrets and has no access to AWS. A separate
  workflow signs in to AWS after a manual approval. See [AWS account](aws-account.md).
- Actions are pinned to a full commit, and scanners to a checksum. A replaced tag or download
  cannot run. This happened to the official Trivy action in March 2026.
- Dependabot opens grouped update requests once a month, after new releases are a week old.

## Protection of `main`

[`ruleset-main.json`](../.github/ruleset-main.json) defines the rule: changes reach `main` only
through a pull request, all five jobs must pass, and nobody can delete the branch or rewrite its
history. No second person has to approve, because this project has one developer. Create the rule
once:

```powershell
gh api -X POST "repos/{owner}/{repo}/rulesets" --input .github/ruleset-main.json
```

After changing the file, update the existing rule:

```powershell
$id = gh api "repos/{owner}/{repo}/rulesets" --jq ".[0].id"
gh api -X PUT "repos/{owner}/{repo}/rulesets/$id" --input .github/ruleset-main.json
```

To pause it, open **Settings > Rules > Rulesets** on GitHub.

## When a check fails

1. Open the pull request and select **Details** beside the red check.
2. Read the first failed step.
3. Run the matching script on your computer: `test-backend.ps1`, `test-frontend.ps1` or
   `test-containers.ps1`.

If the image scan fails without a change from you, a new fixable vulnerability was published. Run
the workflow again first, because the base image may already be repaired. Otherwise, update the
affected package.
