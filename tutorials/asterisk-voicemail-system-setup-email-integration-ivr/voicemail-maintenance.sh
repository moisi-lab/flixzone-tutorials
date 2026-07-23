#!/bin/bash
# Archive and delete old voicemail messages
# Install as: /usr/local/bin/voicemail-maintenance.sh
# Crontab: 0 2 * * * /usr/local/bin/voicemail-maintenance.sh >> /var/log/voicemail-maintenance.log 2>&1

VOICEMAIL_ROOT="/var/spool/asterisk/voicemail"
ARCHIVE_DIR="/backup/voicemail-archive"
RETENTION_DAYS=90

# Create archive directory
mkdir -p "$ARCHIVE_DIR"

# Find and archive messages older than 90 days
find "$VOICEMAIL_ROOT" -type f -name "*.wav" -mtime +$RETENTION_DAYS | while read file; do
    dir=$(dirname "$file")
    context=$(basename $(dirname "$dir"))
    mailbox=$(basename "$dir")

    # Create archive structure
    archive_path="$ARCHIVE_DIR/$context/$mailbox"
    mkdir -p "$archive_path"

    # Move file to archive
    mv "$file" "$archive_path/"

    # Also move metadata
    base=$(basename "$file" .wav)
    [ -f "$dir/$base.txt" ] && mv "$dir/$base.txt" "$archive_path/"
    [ -f "$dir/$base.gsm" ] && mv "$dir/$base.gsm" "$archive_path/"

    echo "$(date) - Archived: $file"
done

# Tar and compress old archives (>30 days old)
find "$ARCHIVE_DIR" -type f -mtime +30 | xargs tar -czf "$ARCHIVE_DIR/voicemail-$(date +%Y%m%d).tar.gz"

echo "Voicemail maintenance completed at $(date)"
