<#
.SYNOPSIS
    ViciPhone Watchdog - Restarts the softphone if it is not running.

.DESCRIPTION
    Designed to run as a scheduled task every 2 minutes.
    - Checks if the softphone process is running
    - If not, starts it
    - Logs all restart events with timestamps
    - Optionally notifies a central monitoring server
    - Limits restart attempts to avoid restart loops on persistent crashes
#>

# ============================================================
# CONFIGURATION
# ============================================================
$InstallDir       = "C:\ViciPhone"
$LogFile          = "C:\ViciPhone\watchdog\watchdog.log"
$MaxLogSizeKB     = 512
$MaxRestartsPerHour = 10
$RestartCountFile = "C:\ViciPhone\watchdog\restart_count.txt"

# Event receiver URL (set to empty string to disable)
$EventUrl         = "http://MONITOR_SERVER:8090/event/watchdog"

# Detect which softphone is installed
if (Test-Path (Join-Path $InstallDir "tSIP.exe")) {
    $ProcessName = "tSIP"
    $ExePath     = Join-Path $InstallDir "tSIP.exe"
} elseif (Test-Path (Join-Path $InstallDir "microsip.exe")) {
    $ProcessName = "microsip"
    $ExePath     = Join-Path $InstallDir "microsip.exe"
} else {
    # No softphone installed, exit silently
    exit 0
}

# ============================================================
# FUNCTIONS
# ============================================================

function Write-WatchdogLog {
    param([string]$Message)
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $logLine = "[$timestamp] $Message"

    # Ensure log directory exists
    $logDir = Split-Path $LogFile -Parent
    if (-not (Test-Path $logDir)) {
        New-Item -Path $logDir -ItemType Directory -Force | Out-Null
    }

    # Rotate log if too large
    if (Test-Path $LogFile) {
        $logSize = (Get-Item $LogFile).Length / 1KB
        if ($logSize -gt $MaxLogSizeKB) {
            $archivePath = "$LogFile.old"
            Move-Item -Path $LogFile -Destination $archivePath -Force
        }
    }

    Add-Content -Path $LogFile -Value $logLine
}

function Get-RestartCount {
    <#
    Tracks restart count per hour to prevent infinite restart loops.
    If the softphone crashes immediately on start, we do not want the
    watchdog hammering it 30 times per hour.
    #>
    if (-not (Test-Path $RestartCountFile)) {
        return @{ Hour = (Get-Date).Hour; Count = 0 }
    }

    $content = Get-Content $RestartCountFile -Raw | ConvertFrom-Json
    $currentHour = (Get-Date).Hour

    if ($content.Hour -ne $currentHour) {
        # New hour, reset counter
        return @{ Hour = $currentHour; Count = 0 }
    }

    return @{ Hour = $content.Hour; Count = $content.Count }
}

function Save-RestartCount {
    param([hashtable]$CountData)
    $CountData | ConvertTo-Json | Set-Content -Path $RestartCountFile -Force
}

function Send-WatchdogEvent {
    param([string]$EventType, [string]$Detail)

    if ([string]::IsNullOrEmpty($EventUrl)) { return }

    $hostname = $env:COMPUTERNAME
    $body = @{
        hostname   = $hostname
        process    = $ProcessName
        event      = $EventType
        detail     = $Detail
        timestamp  = (Get-Date -Format "o")
    } | ConvertTo-Json

    try {
        Invoke-RestMethod -Uri $EventUrl -Method Post -Body $body `
            -ContentType "application/json" -TimeoutSec 5 -ErrorAction Stop
    } catch {
        Write-WatchdogLog "Failed to send event to $EventUrl : $_"
    }
}

# ============================================================
# MAIN LOGIC
# ============================================================

$process = Get-Process -Name $ProcessName -ErrorAction SilentlyContinue

if ($process) {
    # Softphone is running. Nothing to do.
    # Uncomment the next line for verbose logging (generates a lot of output):
    # Write-WatchdogLog "OK: $ProcessName is running (PID: $($process.Id))"
    exit 0
}

# Softphone is NOT running. Attempt restart.
Write-WatchdogLog "ALERT: $ProcessName is not running. Attempting restart..."

# Check restart rate limit
$restartData = Get-RestartCount
if ($restartData.Count -ge $MaxRestartsPerHour) {
    $msg = "CRITICAL: Restart limit reached ($MaxRestartsPerHour/hour). Giving up. Manual intervention required."
    Write-WatchdogLog $msg
    Send-WatchdogEvent "restart_limit_reached" $msg
    exit 1
}

# Attempt restart
try {
    Start-Process -FilePath $ExePath -WorkingDirectory $InstallDir -ErrorAction Stop
    Start-Sleep -Seconds 3

    # Verify it actually started
    $check = Get-Process -Name $ProcessName -ErrorAction SilentlyContinue
    if ($check) {
        $msg = "Restarted $ProcessName successfully (new PID: $($check.Id))"
        Write-WatchdogLog $msg
        Send-WatchdogEvent "restarted" $msg
    } else {
        $msg = "Started $ProcessName but process not found after 3 seconds"
        Write-WatchdogLog $msg
        Send-WatchdogEvent "restart_failed" $msg
    }

    # Update restart counter
    $restartData.Count++
    Save-RestartCount $restartData

} catch {
    $msg = "Failed to start $ProcessName : $_"
    Write-WatchdogLog $msg
    Send-WatchdogEvent "restart_error" $msg
    exit 1
}
