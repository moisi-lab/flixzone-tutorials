#!/bin/bash
# ViciDial Cluster Health Check
# Run every 5 minutes via cron

ROLE="${1:-dialer}"  # dialer, db, or web
DB_HOST="10.0.0.1"
DB_USER="cron"
DB_PASS="Str0ng_Cr0n_P@ss!"
ALERT_EMAIL="admin@example.com"

ERRORS=""

# Check 1: Database connectivity
if ! mysql -h "$DB_HOST" -u "$DB_USER" -p"$DB_PASS" -e "SELECT 1" &>/dev/null; then
    ERRORS+="CRITICAL: Cannot connect to database at $DB_HOST\n"
fi

# Check 2: NTP sync
OFFSET=$(chronyc tracking 2>/dev/null | grep "Last offset" | awk '{print $4}' | tr -d '+')
if [ -n "$OFFSET" ]; then
    # Alert if offset > 2 seconds
    ABS_OFFSET=$(echo "$OFFSET" | tr -d '-')
    if (( $(echo "$ABS_OFFSET > 2" | bc -l 2>/dev/null || echo "0") )); then
        ERRORS+="WARNING: NTP offset is ${OFFSET}s\n"
    fi
fi

if [ "$ROLE" = "dialer" ]; then
    # Check 3: Asterisk running
    if ! asterisk -rx "core show version" &>/dev/null; then
        ERRORS+="CRITICAL: Asterisk is not running\n"
    fi

    # Check 4: FastAGI listening
    if ! ss -tlnp | grep -q ":4577"; then
        ERRORS+="CRITICAL: FastAGI (port 4577) is not listening\n"
    fi

    # Check 5: IAX peers
    DOWN_PEERS=$(asterisk -rx "iax2 show peers" 2>/dev/null | grep "UNREACHABLE\|UNKNOWN" | wc -l)
    if [ "$DOWN_PEERS" -gt 0 ]; then
        ERRORS+="WARNING: $DOWN_PEERS IAX peers are down\n"
    fi

    # Check 6: Screen processes
    EXPECTED_SCREENS=6  # Adjust based on VARactive_keepalives
    ACTUAL_SCREENS=$(screen -ls 2>/dev/null | grep -c "Detached")
    if [ "$ACTUAL_SCREENS" -lt "$EXPECTED_SCREENS" ]; then
        ERRORS+="WARNING: Only $ACTUAL_SCREENS of $EXPECTED_SCREENS screen sessions running\n"
    fi
fi

if [ "$ROLE" = "web" ]; then
    # Check 7: Apache running
    if ! systemctl is-active apache2 &>/dev/null && ! systemctl is-active httpd &>/dev/null; then
        ERRORS+="CRITICAL: Apache is not running\n"
    fi
fi

# Report errors
if [ -n "$ERRORS" ]; then
    HOSTNAME=$(hostname)
    echo -e "Health check failures on $HOSTNAME:\n$ERRORS" | \
        mail -s "ViciDial Cluster Alert: $HOSTNAME" "$ALERT_EMAIL" 2>/dev/null
    echo -e "ERRORS:\n$ERRORS"
    exit 1
fi

echo "OK: All checks passed"
exit 0
