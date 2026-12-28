# Security

## Rules for this repository

- No passwords, tokens, access keys, `.env` files, Terraform state or private keys.
- GitHub Actions will sign in to AWS with short-lived OIDC credentials. No AWS access
  keys are stored in GitHub.
- Demo data only. No real personal data.

If a secret is ever committed, revoke it first. Deleting the file is not enough, because
the secret stays in Git history.

## Reporting a problem

Use **Security > Report a vulnerability** on the GitHub repository page. Please do not
open a public issue for a security problem.
