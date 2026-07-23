#!/bin/bash
# /usr/local/bin/check_asterisk_channels.sh
# Crontab: */5 * * * * /usr/local/bin/check_asterisk_channels.sh

CHANNEL_COUNT=$(asterisk -rx "sip show channels" | grep "Total" | awk '{print $4}' | cut -d'/' -f1)
MAX_CHANNELS=$(asterisk -rx "sip show channels" | grep "Total" | awk '{print $4}' | cut -d'/' -f2)

THRESHOLD=$(echo "$MAX_CHANNELS * 0.90" | bc | cut -d'.' -f1)

if [ "$CHANNEL_COUNT" -gt "$THRESHOLD" ]; then
    echo "WARNING: Channel count at ${CHANNEL_COUNT}/${MAX_CHANNELS}" | mail -s "Asterisk Alert" admin@example.com

    # Optional: Graceful restart if above 95%
    CRITICAL=$(echo "$MAX_CHANNELS * 0.95" | bc | cut -d'.' -f1)
    if [ "$CHANNEL_COUNT" -gt "$CRITICAL" ]; then
        asterisk -rx "core restart when convenient"
    fi
fi
