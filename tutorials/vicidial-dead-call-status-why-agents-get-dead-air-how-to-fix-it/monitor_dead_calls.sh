#!/bin/bash

THRESHOLD=5
INTERVAL=60

while true; do
    DEAD_COUNT=$(mysql -u root -p$DB_PASS asterisk -se \
        "SELECT COUNT(*) FROM vicidial_log \
         WHERE call_status = 'DEAD' \
         AND call_date > DATE_SUB(NOW(), INTERVAL 1 MINUTE);")

    if [ "$DEAD_COUNT" -gt "$THRESHOLD" ]; then
        echo "ALERT: $DEAD_COUNT dead calls in last minute" | \
            mail -s "ViciDial DEAD Call Alert" admin@example.com

        # Capture diagnostics
        asterisk -rx "core show channels" >> /tmp/dead_alert_$(date +%s).txt
        asterisk -rx "sip show peers" >> /tmp/dead_alert_$(date +%s).txt
    fi

    sleep $INTERVAL
done
