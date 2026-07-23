#!/bin/bash

# ViciDial Automated Maintenance Script
# Run daily at 2 AM via cron:
#   0 2 * * * /usr/local/bin/vicidial-maintenance.sh
# Or weekly on Sunday at 2 AM for larger operations:
#   0 2 * * 0 /usr/local/bin/vicidial-maintenance.sh

LOG_DIR="/var/log/vicidial"
ARCHIVE_LOG="$LOG_DIR/archive_$(date +%Y%m%d_%H%M%S).log"
MAINT_LOG="$LOG_DIR/maintenance_$(date +%Y%m%d_%H%M%S).log"

mkdir -p "$LOG_DIR"

# Function to log messages
log_message() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" | tee -a "$MAINT_LOG"
}

log_message "=== ViciDial Maintenance Started ==="

# Step 1: Archive old records (older than 180 days)
log_message "Starting archival of records older than 180 days..."
/usr/share/astguiclient/ARCHIVE_MANAGER.pl \
  --archiveolderthandays 180 \
  --deletearchived 1 \
  --logfile "$ARCHIVE_LOG" >> "$MAINT_LOG" 2>&1

if [ $? -eq 0 ]; then
    log_message "Archival completed successfully"
else
    log_message "WARNING: Archival returned non-zero exit code"
fi

# Step 2: Clean up API logs older than 30 days
log_message "Cleaning API logs older than 30 days..."
mysql -u vicidialuser -p"$(cat /root/.mysql_pass)" asterisk << 'SQLEOF' >> "$MAINT_LOG" 2>&1
DELETE FROM vicidial_api_log WHERE call_date < DATE_SUB(NOW(), INTERVAL 30 DAY);
DELETE FROM vicidial_log_archive WHERE call_date < DATE_SUB(NOW(), INTERVAL 365 DAY);
SQLEOF

log_message "API log cleanup completed"

# Step 3: Optimize tables
log_message "Optimizing tables..."
mysql -u vicidialuser -p"$(cat /root/.mysql_pass)" asterisk << 'SQLEOF' >> "$MAINT_LOG" 2>&1
OPTIMIZE TABLE vicidial_log;
OPTIMIZE TABLE vicidial_closer_log;
OPTIMIZE TABLE vicidial_carrier_log;
SQLEOF

log_message "Table optimization completed"

# Step 4: Check database integrity
log_message "Running database integrity check..."
mysql -u vicidialuser -p"$(cat /root/.mysql_pass)" asterisk << 'SQLEOF' >> "$MAINT_LOG" 2>&1
CHECK TABLE vicidial_log;
CHECK TABLE vicidial_closer_log;
SQLEOF

log_message "=== ViciDial Maintenance Completed ==="
