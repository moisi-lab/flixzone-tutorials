# Automated ViciDial Backups — Database, Recordings & Config

Code companion for [the tutorial](https://flixzone.icu/tutorials/automated-vicidial-backups-database-recordings-config/).

| File | What it does |
|------|--------------|
| `setup-backup-dirs.sh` | One-time initialization of the backup directory tree with restrictive permissions and a dedicated backup user |
| `vicidial-backup.sh` | Main backup script: MySQL dump, last-24h recordings, config files, retention cleanup, integrity checksums, and report generation (full/quick modes) |
| `vicidial-backup.cron` | `/etc/cron.d` schedule: daily backup, weekly archive, weekly verify, hourly health check, daily offsite replication |
| `verify-vicidial-backups.sh` | Weekly verification: MD5 checks, test restore of the MySQL dump, tar validation, backup-age warning |
| `restore-mysql.sh` | Interactive disaster-recovery restore of the asterisk database with pre-restore safety dump |
| `restore-configs-recordings.sh` | Commented procedure to restore config files and call recordings from tar archives |
| `backup-health-monitor.sh` | Hourly freshness check that emails CRITICAL/WARNING alerts when backups are missing or stale |
| `replicate-backups.sh` | Replicates the day's MySQL and config backups to a remote server over SCP/SFTP |
