# ViciDial Recordings Missing — Why Calls Are Not Being Recorded

Code companion for [the tutorial](https://flixzone.icu/tutorials/vicidial-recordings-missing-why-calls-are-not-being-recorded/).

| File | What it does |
|------|--------------|
| check_recordings.sh | Cron script that compares logged recordings vs files on disk and emails an alert on mismatch |
| recording-diagnostics.sql | Queries for system settings, campaign/agent-group recording flags, and call-log recording status |
| recording-dialplan-snippets.conf | The VICIDIAL_RECORD context and the outbound-route MixMonitor pattern |
| extensions-test.conf | Minimal test dialplan that records a call to verify MixMonitor and permissions work |
| recording-checklist.sh | Tier 2/3 checks: monitor directory, write permission, disk space, MixMonitor module, recent errors |
