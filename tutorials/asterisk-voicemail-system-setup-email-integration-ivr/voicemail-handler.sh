#!/bin/bash

# ViciDial Voicemail Handler Script
# Called by Asterisk after voicemail recording
# Install as: /usr/local/bin/voicemail-handler.sh

VMBOX="$1"
CONTEXT="$2"
MAILBOX_DIR="/var/spool/asterisk/voicemail/${CONTEXT}/${VMBOX}"
CALLERID="$3"
DURATION="$4"

# Logging
LOG_FILE="/var/log/asterisk/voicemail-handler.log"
echo "$(date '+%Y-%m-%d %H:%M:%S') - Processing VM: Box=$VMBOX, Caller=$CALLERID, Duration=$DURATION" >> "$LOG_FILE"

# Get most recent message
LATEST_MSG=$(ls -t "$MAILBOX_DIR/new/"*.wav 2>/dev/null | head -1)

if [ -z "$LATEST_MSG" ]; then
    echo "$(date '+%Y-%m-%d %H:%M:%S') - ERROR: No message found for $VMBOX" >> "$LOG_FILE"
    exit 1
fi

# Convert to MP3 (optional, requires sox)
if command -v sox &> /dev/null; then
    MP3_FILE="${LATEST_MSG%.wav}.mp3"
    sox "$LATEST_MSG" -C 128 "$MP3_FILE" 2>> "$LOG_FILE"
    ATTACH_FILE="$MP3_FILE"
else
    ATTACH_FILE="$LATEST_MSG"
fi

# Query ViciDial database for mailbox owner info
AGENT_EMAIL=$(mysql -u DBUSER -pDBPASS asterisk -N -e \
    "SELECT email FROM vicidial_users WHERE extension='$VMBOX' LIMIT 1;" 2>/dev/null)

if [ -z "$AGENT_EMAIL" ]; then
    echo "$(date '+%Y-%m-%d %H:%M:%S') - WARNING: No email found for extension $VMBOX" >> "$LOG_FILE"
    exit 1
fi

# Send email with attachment
MAIL_SUBJECT="Voicemail from $CALLERID (${DURATION}s)"
MAIL_BODY="You have a new voicemail message.\n\nCaller: $CALLERID\nDuration: ${DURATION} seconds\nReceived: $(date '+%Y-%m-%d %H:%M:%S')\n\nPlease see attached audio file."

echo -e "$MAIL_BODY" | mutt -s "$MAIL_SUBJECT" -a "$ATTACH_FILE" -- "$AGENT_EMAIL" 2>> "$LOG_FILE"

echo "$(date '+%Y-%m-%d %H:%M:%S') - Email sent to $AGENT_EMAIL" >> "$LOG_FILE"

exit 0
