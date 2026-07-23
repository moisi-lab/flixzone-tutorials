# Automated Softphone Deployment for Call Center Agents

Code companion for [the tutorial](https://flixzone.icu/tutorials/softphone-mass-deployment/).

| File | What it does |
|------|--------------|
| tSIP_template.json | Locked-down tSIP (ViciPhone) config template with {{placeholders}} |
| microsip_template.ini | MicroSIP INI config template with {{placeholders}} |
| extensions.csv | Extension / password / agent / machine mapping (sample) |
| generate_configs.py | Bulk per-extension config generator (tSIP JSON or MicroSIP INI) from the CSV |
| deploy-viciphone.ps1 | Local deployment: copy binary+config, auto-start, shortcut, watchdog task, verify, rollback |
| watchdog.ps1 | Scheduled-task watchdog: restarts crashed softphone with per-hour rate limit and event reporting |
| uninstall-viciphone.ps1 | Clean removal: process, task, registry, shortcut, install dir |
| deploy-remote.ps1 | WinRM mass deployment across all machines in the CSV with summary report |
| enable-winrm.ps1 | One-time WinRM enablement on agent machines |
| update-config-remote.ps1 | Push an updated config to a deployed machine over WinRM |
| check-registration.ps1 | Fleet health check: process/registration status per machine |
| viciphone_events.py | FastAPI event receiver: registration/call/watchdog events, JSON API, HTML dashboard |
| viciphone-events.service | systemd unit for the event receiver |
| install-event-receiver.sh | Installs and starts the event receiver service |

Note: `tSIP_template.json` contains `{{PLACEHOLDER}}` tokens (and mirrors the article, including the `"window_width": location` value shown there) — it becomes valid JSON after substitution.
