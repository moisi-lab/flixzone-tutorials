#!/bin/bash
# /usr/local/bin/weekly-filter-report.sh
# Run via cron: 0 8 * * 1 /usr/local/bin/weekly-filter-report.sh
echo "=== Call Filter Report (past 7 days) ==="
echo ""
echo "--- Blacklisted ---"
grep "BLACKLISTED" /var/log/asterisk/messages | tail -7d | wc -l
echo "--- Blocked DIDs ---"
grep "BLOCKED-DID" /var/log/asterisk/messages | tail -7d | wc -l
echo "--- Anonymous Rejected ---"
grep "ANONYMOUS" /var/log/asterisk/messages | tail -7d | wc -l
echo "--- Non-UK-Mobile ---"
grep "NON-UK-MOBILE" /var/log/asterisk/messages | tail -7d | wc -l
echo "--- Spam/Recruiter ---"
grep "SPAM-BLOCKED" /var/log/asterisk/messages | tail -7d | wc -l
