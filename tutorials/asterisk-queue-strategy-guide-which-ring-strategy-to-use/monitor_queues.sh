#!/bin/bash
# /usr/local/bin/monitor_queues.sh
# Track queue/strategy effectiveness by logging "queue show" every 5 minutes.
# Run in background: nohup /usr/local/bin/monitor_queues.sh > /dev/null 2>&1 &

LOGFILE="/var/log/queue_monitor.log"

while true; do
  TIMESTAMP=$(date '+%Y-%m-%d %H:%M:%S')

  echo "=== $TIMESTAMP ===" >> $LOGFILE
  asterisk -rx "queue show" >> $LOGFILE 2>&1

  echo "" >> $LOGFILE
  sleep 300  # Check every 5 minutes
done
