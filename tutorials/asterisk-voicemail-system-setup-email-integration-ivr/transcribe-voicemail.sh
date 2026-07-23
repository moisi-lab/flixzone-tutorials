#!/bin/bash
# /usr/local/bin/transcribe-voicemail.sh
# Transcribe a voicemail WAV via Google Speech-to-Text and store in DB

VM_FILE="$1"
OUTPUT_FILE="${VM_FILE%.wav}.txt"

# Convert WAV to FLAC (Google requires)
flac "$VM_FILE" -o "${VM_FILE%.wav}.flac"

# Send to Google Speech-to-Text API
curl -X POST \
  --data-binary @"${VM_FILE%.wav}.flac" \
  -H "Content-Type: audio/flac" \
  "https://www.google.com/speech-api/json?output=json&client=chromium&key=YOUR_API_KEY" \
  > "$OUTPUT_FILE"

# Extract text from response
TRANSCRIPT=$(python3 -c "
import json
import sys
with open('$OUTPUT_FILE') as f:
    data = json.load(f)
    if 'result' in data and len(data['result']) > 0:
        print(data['result'][0]['alternative'][0]['transcript'])
" 2>/dev/null)

# Update database with transcript
mysql -u DBUSER -pDBPASS asterisk -e \
    "INSERT INTO voicemail_transcripts (vm_file, transcript, created_date) \
     VALUES ('$VM_FILE', '$TRANSCRIPT', NOW());"

echo "Transcription complete: $TRANSCRIPT"
