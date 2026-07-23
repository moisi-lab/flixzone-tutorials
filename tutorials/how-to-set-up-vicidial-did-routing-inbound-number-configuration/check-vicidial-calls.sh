#!/bin/bash
# check_vicidial_calls.sh
while true; do
  ACTIVE_CALLS=$(asterisk -rx "core show channels" | grep -c "SIP/")
  QUEUED_CALLS=$(asterisk -rx "queue show sales_001" | grep -c "wait:")

  echo "$(date): Active Calls: $ACTIVE_CALLS | Queued: $QUEUED_CALLS"

  sleep 5
done
