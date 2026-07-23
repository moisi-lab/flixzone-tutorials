# Method 4: Scheduled task for periodic cleanup
# Runs optimize-windows.ps1 weekly (Sunday 03:00) as SYSTEM

$action = New-ScheduledTaskAction -Execute "PowerShell.exe" `
    -Argument "-ExecutionPolicy Bypass -File C:\Scripts\optimize-windows.ps1"
$trigger = New-ScheduledTaskTrigger -Weekly -DaysOfWeek Sunday -At "03:00"
$settings = New-ScheduledTaskSettingsSet -ExecutionTimeLimit (New-TimeSpan -Minutes 30) `
    -StartWhenAvailable -DontStopIfGoingOnBatteries
$principal = New-ScheduledTaskPrincipal -UserId "SYSTEM" -RunLevel Highest

Register-ScheduledTask -TaskName "Weekly VM Optimization" `
    -Action $action -Trigger $trigger -Settings $settings -Principal $principal `
    -Description "Runs optimization script weekly to clean temp files and verify settings"
