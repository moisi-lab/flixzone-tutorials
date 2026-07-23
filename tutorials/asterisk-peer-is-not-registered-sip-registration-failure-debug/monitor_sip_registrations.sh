#!/bin/bash
# /usr/local/bin/monitor_sip_registrations.sh
# Crontab: 0 * * * * /usr/local/bin/monitor_sip_registrations.sh >> /var/log/sip_monitor.log 2>&1
ASTERISK_CLI="/usr/bin/asterisk -rx"

echo "=== SIP Registration Status ==="
$ASTERISK_CLI "sip show peers" | grep -E "^[a-z0-9_]+" | while read LINE; do
    PEER=$(echo "$LINE" | awk '{print $1}')
    STATUS=$(echo "$LINE" | awk '{print $NF}')

    if [[ "$STATUS" != "OK" ]] && [[ "$STATUS" != "UNKNOWN" ]]; then
        echo "WARNING: $PEER - $STATUS"
    fi
done

echo ""
echo "=== Expired Registrations (older than 1 hour) ==="
mysql -u vicidial -p asterisk -e "
SELECT extension, registration_date, NOW() FROM vicidial_sip_registration
WHERE TIMESTAMPDIFF(HOUR, registration_date, NOW()) > 1;" 2>/dev/null

echo ""
echo "=== Failed Registration Attempts (Last 10) ==="
tail -100 /var/log/asterisk/messages | grep -i "failed.*register\|unauthorized" | tail -10
