#!/bin/bash
# File: /usr/local/bin/monitor-sip-408.sh
# Add to crontab: @reboot /usr/local/bin/monitor-sip-408.sh &

CARRIER_IP="203.0.113.50"
ALERT_EMAIL="admin@yourcompany.com"
THRESHOLD=10  # Alert if 10+ timeouts in 5 minutes

while true; do
    # Count recent 408s from tcpdump (5 minute window)
    TIMEOUT_COUNT=$(timeout 10 tcpdump -i any -n "host $CARRIER_IP and port 5060" -A 2>/dev/null | \
                    grep -c "SIP/2.0 408")

    if [ "$TIMEOUT_COUNT" -gt "$THRESHOLD" ]; then
        echo "ALERT: $TIMEOUT_COUNT SIP 408 timeouts detected" | \
        mail -s "ViciDial SIP 408 Alert" "$ALERT_EMAIL"

        # Log to asterisk messages
        asterisk -rx "log channel verbose \"ALERT: High 408 timeout rate detected: $TIMEOUT_COUNT\""
    fi

    sleep 300  # Check every 5 minutes
done
