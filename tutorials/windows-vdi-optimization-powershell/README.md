# Windows VDI Optimization with PowerShell

Code companion for [the tutorial](https://flixzone.icu/tutorials/windows-vdi-optimization-powershell/).

| File | What it does |
|------|--------------|
| optimize-windows.ps1 | Complete idempotent optimization script: 14 sections disabling services, telemetry, visual effects, cleaning caches, tuning power/network/memory |
| deploy-remote.ps1 | Deploys the script across many VMs via WinRM, including cloud-API fleet enumeration |
| register-weekly-task.ps1 | Registers a weekly SYSTEM scheduled task to re-run the optimization |
| undo-optimizations.ps1 | Reverses the main changes (services, hibernation, telemetry, Defender, power plan) |
