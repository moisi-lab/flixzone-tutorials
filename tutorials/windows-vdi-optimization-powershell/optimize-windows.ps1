#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Windows Server Performance Optimization Script
.DESCRIPTION
    Disables unnecessary services, visual effects, telemetry, and background tasks
    for optimal performance on VDI/server workloads. Idempotent - safe to run multiple times.
.NOTES
    Target: Windows Server 2019/2022/2025 or Windows 10/11 Pro
#>

$ErrorActionPreference = "Continue"
$changes = @()
$errors = @()

function Log-Change {
    param([string]$Message)
    $script:changes += $Message
    Write-Host "[CHANGED] $Message" -ForegroundColor Green
}

function Log-Skip {
    param([string]$Message)
    Write-Host "[SKIP] $Message" -ForegroundColor Yellow
}

function Log-Error {
    param([string]$Message)
    $script:errors += $Message
    Write-Host "[ERROR] $Message" -ForegroundColor Red
}

function Log-Info {
    param([string]$Message)
    Write-Host "[INFO] $Message" -ForegroundColor Cyan
}

Write-Host "============================================" -ForegroundColor White
Write-Host " Windows Server Optimization Script" -ForegroundColor White
Write-Host " $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')" -ForegroundColor White
Write-Host "============================================" -ForegroundColor White
Write-Host ""

# --------------------------------------------------
# 1. DISABLE UNNECESSARY SERVICES
# --------------------------------------------------
Log-Info "=== SECTION 1: Disabling unnecessary services ==="

$servicesToDisable = @(
    @{ Name = "SysMain";            Desc = "SysMain (Superfetch) - prefetching, wastes RAM on servers" },
    @{ Name = "WSearch";            Desc = "Windows Search Indexer - CPU/disk intensive" },
    @{ Name = "Spooler";            Desc = "Print Spooler - not needed on VDI/server" },
    @{ Name = "DiagTrack";          Desc = "Connected User Experiences and Telemetry" },
    @{ Name = "dmwappushservice";   Desc = "WAP Push Message Routing - telemetry helper" },
    @{ Name = "MapsBroker";         Desc = "Downloaded Maps Manager" },
    @{ Name = "lfsvc";              Desc = "Geolocation Service" },
    @{ Name = "WMPNetworkSvc";      Desc = "Windows Media Player Network Sharing" },
    @{ Name = "XblAuthManager";     Desc = "Xbox Live Auth Manager" },
    @{ Name = "XblGameSave";        Desc = "Xbox Live Game Save" },
    @{ Name = "XboxGipSvc";         Desc = "Xbox Accessory Management" },
    @{ Name = "XboxNetApiSvc";      Desc = "Xbox Live Networking" },
    @{ Name = "Fax";                Desc = "Fax Service" },
    @{ Name = "RetailDemo";         Desc = "Retail Demo Service" },
    @{ Name = "wisvc";              Desc = "Windows Insider Service" },
    @{ Name = "WerSvc";             Desc = "Windows Error Reporting" },
    @{ Name = "TabletInputService"; Desc = "Touch Keyboard and Handwriting Panel" },
    @{ Name = "PhoneSvc";           Desc = "Phone Service" },
    @{ Name = "icssvc";             Desc = "Windows Mobile Hotspot Service" },
    @{ Name = "WbioSrvc";           Desc = "Windows Biometric Service" }
)

foreach ($svc in $servicesToDisable) {
    $service = Get-Service -Name $svc.Name -ErrorAction SilentlyContinue
    if (-not $service) {
        Log-Skip "$($svc.Desc) - service not found"
        continue
    }

    $changed = $false

    if ($service.Status -eq 'Running') {
        try {
            Stop-Service -Name $svc.Name -Force -ErrorAction Stop
            $changed = $true
        } catch {
            Log-Error "Failed to stop $($svc.Name): $_"
        }
    }

    if ($service.StartType -ne 'Disabled') {
        try {
            Set-Service -Name $svc.Name -StartupType Disabled -ErrorAction Stop
            $changed = $true
        } catch {
            Log-Error "Failed to disable $($svc.Name): $_"
        }
    }

    if ($changed) {
        Log-Change "Disabled $($svc.Desc)"
    } else {
        Log-Skip "$($svc.Desc) - already disabled/stopped"
    }
}

