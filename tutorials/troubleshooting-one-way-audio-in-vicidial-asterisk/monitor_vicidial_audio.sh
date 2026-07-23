#!/bin/bash
# save as /usr/local/bin/monitor_vicidial_audio.sh
# Track active calls, codec mismatches, and RTP errors every 60 seconds

while true; do
    echo "=== $(date) ==="

    # Check active calls
    ACTIVE=$(asterisk -rx "core show calls" | grep "active calls" | awk '{print $1}')
    echo "Active calls: $ACTIVE"

    # Check codec mismatches
    MISMATCHES=$(grep -c "codec mismatch" /var/log/asterisk/messages)
    echo "Codec mismatches: $MISMATCHES"

    # Check RTP errors
    RTP_ERRS=$(grep -c "RTP.*error\|RTP.*timeout" /var/log/asterisk/messages)
    echo "RTP errors: $RTP_ERRS"

    sleep 60
done
