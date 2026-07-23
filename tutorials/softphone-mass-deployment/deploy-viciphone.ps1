<#
.SYNOPSIS
    ViciPhone Deployment Script - Installs and configures tSIP/MicroSIP softphone.

.DESCRIPTION
    Deploys a locked-down softphone to an agent workstation:
    - Copies softphone binary to C:\ViciPhone\
    - Applies per-extension configuration
    - Creates desktop shortcut
    - Sets auto-start via registry (Run key)
    - Installs watchdog as a scheduled task
    - Verifies installation

.PARAMETER Extension
    The SIP extension number (e.g., 1031). Used to select the correct config file.

.PARAMETER SoftphoneType
    Which softphone to deploy: "tsip" or "microsip". Default: tsip.

.PARAMETER SourcePath
    UNC path or local path to the deployment package containing binaries and configs.

.PARAMETER Unattended
    Skip confirmation prompts. Use for mass deployment.

.EXAMPLE
    .\deploy-viciphone.ps1 -Extension 1031 -SoftphoneType tsip -SourcePath "\\fileserver\viciphone"
    .\deploy-viciphone.ps1 -Extension 1045 -Unattended
#>

param(
    [Parameter(Mandatory = $true)]
    [string]$Extension,

    [ValidateSet("tsip", "microsip")]
    [string]$SoftphoneType = "tsip",

    [string]$SourcePath = "\\DEPLOY_SERVER\viciphone",

    [switch]$Unattended
)

# ============================================================
# CONFIGURATION
# ============================================================
$InstallDir       = "C:\ViciPhone"
$WatchdogDir      = "C:\ViciPhone\watchdog"
$LogFile          = "C:\ViciPhone\deploy.log"
$ShortcutName     = "ViciPhone"
$TaskName         = "ViciPhone-Watchdog"
$RegistryRunKey   = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Run"

# Binary names
$TsipExe          = "tSIP.exe"
$MicrosipExe      = "microsip.exe"

# ============================================================
# FUNCTIONS
# ============================================================

function Write-Log {
    param([string]$Message, [string]$Level = "INFO")
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $logLine = "[$timestamp] [$Level] $Message"
    Add-Content -Path $LogFile -Value $logLine -ErrorAction SilentlyContinue
    if ($Level -eq "ERROR") {
        Write-Host $logLine -ForegroundColor Red
    } elseif ($Level -eq "WARN") {
        Write-Host $logLine -ForegroundColor Yellow
    } else {
        Write-Host $logLine -ForegroundColor Green
    }
}

function Stop-ExistingSoftphone {
    Write-Log "Stopping any running softphone processes..."
    $processes = @("tSIP", "microsip")
    foreach ($proc in $processes) {
        $running = Get-Process -Name $proc -ErrorAction SilentlyContinue
        if ($running) {
            Stop-Process -Name $proc -Force -ErrorAction SilentlyContinue
            Start-Sleep -Seconds 2
            Write-Log "Stopped $proc (PID: $($running.Id))"
        }
    }
}

function Backup-ExistingInstall {
    if (Test-Path $InstallDir) {
        $backupDir = "${InstallDir}_backup_$(Get-Date -Format 'yyyyMMdd_HHmmss')"
        Write-Log "Backing up existing install to $backupDir"
        Copy-Item -Path $InstallDir -Destination $backupDir -Recurse -Force
        return $backupDir
    }
    return $null
}