Write-Host ""

# --------------------------------------------------
# 2. SET HIGH PERFORMANCE POWER PLAN
# --------------------------------------------------
Log-Info "=== SECTION 2: Power plan ==="

$currentPlan = powercfg /getactivescheme 2>&1
if ($currentPlan -match "8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c") {
    Log-Skip "Power plan already set to High Performance"
} else {
    try {
        powercfg /setactive 8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c
        Log-Change "Set power plan to High Performance"
    } catch {
        Log-Error "Failed to set power plan: $_"
    }
}

powercfg /change monitor-timeout-ac 0
powercfg /change standby-timeout-ac 0
powercfg /change hibernate-timeout-ac 0

Write-Host ""

# --------------------------------------------------
# 3. DISABLE VISUAL EFFECTS
# --------------------------------------------------
Log-Info "=== SECTION 3: Visual effects ==="

$vfxPath = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects"
if (-not (Test-Path $vfxPath)) {
    New-Item -Path $vfxPath -Force | Out-Null
}
$currentVFX = (Get-ItemProperty -Path $vfxPath -Name "VisualFXSetting" -ErrorAction SilentlyContinue).VisualFXSetting
if ($currentVFX -ne 2) {
    Set-ItemProperty -Path $vfxPath -Name "VisualFXSetting" -Value 2 -Type DWord
    Log-Change "Set VisualFXSetting to 'Best Performance' (2)"
} else {
    Log-Skip "VisualFXSetting already set to Best Performance"
}

$advPath = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced"
$dwmPath = "HKCU:\Software\Microsoft\Windows\DWM"

$animSettings = @{
    "TaskbarAnimations"   = 0
    "ListviewAlphaSelect" = 0
    "ListviewShadow"      = 0
    "IconsOnly"           = 1
}
foreach ($key in $animSettings.Keys) {
    $current = (Get-ItemProperty -Path $advPath -Name $key -ErrorAction SilentlyContinue).$key
    if ($current -ne $animSettings[$key]) {
        Set-ItemProperty -Path $advPath -Name $key -Value $animSettings[$key] -Type DWord
        Log-Change "Set $key = $($animSettings[$key])"
    }
}

if (Test-Path $dwmPath) {
    $currentTransparency = (Get-ItemProperty -Path $dwmPath -Name "EnableTransparency" -ErrorAction SilentlyContinue).EnableTransparency
    if ($currentTransparency -ne 0) {
        Set-ItemProperty -Path $dwmPath -Name "EnableTransparency" -Value 0 -Type DWord
        Log-Change "Disabled transparency effects"
    }
}

$perfPath = "HKCU:\Control Panel\Desktop"
$currentDragFull = (Get-ItemProperty -Path $perfPath -Name "DragFullWindows" -ErrorAction SilentlyContinue).DragFullWindows
if ($currentDragFull -ne "0") {
    Set-ItemProperty -Path $perfPath -Name "DragFullWindows" -Value "0"
    Log-Change "Disabled drag full windows"
}

Set-ItemProperty -Path $perfPath -Name "SmoothScroll" -Value 0 -Type DWord -ErrorAction SilentlyContinue

$currentMenuAnim = (Get-ItemProperty -Path $perfPath -Name "MenuShowDelay" -ErrorAction SilentlyContinue).MenuShowDelay
if ($currentMenuAnim -ne "0") {
    Set-ItemProperty -Path $perfPath -Name "MenuShowDelay" -Value "0"
    Log-Change "Set menu show delay to 0"
}

