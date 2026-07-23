#!/bin/bash
# /usr/local/bin/check_recordings.sh
# Cron: */5 * * * * /usr/local/bin/check_recordings.sh

CALLS=$(mysql -u root -p asterisk -sss -e "
SELECT COUNT(*) FROM vicidial_log
WHERE call_date > DATE_SUB(NOW(), INTERVAL 1 HOUR)
AND recording = 'Y'")

FILES=$(find /var/spool/asterisk/monitor/ -type f -mmin -60 | wc -l)

if [ "$CALLS" -gt 0 ] && [ "$FILES" -lt "$CALLS" ]; then
  echo "WARNING: Expected $CALLS recordings but found $FILES files"
  # Send alert email
  mail -s "ViciDial Recording Alert" admin@example.com
fi
