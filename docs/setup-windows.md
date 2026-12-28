# Windows setup

Run these commands in Windows PowerShell.

## Tools

| Tool | Minimum | Install |
| --- | --- | --- |
| Git | 2.40 | `winget install --id Git.Git -e` |
| Python | 3.14 | `winget install --id Python.Python.3.14 -e` |
| Node.js | 24 | Node.js 24 LTS from <https://nodejs.org/> |
| Docker Desktop | Compose 2.20 | <https://docs.docker.com/desktop/setup/install/windows-install/> |
| GitHub CLI | 2.0 | `winget install --id GitHub.cli -e` |
| Terraform | 1.11 | `winget install --id Hashicorp.Terraform -e` |
| AWS CLI | 2.0 | `winget install --id Amazon.AWSCLI -e` |

Open a new PowerShell window after installing, so it can find the new tools.

## Check your computer

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\check-environment.ps1
```

The script is read-only. A `MISS` or `OLD` line names the tool to install.

## Computers with 8 GB of RAM

Create `%UserProfile%\.wslconfig` with this content, then run `wsl --shutdown` and start
Docker Desktop again:

```ini
[wsl2]
memory=3GB
processors=4
swap=4GB
```

Do not run Docker Compose, the monitoring tools and Kubernetes at the same time.

## Project location

Keep the project outside OneDrive, for example in `C:\dev\cloudops-hub`. OneDrive can lock
files while Node.js, Python or Git is using them.
