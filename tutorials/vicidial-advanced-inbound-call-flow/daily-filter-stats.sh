#!/bin/bash
# /usr/local/bin/daily-filter-stats.sh
# Cron: 0 23 * * * /usr/local/bin/daily-filter-stats.sh >> /var/log/filter-stats.log

DATE=$(date +%Y-%m-%d)
LOG="/var/log/asterisk/messages"

echo "=== Filter Stats for $DATE ==="
echo "Blacklisted:    $(grep "$DATE" $LOG | grep -c 'BLACKLISTED')"
echo "Blocked DIDs:   $(grep "$DATE" $LOG | grep -c 'BLOCKED-DID')"
echo "Anonymous:      $(grep "$DATE" $LOG | grep -c 'ANONYMOUS')"
echo "Non-UK-Mobile:  $(grep "$DATE" $LOG | grep -c 'NON-UK-MOBILE')"
echo "Spam/Recruiter: $(grep "$DATE" $LOG | grep -c 'SPAM-BLOCKED')"
echo "Total rejected: $(grep "$DATE" $LOG | grep -cE '(BLACKLISTED|BLOCKED-DID|ANONYMOUS|NON-UK-MOBILE|SPAM-BLOCKED)')"
echo "Total inbound:  $(grep "$DATE" $LOG | grep -c 'FILTERS PASSED')"
echo "---"
