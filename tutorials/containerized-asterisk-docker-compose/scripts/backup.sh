#!/bin/bash
# =============================================================================
# Asterisk Docker Stack - Full Backup
# Backs up: MariaDB dump, recordings, voicemail, configs, certificates
# =============================================================================

set -e

BACKUP_DIR="/opt/asterisk-docker/backups"
DATE=$(date '+%Y%m%d_%H%M%S')
BACKUP_PATH="$BACKUP_DIR/$DATE"
RETENTION_DAYS=30

# Source environment
set -a
source /opt/asterisk-docker/.env
set +a

echo "=== Asterisk Backup Starting: $DATE ==="

mkdir -p "$BACKUP_PATH"

# ---- 1. Database dump ----
echo "Backing up MariaDB..."
docker exec asterisk-mariadb mysqldump \
    -u root -p"${DB_ROOT_PASSWORD}" \
    --all-databases \
    --single-transaction \
    --routines \
    --triggers \
    --events \
    > "$BACKUP_PATH/mariadb-all-databases.sql"
echo "  Database dump: $(du -sh "$BACKUP_PATH/mariadb-all-databases.sql" | cut -f1)"

# ---- 2. Configuration files ----
echo "Backing up configuration..."
tar czf "$BACKUP_PATH/configs.tar.gz" \
    -C /opt/asterisk-docker \
    asterisk/configs/ \
    nginx/ \
    coturn/ \
    docker-compose.yml \
    .env

# ---- 3. Voicemail ----
echo "Backing up voicemail..."
if [ -d "/opt/asterisk-docker/data/voicemail" ] && [ "$(ls -A /opt/asterisk-docker/data/voicemail 2>/dev/null)" ]; then
    tar czf "$BACKUP_PATH/voicemail.tar.gz" \
        -C /opt/asterisk-docker/data voicemail/
    echo "  Voicemail: $(du -sh "$BACKUP_PATH/voicemail.tar.gz" | cut -f1)"
else
    echo "  Voicemail: empty, skipped"
fi

# ---- 4. Certificates ----
echo "Backing up certificates..."
if [ -d "/opt/asterisk-docker/data/certs" ]; then
    tar czf "$BACKUP_PATH/certs.tar.gz" \
        -C /opt/asterisk-docker/data certs/
fi

# ---- 5. Recordings (optional - can be very large) ----
# Uncomment to include recordings in backup
# echo "Backing up recordings..."
# tar czf "$BACKUP_PATH/recordings.tar.gz" \
#     -C /opt/asterisk-docker/data recordings/

# ---- 6. Create manifest ----
echo "Creating backup manifest..."
cat > "$BACKUP_PATH/manifest.txt" <<MANIFEST
Asterisk Docker Backup
Date: $(date)
Host: $(hostname)
Docker Compose Project: ${COMPOSE_PROJECT_NAME}

Files:
$(ls -lh "$BACKUP_PATH/")

Container Status:
$(docker compose -f /opt/asterisk-docker/docker-compose.yml ps 2>/dev/null)

Asterisk Version:
$(docker exec asterisk asterisk -V 2>/dev/null || echo "not running")

Database Size:
$(docker exec asterisk-mariadb mysql -u root -p"${DB_ROOT_PASSWORD}" -e "SELECT table_schema AS db, ROUND(SUM(data_length + index_length) / 1024 / 1024, 2) AS 'Size (MB)' FROM information_schema.tables GROUP BY table_schema;" 2>/dev/null || echo "not available")
MANIFEST

# ---- 7. Compress entire backup ----
echo "Compressing backup..."
tar czf "$BACKUP_DIR/asterisk-backup-$DATE.tar.gz" -C "$BACKUP_DIR" "$DATE/"
rm -rf "$BACKUP_PATH"
echo "Final backup: $(du -sh "$BACKUP_DIR/asterisk-backup-$DATE.tar.gz" | cut -f1)"

# ---- 8. Cleanup old backups ----
echo "Cleaning up backups older than $RETENTION_DAYS days..."
find "$BACKUP_DIR" -name "asterisk-backup-*.tar.gz" -mtime +${RETENTION_DAYS} -delete

echo "=== Backup Complete ==="
