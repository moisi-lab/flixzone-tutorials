#!/bin/bash
# upload-recording.sh - Called by Asterisk MixMonitor as post-recording command
# MixMonitor(/var/spool/asterisk/monitor/${UNIQUEID}.wav,b,/usr/local/bin/upload-recording.sh ^{UNIQUEID})

RECORDING_FILE="/var/spool/asterisk/monitor/$1.wav"
S3_BUCKET="s3://your-bucket/recordings"

if [ -f "$RECORDING_FILE" ]; then
    aws s3 cp "$RECORDING_FILE" "$S3_BUCKET/$(date +%Y/%m/%d)/$1.wav" \
        --storage-class STANDARD_IA
    # Optionally delete local copy after upload
    # rm "$RECORDING_FILE"
fi
