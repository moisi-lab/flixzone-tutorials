#!/bin/bash
# Track ViciDial database size growth over time.
# Add to crontab to run weekly:
#   0 3 * * 0 /usr/local/bin/monitor_db_size.sh

MONITOR_LOG="/var/log/vicidial/db_size_trend.log"

{
    echo "$(date '+%Y-%m-%d %H:%M:%S')"
    mysql -u vicidialuser -p asterisk -N << 'EOF'
SELECT
    TABLE_NAME,
    ROUND(((DATA_LENGTH + INDEX_LENGTH) / 1024 / 1024), 2) as size_mb
FROM information_schema.TABLES
WHERE TABLE_SCHEMA = 'asterisk'
ORDER BY (DATA_LENGTH + INDEX_LENGTH) DESC;
EOF
    echo "---"
} >> "$MONITOR_LOG"