function Install-Softphone {
    # Create install directory
    if (-not (Test-Path $InstallDir)) {
        New-Item -Path $InstallDir -ItemType Directory -Force | Out-Null
        Write-Log "Created directory: $InstallDir"
    }

    if (-not (Test-Path $WatchdogDir)) {
        New-Item -Path $WatchdogDir -ItemType Directory -Force | Out-Null
    }

    # Copy binary
    if ($SoftphoneType -eq "tsip") {
        $srcBinary = Join-Path $SourcePath "bin\$TsipExe"
        $dstBinary = Join-Path $InstallDir $TsipExe
        $configSrc = Join-Path $SourcePath "configs\tsip\tSIP_$Extension.json"
        $configDst = Join-Path $InstallDir "tSIP.json"
    } else {
        $srcBinary = Join-Path $SourcePath "bin\$MicrosipExe"
        $dstBinary = Join-Path $InstallDir $MicrosipExe
        $configSrc = Join-Path $SourcePath "configs\microsip\microsip_$Extension.ini"
        $configDst = Join-Path $InstallDir "microsip.ini"
    }

    # Verify source files exist
    if (-not (Test-Path $srcBinary)) {
        Write-Log "Binary not found: $srcBinary" "ERROR"
        throw "Deployment failed: binary not found at $srcBinary"
    }
    if (-not (Test-Path $configSrc)) {
        Write-Log "Config not found: $configSrc" "ERROR"
        throw "Deployment failed: config for extension $Extension not found at $configSrc"
    }

    # Copy files
    Copy-Item -Path $srcBinary -Destination $dstBinary -Force
    Write-Log "Copied binary: $srcBinary -> $dstBinary"

    Copy-Item -Path $configSrc -Destination $configDst -Force
    Write-Log "Copied config: $configSrc -> $configDst"

    # Make config read-only to prevent agent tampering
    Set-ItemProperty -Path $configDst -Name IsReadOnly -Value $true
    Write-Log "Set config file to read-only"

    # Copy watchdog script
    $watchdogSrc = Join-Path $SourcePath "scripts\watchdog.ps1"
    $watchdogDst = Join-Path $WatchdogDir "watchdog.ps1"
    if (Test-Path $watchdogSrc) {
        Copy-Item -Path $watchdogSrc -Destination $watchdogDst -Force
        Write-Log "Copied watchdog script"
    } else {
        Write-Log "Watchdog script not found at $watchdogSrc -- skipping" "WARN"
    }
}

