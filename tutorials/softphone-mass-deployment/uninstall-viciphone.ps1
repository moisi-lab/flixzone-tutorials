<#
.SYNOPSIS
    ViciPhone Uninstaller - Completely removes softphone deployment.

.DESCRIPTION
    Removes all traces of a ViciPhone deployment:
    - Stops softphone process
    - Removes scheduled task (watchdog)
    - Removes auto-start registry entry
    - Removes desktop shortcut
    - Removes install directory (with optional backup)

.PARAMETER KeepBackup
    If set, backs up the install directory before deletion.

.PARAMETER Unattended
    Skip confirmation prompts. Use for mass uninstall.

.EXAMPLE
    .\uninstall-viciphone.ps1
    .\uninstall-viciphone.ps1 -KeepBackup -Unattended
#>

param(
    [switch]$KeepBackup,
    [switch]$Unattended
)

$InstallDir     = "C:\ViciPhone"
$ShortcutName   = "ViciPhone"
$TaskName       = "ViciPhone-Watchdog"
$RegistryRunKey = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Run"

function Write-Status {
    param([string]$Message, [string]$Status = "OK")
    $color = switch ($Status) {
        "OK"    { "Green" }
        "WARN"  { "Yellow" }
        "ERROR" { "Red" }
        "SKIP"  { "Gray" }
        default { "White" }
    }
    Write-Host "[$Status] $Message" -ForegroundColor $color
}

if (-not $Unattended) {
    Write-Host ""
    Write-Host "ViciPhone Uninstaller" -ForegroundColor Cyan
    Write-Host "=====================" -ForegroundColor Cyan
    Write-Host "This will completely remove ViciPhone from this machine."
    Write-Host ""
    $confirm = Read-Host "Continue? [y/N]"
    if ($confirm -ne "y") {
        Write-Host "Cancelled."
        exit 0
    }
}

# 1. Stop softphone processes
foreach ($proc in @("tSIP", "microsip")) {
    $running = Get-Process -Name $proc -ErrorAction SilentlyContinue
    if ($running) {
        Stop-Process -Name $proc -Force
        Start-Sleep -Seconds 1
        Write-Status "Stopped $proc process (PID: $($running.Id))"
    }
}

# 2. Remove watchdog scheduled task
$task = Get-ScheduledTask -TaskName $TaskName -ErrorAction SilentlyContinue
if ($task) {
    Unregister-ScheduledTask -TaskName $TaskName -Confirm:$false
    Write-Status "Removed scheduled task: $TaskName"
} else {
    Write-Status "No scheduled task found: $TaskName" "SKIP"
}

# 3. Remove auto-start registry entry
$regEntry = Get-ItemProperty -Path $RegistryRunKey -Name $ShortcutName -ErrorAction SilentlyContinue
if ($regEntry) {
    Remove-ItemProperty -Path $RegistryRunKey -Name $ShortcutName -Force
    Write-Status "Removed auto-start registry entry"
} else {
    Write-Status "No auto-start registry entry found" "SKIP"
}

# 4. Remove desktop shortcut
$desktopPath = [Environment]::GetFolderPath("Desktop")
$shortcutPath = Join-Path $desktopPath "$ShortcutName.lnk"
if (Test-Path $shortcutPath) {
    Remove-Item $shortcutPath -Force
    Write-Status "Removed desktop shortcut"
} else {
    Write-Status "No desktop shortcut found" "SKIP"
}

# 5. Remove MicroSIP registry keys (if present)
$microsipRegPath = "HKCU:\Software\MicroSIP"
if (Test-Path $microsipRegPath) {
    Remove-Item $microsipRegPath -Recurse -Force
    Write-Status "Removed MicroSIP registry keys"
}

# 6. Backup and/or remove install directory
if (Test-Path $InstallDir) {
    if ($KeepBackup) {
        $backupDir = "${InstallDir}_uninstall_$(Get-Date -Format 'yyyyMMdd_HHmmss')"
        Copy-Item -Path $InstallDir -Destination $backupDir -Recurse -Force
        Write-Status "Backed up to $backupDir"
    }

    Remove-Item -Path $InstallDir -Recurse -Force
    Write-Status "Removed install directory: $InstallDir"
} else {
    Write-Status "Install directory not found: $InstallDir" "SKIP"
}

Write-Host ""
Write-Host "ViciPhone has been completely removed." -ForegroundColor Cyan
