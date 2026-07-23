#!/bin/bash
# /usr/local/bin/fail2ban-audit.sh
# Weekly audit report. Crontab:
# 0 3 * * 0 /usr/local/bin/fail2ban-audit.sh | mail -s 'Fail2ban Audit' admin@yourdomain.com

echo "=== FAIL2BAN AUDIT REPORT ==="
echo "Generated: $(date)"
echo ""

echo "Service Status:"
systemctl is-active fail2ban

echo ""
echo "Jail Summary:"
fail2ban-client status | grep "Number of jail"

echo ""
echo "Active Bans:"
fail2ban-client status asterisk-sip | grep "Total banned"
fail2ban-client status asterisk-sip-enum | grep "Total banned"
fail2ban-client status asterisk-sip-flood | grep "Total banned"

echo ""
echo "Failed Registrations (past 24h):"
grep -c "Wrong password" /var/log/asterisk/messages

echo ""
echo "Recent Banked IPs:"
fail2ban-client status asterisk-sip | grep "Ban list" -A 5