function Set-AutoStart {
    $exeName = if ($SoftphoneType -eq "tsip") { $TsipExe } else { $MicrosipExe }
    $exePath = Join-Path $InstallDir $exeName

    # Registry Run key for current user
    Set-ItemProperty -Path $RegistryRunKey -Name $ShortcutName -Value "`"$exePath`""
    Write-Log "Auto-start set via registry Run key"
}

function New-DesktopShortcut {
    $desktopPath = [Environment]::GetFolderPath("Desktop")
    $shortcutPath = Join-Path $desktopPath "$ShortcutName.lnk"

    $exeName = if ($SoftphoneType -eq "tsip") { $TsipExe } else { $MicrosipExe }
    $exePath = Join-Path $InstallDir $exeName

    $shell = New-Object -ComObject WScript.Shell
    $shortcut = $shell.CreateShortcut($shortcutPath)
    $shortcut.TargetPath = $exePath
    $shortcut.WorkingDirectory = $InstallDir
    $shortcut.Description = "ViciPhone - Extension $Extension"
    $shortcut.WindowStyle = 1  # Normal window
    $shortcut.Save()

    Write-Log "Desktop shortcut created: $shortcutPath"
}

function Install-Watchdog {
    $watchdogScript = Join-Path $WatchdogDir "watchdog.ps1"

    if (-not (Test-Path $watchdogScript)) {
        Write-Log "Watchdog script not present, skipping scheduled task" "WARN"
        return
    }

    # Remove existing task if present
    $existingTask = Get-ScheduledTask -TaskName $TaskName -ErrorAction SilentlyContinue
    if ($existingTask) {
        Unregister-ScheduledTask -TaskName $TaskName -Confirm:$false
        Write-Log "Removed existing watchdog task"
    }

    # Create scheduled task that runs every 2 minutes
    $action = New-ScheduledTaskAction `
        -Execute "powershell.exe" `
        -Argument "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$watchdogScript`""

    $trigger = New-ScheduledTaskTrigger -Once -At (Get-Date) `
        -RepetitionInterval (New-TimeSpan -Minutes 2) `
        -RepetitionDuration (New-TimeSpan -Days 9999)

    $settings = New-ScheduledTaskSettingsSet `
        -AllowStartIfOnBatteries `
        -DontStopIfGoingOnBatteries `
        -StartWhenAvailable `
        -RestartCount 3 `
        -RestartInterval (New-TimeSpan -Minutes 1)

    Register-ScheduledTask `
        -TaskName $TaskName `
        -Action $action `
        -Trigger $trigger `
        -Settings $settings `
        -Description "Monitors ViciPhone and restarts if crashed" `
        -RunLevel Highest

    Write-Log "Watchdog scheduled task installed (runs every 2 minutes)"
}

function Test-Installation {
    Write-Log "Verifying installation..."
    $errors = @()

    $exeName = if ($SoftphoneType -eq "tsip") { $TsipExe } else { $MicrosipExe }
    $exePath = Join-Path $InstallDir $exeName

    # Check binary exists
    if (-not (Test-Path $exePath)) {
        $errors += "Binary not found: $exePath"
    }

    # Check config exists
    $configName = if ($SoftphoneType -eq "tsip") { "tSIP.json" } else { "microsip.ini" }
    $configPath = Join-Path $InstallDir $configName
    if (-not (Test-Path $configPath)) {
        $errors += "Config not found: $configPath"
    }

    # Check auto-start registry
    $regValue = Get-ItemProperty -Path $RegistryRunKey -Name $ShortcutName -ErrorAction SilentlyContinue
    if (-not $regValue) {
        $errors += "Auto-start registry key not set"
    }

    # Check watchdog task
    $task = Get-ScheduledTask -TaskName $TaskName -ErrorAction SilentlyContinue
    if (-not $task) {
        $errors += "Watchdog scheduled task not found"
    }

    # Check shortcut
    $desktopPath = [Environment]::GetFolderPath("Desktop")
    $shortcutPath = Join-Path $desktopPath "$ShortcutName.lnk"
    if (-not (Test-Path $shortcutPath)) {
        $errors += "Desktop shortcut not found"
    }

    if ($errors.Count -gt 0) {
        foreach ($err in $errors) {
            Write-Log $err "ERROR"
        }
        return $false
    }

    Write-Log "All verification checks passed"
    return $true
}

# ============================================================
# MAIN EXECUTION
# ============================================================

Write-Log "=========================================="
Write-Log "ViciPhone Deployment Starting"
Write-Log "Extension: $Extension"
Write-Log "Type: $SoftphoneType"
Write-Log "Source: $SourcePath"
Write-Log "=========================================="

if (-not $Unattended) {
    $confirm = Read-Host "Deploy ViciPhone for extension $Extension ($SoftphoneType)? [Y/n]"
    if ($confirm -eq "n") {
        Write-Log "Deployment cancelled by user"
        exit 0
    }
}

try {
    # Step 1: Stop existing softphone
    Stop-ExistingSoftphone

    # Step 2: Backup existing install
    $backupDir = Backup-ExistingInstall

    # Step 3: Install files
    Install-Softphone

    # Step 4: Set auto-start
    Set-AutoStart

    # Step 5: Create desktop shortcut
    New-DesktopShortcut

    # Step 6: Install watchdog
    Install-Watchdog

    # Step 7: Verify
    $verified = Test-Installation

    if ($verified) {
        Write-Log "=========================================="
        Write-Log "DEPLOYMENT SUCCESSFUL"
        Write-Log "Extension: $Extension"
        Write-Log "Install path: $InstallDir"
        Write-Log "=========================================="

        # Start the softphone
        $exeName = if ($SoftphoneType -eq "tsip") { $TsipExe } else { $MicrosipExe }
        $exePath = Join-Path $InstallDir $exeName
        Start-Process -FilePath $exePath -WorkingDirectory $InstallDir
        Write-Log "Softphone started"
    } else {
        Write-Log "DEPLOYMENT COMPLETED WITH WARNINGS -- review errors above" "WARN"
    }

} catch {
    Write-Log "DEPLOYMENT FAILED: $_" "ERROR"

    # Rollback if we have a backup
    if ($backupDir -and (Test-Path $backupDir)) {
        Write-Log "Rolling back to backup: $backupDir" "WARN"
        Remove-Item -Path $InstallDir -Recurse -Force -ErrorAction SilentlyContinue
        Rename-Item -Path $backupDir -NewName "ViciPhone" -ErrorAction SilentlyContinue
        Write-Log "Rollback complete"
    }

    exit 1
}