Set-ItemProperty -Path $perfPath -Name "MinAnimate" -Value "0" -ErrorAction SilentlyContinue
Set-ItemProperty -Path $perfPath -Name "UserPreferencesMask" -Value ([byte[]](0x90,0x12,0x03,0x80,0x10,0x00,0x00,0x00)) -Type Binary -ErrorAction SilentlyContinue
Log-Change "Set UserPreferencesMask for best performance"

Write-Host ""

# --------------------------------------------------
# 4. DISABLE CORTANA, TIPS, SUGGESTIONS
# --------------------------------------------------
Log-Info "=== SECTION 4: Cortana, Tips, Suggestions ==="

$cortanaPath = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search"
if (-not (Test-Path $cortanaPath)) {
    New-Item -Path $cortanaPath -Force | Out-Null
}
$currentCortana = (Get-ItemProperty -Path $cortanaPath -Name "AllowCortana" -ErrorAction SilentlyContinue).AllowCortana
if ($currentCortana -ne 0) {
    Set-ItemProperty -Path $cortanaPath -Name "AllowCortana" -Value 0 -Type DWord
    Log-Change "Disabled Cortana"
} else {
    Log-Skip "Cortana already disabled"
}

$contentDeliveryPath = "HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager"
if (-not (Test-Path $contentDeliveryPath)) {
    New-Item -Path $contentDeliveryPath -Force | Out-Null
}

$tipSettings = @{
    "SystemPaneSuggestionsEnabled"       = 0
    "SoftLandingEnabled"                 = 0
    "SubscribedContent-338389Enabled"    = 0
    "SubscribedContent-310093Enabled"    = 0
    "SubscribedContent-338388Enabled"    = 0
    "SubscribedContent-338393Enabled"    = 0
    "SubscribedContent-353694Enabled"    = 0
    "SubscribedContent-353696Enabled"    = 0
    "SilentInstalledAppsEnabled"         = 0
    "OemPreInstalledAppsEnabled"         = 0
    "PreInstalledAppsEnabled"            = 0
    "FeatureManagementEnabled"           = 0
}

$tipsChanged = $false
foreach ($key in $tipSettings.Keys) {
    $current = (Get-ItemProperty -Path $contentDeliveryPath -Name $key -ErrorAction SilentlyContinue).$key
    if ($current -ne $tipSettings[$key]) {
        Set-ItemProperty -Path $contentDeliveryPath -Name $key -Value $tipSettings[$key] -Type DWord
        $tipsChanged = $true
    }
}
if ($tipsChanged) {
    Log-Change "Disabled tips, suggestions, and content delivery"
} else {
    Log-Skip "Tips and suggestions already disabled"
}

Write-Host ""

# --------------------------------------------------
# 5. DISABLE BACKGROUND APPS
# --------------------------------------------------
Log-Info "=== SECTION 5: Background apps ==="

$bgAppsPath = "HKCU:\Software\Microsoft\Windows\CurrentVersion\BackgroundAccessApplications"
if (-not (Test-Path $bgAppsPath)) {
    New-Item -Path $bgAppsPath -Force | Out-Null
}
$currentBgApps = (Get-ItemProperty -Path $bgAppsPath -Name "GlobalUserDisabled" -ErrorAction SilentlyContinue).GlobalUserDisabled
if ($currentBgApps -ne 1) {
    Set-ItemProperty -Path $bgAppsPath -Name "GlobalUserDisabled" -Value 1 -Type DWord
    Log-Change "Disabled background apps globally"
} else {
    Log-Skip "Background apps already disabled"
}

$bgPolicyPath = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy"
if (-not (Test-Path $bgPolicyPath)) {
    New-Item -Path $bgPolicyPath -Force | Out-Null
}
$currentBgPolicy = (Get-ItemProperty -Path $bgPolicyPath -Name "LetAppsRunInBackground" -ErrorAction SilentlyContinue).LetAppsRunInBackground
if ($currentBgPolicy -ne 2) {
    Set-ItemProperty -Path $bgPolicyPath -Name "LetAppsRunInBackground" -Value 2 -Type DWord
    Log-Change "Set LetAppsRunInBackground policy to Deny (2)"
} else {
    Log-Skip "Background apps policy already set"
}

