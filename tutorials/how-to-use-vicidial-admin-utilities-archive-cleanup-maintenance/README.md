# How to Use ViciDial Admin Utilities — Archive, Cleanup & Maintenance

Code companion for [the tutorial](https://flixzone.icu/tutorials/how-to-use-vicidial-admin-utilities-archive-cleanup-maintenance/).

| File | What it does |
|------|--------------|
| `my.cnf` | MySQL client credentials file (`/root/.my.cnf`) so ARCHIVE_MANAGER.pl runs without exposing the password |
| `vicidial-maintenance.sh` | Daily cron maintenance: archive 180-day records, clean API logs, optimize and check tables |
| `monitor_db_size.sh` | Weekly cron script logging per-table database size to track growth trends |
| `cleanup-old-records.sql` | Clear API/temp logs, find and delete orphaned records, remove TEST_ campaigns and their logs |
| `optimize-and-verify.sql` | Post-archival optimization, integrity checks, index rebuilds, and reclaimed-space report |
| `disk-bloat-cleanup.sh` | Action plan for a 90%-full disk: aggressive archival plus 120-day purge and optimize |
| `emergency-disk-full-recovery.sh` | Emergency procedure when the disk hits 100%: stop services, archive at 30 days, restart |
| `MAINTENANCE_SCHEDULE.md` | Maintenance schedule template to save as `/etc/vicidial/MAINTENANCE_SCHEDULE.md` |
