# ConfBridge Conference Rooms + Monitoring for ViciDial/Asterisk

Code companion for [the tutorial](https://flixzone.icu/tutorials/confbridge-conference-rooms-monitoring/).

| File | What it does |
|---|---|
| `confbridge.conf` | Full ConfBridge configuration: bridge profiles, user profiles (agent/customer/admin/monitor/barge/recording/PIN), and DTMF user/admin menus |
| `conference-extensions.conf` | Dialplan for numbered conference rooms 9000-9009 plus admin (91xx), PIN (92xx), recorded (93xx), and monitor (94xx) entry extensions |
| `vicidial-confbridge-extensions.conf` | ViciDial prefix-routed ConfBridge dialplan for agent conferences 9600000-9600299 (customer, agent, admin, monitor, recording, barge, kick prefixes) |
| `vicidial-confbridges-insert.sql` | Inserts 300 conference room entries into the `vicidial_confbridges` table |
| `manager-confcron.conf` | AMI manager user for the monitoring cron, restricted to localhost |
| `conference_monitor.php` | Cron-driven monitor that detects the ViciDial double-call bug (multiple callers in one agent conference) and logs/kicks/alerts |
| `conference-admin.php` | Reusable `ConferenceAdmin` PHP class: list/kick/mute/lock/record conferences via the Asterisk CLI |
| `conference-monitor-log.sql` | `conference_monitor_log` table schema plus reporting and cleanup queries |
| `conference-monitor.cron` | Crontab entries running the monitor every 5 seconds plus daily log-table cleanup |
| `conference-monitor-logrotate.conf` | Logrotate config for `/var/log/conference_monitor.log` |
| `migrate-confbridge.sh` | Phased MeetMe-to-ConfBridge migration script for a ViciDial server (backup, verify, configure, database, reload) |