Write-Host ""

# --------------------------------------------------
# 6. DISABLE TELEMETRY / DIAGNOSTICS
# --------------------------------------------------
Log-Info "=== SECTION 6: Telemetry and diagnostics ==="

$dataCollPath = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection"
if (-not (Test-Path $dataCollPath)) {
    New-Item -Path $dataCollPath -Force | Out-Null
}
$currentTel = (Get-ItemProperty -Path $dataCollPath -Name "AllowTelemetry" -ErrorAction SilentlyContinue).AllowTelemetry
if ($currentTel -ne 0) {
    Set-ItemProperty -Path $dataCollPath -Name "AllowTelemetry" -Value 0 -Type DWord
    Log-Change "Set telemetry to Security/Off (0) via policy"
} else {
    Log-Skip "Telemetry already set to minimum"
}

$dataCollPath2 = "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\DataCollection"
if (-not (Test-Path $dataCollPath2)) {
    New-Item -Path $dataCollPath2 -Force | Out-Null
}
Set-ItemProperty -Path $dataCollPath2 -Name "AllowTelemetry" -Value 0 -Type DWord -ErrorAction SilentlyContinue
Set-ItemProperty -Path $dataCollPath2 -Name "MaxTelemetryAllowed" -Value 0 -Type DWord -ErrorAction SilentlyContinue

$siufPath = "HKCU:\Software\Microsoft\Siuf\Rules"
if (-not (Test-Path $siufPath)) {
    New-Item -Path $siufPath -Force | Out-Null
}
Set-ItemProperty -Path $siufPath -Name "NumberOfSIUFInPeriod" -Value 0 -Type DWord

$activityPath = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\System"
if (-not (Test-Path $activityPath)) {
    New-Item -Path $activityPath -Force | Out-Null
}
Set-ItemProperty -Path $activityPath -Name "EnableActivityFeed" -Value 0 -Type DWord
Set-ItemProperty -Path $activityPath -Name "PublishUserActivities" -Value 0 -Type DWord
Set-ItemProperty -Path $activityPath -Name "UploadUserActivities" -Value 0 -Type DWord
Log-Change "Disabled activity history and feedback"

Write-Host ""

# --------------------------------------------------
# 7. WINDOWS UPDATE - PREVENT AUTO RESTART
# --------------------------------------------------
Log-Info "=== SECTION 7: Windows Update settings ==="

$wuPath = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU"
if (-not (Test-Path $wuPath)) {
    New-Item -Path $wuPath -Force | Out-Null
}

$currentAU = (Get-ItemProperty -Path $wuPath -Name "AUOptions" -ErrorAction SilentlyContinue).AUOptions
if ($currentAU -ne 2) {
    Set-ItemProperty -Path $wuPath -Name "AUOptions" -Value 2 -Type DWord
    Log-Change "Set Windows Update to 'Notify before download' (2)"
} else {
    Log-Skip "Windows Update already set to notify"
}

Set-ItemProperty -Path $wuPath -Name "NoAutoRebootWithLoggedOnUsers" -Value 1 -Type DWord
Log-Change "Disabled auto-restart with logged on users"

$currentNoAuto = (Get-ItemProperty -Path $wuPath -Name "NoAutoUpdate" -ErrorAction SilentlyContinue).NoAutoUpdate
if ($currentNoAuto -ne 0) {
    Set-ItemProperty -Path $wuPath -Name "NoAutoUpdate" -Value 0 -Type DWord
}

Write-Host ""

# --------------------------------------------------
# 8. CLEAN TEMP FILES AND CACHES
# --------------------------------------------------
Log-Info "=== SECTION 8: Cleaning temp files and caches ==="

