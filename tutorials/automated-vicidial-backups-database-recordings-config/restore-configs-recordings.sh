#!/bin/bash
# Restore configuration files and call recordings from backup archives.
# Replace configs_YYYYMMDD_HHMMSS / recordings_YYYYMMDD_HHMMSS with the real filenames.

# --- Restore configuration files ---
# Inspect the archive first
tar -tzf /mnt/backups/vicidial/configs/daily/configs_YYYYMMDD_HHMMSS.tar.gz

# Restore specific config
tar -xzf /mnt/backups/vicidial/configs/daily/configs_YYYYMMDD_HHMMSS.tar.gz \
    -C / \
    --strip-components=1 \
    etc/asterisk/sip-vicidial.conf

# Or restore all configs
tar -xzf /mnt/backups/vicidial/configs/daily/configs_YYYYMMDD_HHMMSS.tar.gz -C /

# Reload Asterisk configuration
asterisk -rx "reload"

# --- Restore call recordings ---
# List recordings in backup
tar -tzf /mnt/backups/vicidial/recordings/daily/recordings_YYYYMMDD_HHMMSS.tar.gz | head -20

# Extract all recordings
tar -xzf /mnt/backups/vicidial/recordings/daily/recordings_YYYYMMDD_HHMMSS.tar.gz \
    -C /var/spool/asterisk/monitor/

# Fix ownership
chown -R asterisk:asterisk /var/spool/asterisk/monitor/
