# How to reverse the changes made by optimize-windows.ps1

# Re-enable a service
Set-Service -Name SysMain -StartupType Automatic
Start-Service -Name SysMain

# Re-enable hibernation
powercfg /hibernate on

# Reset visual effects to "Let Windows decide"
Set-ItemProperty -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects" `
    -Name "VisualFXSetting" -Value 0 -Type DWord

# Re-enable telemetry
Remove-ItemProperty -Path "HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection" `
    -Name "AllowTelemetry" -ErrorAction SilentlyContinue

# Re-enable Defender
Remove-ItemProperty -Path "HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender" `
    -Name "DisableAntiSpyware" -ErrorAction SilentlyContinue
Remove-Item -Path "HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender\Real-Time Protection" `
    -Recurse -ErrorAction SilentlyContinue
Set-MpPreference -DisableRealtimeMonitoring $false

# Reset power plan to Balanced
powercfg /setactive 381b4222-f694-41f0-9685-ff5bb260df2e