$totalCleaned = 0

$userTemp = $env:TEMP
if (Test-Path $userTemp) {
    $before = (Get-ChildItem -Path $userTemp -Recurse -Force -ErrorAction SilentlyContinue | Measure-Object -Property Length -Sum).Sum
    Get-ChildItem -Path $userTemp -Recurse -Force -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
    $after = (Get-ChildItem -Path $userTemp -Recurse -Force -ErrorAction SilentlyContinue | Measure-Object -Property Length -Sum).Sum
    $cleaned = [math]::Round(($before - $after) / 1MB, 2)
    if ($cleaned -gt 0) { $totalCleaned += $cleaned }
}

$winTemp = "C:\Windows\Temp"
if (Test-Path $winTemp) {
    $before = (Get-ChildItem -Path $winTemp -Recurse -Force -ErrorAction SilentlyContinue | Measure-Object -Property Length -Sum).Sum
    Get-ChildItem -Path $winTemp -Recurse -Force -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
    $after = (Get-ChildItem -Path $winTemp -Recurse -Force -ErrorAction SilentlyContinue | Measure-Object -Property Length -Sum).Sum
    $cleaned = [math]::Round(($before - $after) / 1MB, 2)
    if ($cleaned -gt 0) { $totalCleaned += $cleaned }
}

$wuDlPath = "C:\Windows\SoftwareDistribution\Download"
if (Test-Path $wuDlPath) {
    $before = (Get-ChildItem -Path $wuDlPath -Recurse -Force -ErrorAction SilentlyContinue | Measure-Object -Property Length -Sum).Sum
    Stop-Service -Name wuauserv -Force -ErrorAction SilentlyContinue
    Get-ChildItem -Path $wuDlPath -Recurse -Force -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
    Start-Service -Name wuauserv -ErrorAction SilentlyContinue
    $after = (Get-ChildItem -Path $wuDlPath -Recurse -Force -ErrorAction SilentlyContinue | Measure-Object -Property Length -Sum).Sum
    $cleaned = [math]::Round(($before - $after) / 1MB, 2)
    if ($cleaned -gt 0) { $totalCleaned += $cleaned }
}

$prefetchPath = "C:\Windows\Prefetch"
if (Test-Path $prefetchPath) {
    Get-ChildItem -Path $prefetchPath -Recurse -Force -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
}

if ($totalCleaned -gt 0) {
    Log-Change "Cleaned $totalCleaned MB of temp files and caches"
} else {
    Log-Skip "No significant temp files to clean"
}

Write-Host ""

# --------------------------------------------------
# 9. DISABLE HIBERNATION
# --------------------------------------------------
Log-Info "=== SECTION 9: Hibernation ==="

$hibFile = "C:\hiberfil.sys"
if (Test-Path $hibFile -ErrorAction SilentlyContinue) {
    powercfg /hibernate off
    Log-Change "Disabled hibernation"
} else {
    powercfg /hibernate off 2>$null
    Log-Skip "Hibernation already disabled"
}

Write-Host ""

# --------------------------------------------------
# 10. DISABLE WINDOWS DEFENDER REAL-TIME SCANNING
# --------------------------------------------------
Log-Info "=== SECTION 10: Windows Defender ==="

