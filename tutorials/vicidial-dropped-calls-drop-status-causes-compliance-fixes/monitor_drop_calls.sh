#!/bin/bash
# File: /usr/local/bin/monitor_drop_calls.sh
# Runs every 5 minutes; alerts if DROP rate exceeds threshold
# Crontab: */5 * * * * /usr/local/bin/monitor_drop_calls.sh

THRESHOLD=5  # Alert if more than 5 drops per 5-min interval
DB_USER="asterisk"
DB_PASS="$ASTDBPASS"
DB_HOST="localhost"
DB_NAME="asterisk"

RECENT_DROPS=$(mysql -u $DB_USER -p$DB_PASS -h $DB_HOST $DB_NAME -se "
SELECT COUNT(*) FROM vicidial_log
WHERE status = 'DROP'
  AND call_date >= DATE_SUB(NOW(), INTERVAL 5 MINUTE);
")

if [ "$RECENT_DROPS" -gt "$THRESHOLD" ]; then
    echo "ALERT: $RECENT_DROPS DROP calls in last 5 minutes" | \
    mail -s "ViciDial DROP Alert" your-email@company.com

    # Optional: Log to syslog
    logger -t vicidial_monitor "DROP call count: $RECENT_DROPS"
fi
