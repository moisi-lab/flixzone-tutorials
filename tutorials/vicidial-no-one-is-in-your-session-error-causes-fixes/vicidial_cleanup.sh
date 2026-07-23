#!/bin/bash

# ViciDial Stale Session Cleanup Script
# Run via cron: */30 * * * * /usr/local/bin/vicidial_cleanup.sh

LOG_FILE="/var/log/vicidial_cleanup.log"
MYSQL_USER="root"
MYSQL_PASS="your_password_here"
DB_NAME="asterisk"

echo "[$(date '+%Y-%m-%d %H:%M:%S')] Starting cleanup..." >> $LOG_FILE

# Remove stale LIVE calls older than 4 hours
mysql -u $MYSQL_USER -p$MYSQL_PASS $DB_NAME << EOF >> $LOG_FILE 2>&1
UPDATE vicidial_log
SET status = 'ABANDONED'
WHERE status IN ('INCALL', 'QUEUE', 'LIVE')
AND call_date < DATE_SUB(NOW(), INTERVAL 4 HOUR);

UPDATE vicidial_users_log
SET status = 'READY'
WHERE status IN ('INCALL', 'QUEUE', 'LIVE')
AND last_update < DATE_SUB(NOW(), INTERVAL 4 HOUR);
EOF

echo "[$(date '+%Y-%m-%d %H:%M:%S')] Cleanup completed." >> $LOG_FILE