try {
    $defStatus = Get-MpComputerStatus -ErrorAction Stop
    if ($defStatus.RealTimeProtectionEnabled) {
        $defPolicyPath = "HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender"
        if (-not (Test-Path $defPolicyPath)) {
            New-Item -Path $defPolicyPath -Force | Out-Null
        }
        Set-ItemProperty -Path $defPolicyPath -Name "DisableAntiSpyware" -Value 1 -Type DWord

        $rtpPath = "HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender\Real-Time Protection"
        if (-not (Test-Path $rtpPath)) {
            New-Item -Path $rtpPath -Force | Out-Null
        }
        Set-ItemProperty -Path $rtpPath -Name "DisableRealtimeMonitoring" -Value 1 -Type DWord
        Set-ItemProperty -Path $rtpPath -Name "DisableBehaviorMonitoring" -Value 1 -Type DWord
        Set-ItemProperty -Path $rtpPath -Name "DisableOnAccessProtection" -Value 1 -Type DWord
        Set-ItemProperty -Path $rtpPath -Name "DisableScanOnRealtimeEnable" -Value 1 -Type DWord

        try {
            Set-MpPreference -DisableRealtimeMonitoring $true -ErrorAction Stop
            Log-Change "Disabled Windows Defender real-time protection (immediate + policy)"
        } catch {
            Log-Change "Set Defender disable policy (will take effect after reboot/GP refresh)"
        }
    } else {
        Log-Skip "Windows Defender real-time protection already disabled"
    }
} catch {
    Log-Skip "Cannot query Defender status: $_"
}

Write-Host ""

# --------------------------------------------------
# 11. DISABLE SCHEDULED TASKS (telemetry/maintenance)
# --------------------------------------------------
Log-Info "=== SECTION 11: Scheduled tasks ==="

$tasksToDisable = @(
    "\Microsoft\Windows\Application Experience\Microsoft Compatibility Appraiser",
    "\Microsoft\Windows\Application Experience\ProgramDataUpdater",
    "\Microsoft\Windows\Customer Experience Improvement Program\Consolidator",
    "\Microsoft\Windows\Customer Experience Improvement Program\UsbCeip",
    "\Microsoft\Windows\DiskDiagnostic\Microsoft-Windows-DiskDiagnosticDataCollector",
    "\Microsoft\Windows\Feedback\Siuf\DmClient",
    "\Microsoft\Windows\Feedback\Siuf\DmClientOnScenarioDownload",
    "\Microsoft\Windows\Maps\MapsToastTask",
    "\Microsoft\Windows\Maps\MapsUpdateTask",
    "\Microsoft\Windows\Windows Error Reporting\QueueReporting"
)

