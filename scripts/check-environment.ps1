# CloudOps Hub - Phase 1 environment inspection
# Path in repository: scripts/check-environment.ps1
# Compatible with Windows PowerShell 5.1.
# READ-ONLY: installs nothing, changes nothing, sends nothing over the network.
# Prints no credentials, e-mail addresses, user names or computer names.

$ErrorActionPreference = 'Continue'
$env:WSL_UTF8 = '1'
$missing = New-Object System.Collections.ArrayList

function Write-Row {
    param([string]$Status, [string]$Name, [string]$Detail)
    '{0,-6} {1,-18} {2}' -f $Status, $Name, $Detail
}

function Invoke-Tool {
    # Runs a native command and returns its exit code and first non-empty line.
    param([string]$Command, [string[]]$Arguments)
    $result = @{ Found = $false; Code = -1; Line = '' }
    $cmd = Get-Command -Name $Command -CommandType Application -ErrorAction SilentlyContinue |
        Select-Object -First 1
    if (-not $cmd) { return $result }
    $result.Found = $true
    try {
        $raw = & $cmd.Source @Arguments 2>&1
        $result.Code = $LASTEXITCODE
        foreach ($item in $raw) {
            $text = ([string]$item).Replace([string][char]0, '').Trim()
            if ($text) { $result.Line = $text; break }
        }
    }
    catch {
        $result.Line = 'could not be started'
    }
    return $result
}

function Test-Tool {
    param(
        [string]$Name,
        [string]$Command,
        [string[]]$Arguments,
        [version]$Minimum,
        [string]$WingetId,
        [bool]$Required = $true
    )
    $r = Invoke-Tool -Command $Command -Arguments $Arguments
    if ($r.Found -and $r.Code -eq 0) {
        $status = 'OK'
        $detail = $r.Line
        if ($Minimum -and $r.Line -match '(\d+\.\d+(\.\d+)?)') {
            if ([version]$Matches[1] -lt $Minimum) {
                $status = 'OLD'
                $detail = "$($r.Line)  (need $Minimum or newer)"
                [void]$missing.Add("$Name -> $WingetId")
            }
        }
        Write-Row $status $Name $detail
        return
    }
    if ($Required) {
        $detail = 'not found'
        if ($r.Found) { $detail = 'found, but it does not run' }
        Write-Row 'MISS' $Name $detail
        [void]$missing.Add("$Name -> $WingetId")
    }
    else {
        Write-Row 'LATER' $Name 'not installed (not needed until Phase 15)'
    }
}

'=== CloudOps Hub environment report ==='
"Generated: $(Get-Date -Format 'yyyy-MM-dd HH:mm')"

''
'--- Computer ---'
try {
    $os = Get-CimInstance Win32_OperatingSystem -ErrorAction Stop
    $cs = Get-CimInstance Win32_ComputerSystem -ErrorAction Stop
    $cpu = Get-CimInstance Win32_Processor -ErrorAction Stop | Select-Object -First 1

    $build = [int]$os.BuildNumber
    $osStatus = 'WARN'
    if ($build -eq 19045 -or $build -ge 22631) { $osStatus = 'OK' }
    Write-Row $osStatus 'Windows' "$($os.Caption), build $build, $($os.OSArchitecture)"

    $ram = [math]::Round($cs.TotalPhysicalMemory / 1GB, 1)
    $ramStatus = 'OK'
    if ($ram -lt 7.5) { $ramStatus = 'WARN' }
    Write-Row $ramStatus 'RAM' "$ram GB total, $([math]::Round($os.FreePhysicalMemory / 1MB, 1)) GB free"
    Write-Row 'INFO' 'CPU' "$($cpu.Name.Trim()), $($cpu.NumberOfLogicalProcessors) threads"

    # When a hypervisor is already running, the firmware flag can read False, so test both.
    $virtual = $cs.HypervisorPresent -or $cpu.VirtualizationFirmwareEnabled
    $virtualStatus = 'WARN'
    if ($virtual) { $virtualStatus = 'OK' }
    Write-Row $virtualStatus 'Virtualization' "enabled: $virtual"

    $disk = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$env:SystemDrive'" -ErrorAction Stop
    $free = [math]::Round($disk.FreeSpace / 1GB, 1)
    $diskStatus = 'OK'
    if ($free -lt 30) { $diskStatus = 'WARN' }
    Write-Row $diskStatus 'Disk' "$free GB free on $env:SystemDrive (30 GB or more recommended)"
}
catch {
    Write-Row 'WARN' 'Computer' "could not read system information: $($_.Exception.Message)"
}

''
'--- PowerShell ---'
Write-Row 'INFO' 'PowerShell' "$($PSVersionTable.PSVersion)"
try {
    $policy = Get-ExecutionPolicy -Scope CurrentUser -ErrorAction Stop
    Write-Row 'INFO' 'Script policy' "current user: $policy"
}
catch {
    Write-Row 'WARN' 'Script policy' 'could not be read'
}

