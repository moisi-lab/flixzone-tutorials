#!/bin/bash
# /usr/local/bin/sip-attack-monitor.sh

BANNED_IPS=$(sudo fail2ban-client status asterisk-sip | grep "Ban list:" | awk '{print $NF}')
FAILED_REGS=$(grep -c "Wrong password" /var/log/asterisk/messages | tail -100)

echo "=== SIP Security Status ==="
echo "Currently Banned IPs: $BANNED_IPS"
echo "Failed Registrations (last 100): $FAILED_REGS"

if [ "$FAILED_REGS" -gt 50 ]; then
    echo "ALERT: High number of failed registrations detected!"
fi