foreach ($task in $tasksToDisable) {
    try {
        $t = Get-ScheduledTask -TaskPath ($task.Substring(0, $task.LastIndexOf('\') + 1)) -TaskName ($task.Substring($task.LastIndexOf('\') + 1)) -ErrorAction Stop
        if ($t.State -ne 'Disabled') {
            Disable-ScheduledTask -TaskPath $t.TaskPath -TaskName $t.TaskName -ErrorAction Stop | Out-Null
            Log-Change "Disabled task: $task"
        } else {
            Log-Skip "Task already disabled: $task"
        }
    } catch {
        Log-Skip "Task not found or cannot disable: $($task.Split('\')[-1])"
    }
}

Write-Host ""

# --------------------------------------------------
# 12. OPTIMIZE CHROME (if installed)
# --------------------------------------------------
Log-Info "=== SECTION 12: Chrome optimization ==="

$chromePaths = @(
    "C:\Program Files\Google\Chrome\Application\chrome.exe",
    "C:\Program Files (x86)\Google\Chrome\Application\chrome.exe"
)
$chromeInstalled = $false
foreach ($cp in $chromePaths) {
    if (Test-Path $cp) { $chromeInstalled = $true; break }
}

if ($chromeInstalled) {
    $chromePolicyPath = "HKLM:\SOFTWARE\Policies\Google\Chrome"
    if (-not (Test-Path $chromePolicyPath)) {
        New-Item -Path $chromePolicyPath -Force | Out-Null
    }

    Set-ItemProperty -Path $chromePolicyPath -Name "BackgroundModeEnabled" -Value 0 -Type DWord
    Set-ItemProperty -Path $chromePolicyPath -Name "HardwareAccelerationModeEnabled" -Value 1 -Type DWord
    Set-ItemProperty -Path $chromePolicyPath -Name "ChromeCleanupEnabled" -Value 0 -Type DWord
    Set-ItemProperty -Path $chromePolicyPath -Name "TabDiscardingEnabled" -Value 1 -Type DWord

    Log-Change "Applied Chrome performance policies"
} else {
    Log-Skip "Chrome not installed - skipping Chrome optimization"
}

Write-Host ""

# --------------------------------------------------
# 13. NETWORK OPTIMIZATION
# --------------------------------------------------
Log-Info "=== SECTION 13: Network optimization ==="

$tcpPath = "HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters"
$currentNagle = (Get-ItemProperty -Path $tcpPath -Name "TcpNoDelay" -ErrorAction SilentlyContinue).TcpNoDelay
if ($currentNagle -ne 1) {
    Set-ItemProperty -Path $tcpPath -Name "TcpNoDelay" -Value 1 -Type DWord
    Log-Change "Disabled Nagle's algorithm (TcpNoDelay=1)"
} else {
    Log-Skip "Nagle's algorithm already disabled"
}

$doPath = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization"
if (-not (Test-Path $doPath)) {
    New-Item -Path $doPath -Force | Out-Null
}
$currentDO = (Get-ItemProperty -Path $doPath -Name "DODownloadMode" -ErrorAction SilentlyContinue).DODownloadMode
if ($currentDO -ne 0) {
    Set-ItemProperty -Path $doPath -Name "DODownloadMode" -Value 0 -Type DWord
    Log-Change "Disabled Delivery Optimization P2P"
} else {
    Log-Skip "Delivery Optimization already disabled"
}

Write-Host ""

# --------------------------------------------------
# 14. MEMORY OPTIMIZATION
# --------------------------------------------------
Log-Info "=== SECTION 14: Memory optimization ==="

$mmPath = "HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management"

$currentPE = (Get-ItemProperty -Path $mmPath -Name "DisablePagingExecutive" -ErrorAction SilentlyContinue).DisablePagingExecutive
if ($currentPE -ne 1) {
    Set-ItemProperty -Path $mmPath -Name "DisablePagingExecutive" -Value 1 -Type DWord
    Log-Change "Disabled paging of kernel/drivers to disk"
} else {
    Log-Skip "Paging executive already disabled"
}

$currentLSC = (Get-ItemProperty -Path $mmPath -Name "LargeSystemCache" -ErrorAction SilentlyContinue).LargeSystemCache
if ($currentLSC -ne 1) {
    Set-ItemProperty -Path $mmPath -Name "LargeSystemCache" -Value 1 -Type DWord
    Log-Change "Enabled large system cache"
} else {
    Log-Skip "Large system cache already enabled"
}

Write-Host ""

# --------------------------------------------------
# SUMMARY
# --------------------------------------------------
Write-Host ""
Write-Host "============================================" -ForegroundColor White
Write-Host " OPTIMIZATION COMPLETE" -ForegroundColor White
Write-Host "============================================" -ForegroundColor White
Write-Host ""

if ($changes.Count -gt 0) {
    Write-Host "Changes made ($($changes.Count)):" -ForegroundColor Green
    foreach ($c in $changes) {
        Write-Host "  + $c" -ForegroundColor Green
    }
} else {
    Write-Host "No changes needed - system already optimized." -ForegroundColor Yellow
}

if ($errors.Count -gt 0) {
    Write-Host ""
    Write-Host "Errors ($($errors.Count)):" -ForegroundColor Red
    foreach ($e in $errors) {
        Write-Host "  ! $e" -ForegroundColor Red
    }
}

Write-Host ""
Write-Host "IMPORTANT: Some changes require a reboot to take full effect." -ForegroundColor Cyan
Write-Host "  - Defender policy changes" -ForegroundColor Cyan
Write-Host "  - Visual effects changes" -ForegroundColor Cyan
Write-Host "  - Memory management changes" -ForegroundColor Cyan
Write-Host ""

$disk = Get-PSDrive C
Write-Host "Disk C: Free space: $([math]::Round($disk.Free/1GB,2)) GB" -ForegroundColor White