''
'--- Required tools ---'
Test-Tool 'winget' 'winget' @('--version') $null 'App Installer from Microsoft Store'
Test-Tool 'Git' 'git' @('--version') '2.40' 'Git.Git'
Test-Tool 'Python 3.14' 'py' @('-3.14', '--version') '3.14' 'Python.Python.3.14'
Test-Tool 'Node.js' 'node' @('--version') '24.0' 'OpenJS.NodeJS.LTS'
Test-Tool 'npm' 'npm.cmd' @('--version') $null 'comes with Node.js'
Test-Tool 'VS Code' 'code.cmd' @('--version') $null 'Microsoft.VisualStudioCode'
Test-Tool 'GitHub CLI' 'gh' @('--version') $null 'GitHub.cli'
Test-Tool 'Docker CLI' 'docker' @('--version') $null 'Docker.DockerDesktop'
Test-Tool 'Docker Compose' 'docker' @('compose', 'version') '2.20' 'comes with Docker Desktop'
Test-Tool 'Terraform' 'terraform' @('version') '1.11' 'Hashicorp.Terraform'
Test-Tool 'AWS CLI' 'aws' @('--version') '2.0' 'Amazon.AWSCLI'

''
'--- Tools for Phase 15 ---'
Test-Tool 'kubectl' 'kubectl' @('version', '--client') $null 'Kubernetes.kubectl' $false
Test-Tool 'kind' 'kind' @('version') $null 'Kubernetes.kind' $false
Test-Tool 'Helm' 'helm' @('version', '--short') $null 'Helm.Helm' $false

''
'--- Other Python versions ---'
if (Get-Command py -CommandType Application -ErrorAction SilentlyContinue) {
    $versions = & py -0 2>&1 | ForEach-Object { ([string]$_).Trim() } | Where-Object { $_ }
    foreach ($v in $versions) { Write-Row 'INFO' 'py launcher' $v }
}
else {
    Write-Row 'INFO' 'py launcher' 'not installed'
}

''
'--- WSL 2 and the Docker engine ---'
$wsl = Invoke-Tool -Command 'wsl.exe' -Arguments @('--version')
if ($wsl.Found -and $wsl.Code -eq 0) { Write-Row 'OK' 'WSL' $wsl.Line }
else { Write-Row 'MISS' 'WSL' 'not installed, or too old to report a version' }

$engine = Invoke-Tool -Command 'docker' -Arguments @('info', '--format', '{{.ServerVersion}} {{.OSType}}')
if (-not $engine.Found) { Write-Row 'MISS' 'Docker engine' 'Docker is not installed' }
elseif ($engine.Code -eq 0) { Write-Row 'OK' 'Docker engine' "running, $($engine.Line)" }
else { Write-Row 'WARN' 'Docker engine' 'not running (start Docker Desktop, then run this again)' }

''
'--- Configuration (values are hidden) ---'
foreach ($key in 'user.name', 'user.email') {
    $g = Invoke-Tool -Command 'git' -Arguments @('config', '--global', '--get', $key)
    if ($g.Code -eq 0 -and $g.Line) { Write-Row 'OK' "git $key" 'set' }
    else { Write-Row 'TODO' "git $key" 'not set (we do this in Phase 2)' }
}
if ($HOME -and (Test-Path (Join-Path $HOME '.aws\credentials'))) {
    Write-Row 'WARN' 'AWS key file' 'exists (we review it in Phase 7; do not share it)'
}
else {
    Write-Row 'OK' 'AWS key file' 'none'
}
$desktop = [Environment]::GetFolderPath('Desktop')
if ($desktop -like '*OneDrive*') {
    Write-Row 'WARN' 'OneDrive' 'syncs your Desktop, so keep the project outside it'
}
else {
    Write-Row 'OK' 'OneDrive' 'does not sync your Desktop'
}

''
'--- Ports this project uses ---'
$ports = [ordered]@{
    5000 = 'Flask API'; 5173 = 'Vite'; 5433 = 'PostgreSQL'
    8080 = 'web container'; 3000 = 'Grafana'; 9090 = 'Prometheus'
}
foreach ($entry in $ports.GetEnumerator()) {
    $label = "$($entry.Key)"
    try {
        $listener = Get-NetTCPConnection -State Listen -ErrorAction Stop |
            Where-Object { $_.LocalPort -eq $entry.Key } | Select-Object -First 1
        if ($listener) {
            $process = (Get-Process -Id $listener.OwningProcess -ErrorAction SilentlyContinue).ProcessName
            Write-Row 'WARN' $label "in use by $process (needed for $($entry.Value))"
        }
        else {
            Write-Row 'OK' $label "free ($($entry.Value))"
        }
    }
    catch {
        Write-Row 'WARN' $label 'could not be checked'
    }
}

''
'--- To install or update ---'
if ($missing.Count -eq 0) { 'Nothing. All required tools were found.' }
else { $missing | ForEach-Object { "* $_" } }
''
'=== End of report ==='
