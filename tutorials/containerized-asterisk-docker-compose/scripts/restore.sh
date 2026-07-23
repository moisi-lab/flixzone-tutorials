#!/bin/bash
# =============================================================================
# Asterisk Docker Stack - Restore from Backup
# Usage: ./restore.sh /path/to/asterisk-backup-YYYYMMDD_HHMMSS.tar.gz
# =============================================================================

set -e

BACKUP_FILE="$1"
RESTORE_DIR="/tmp/asterisk-restore-$$"

if [ -z "$BACKUP_FILE" ] || [ ! -f "$BACKUP_FILE" ]; then
    echo "Usage: $0 /path/to/asterisk-backup-*.tar.gz"
    exit 1
fi

# Source environment
set -a
source /opt/asterisk-docker/.env
set +a

echo "=== Asterisk Restore Starting ==="
echo "Backup file: $BACKUP_FILE"
echo ""
echo "WARNING: This will overwrite current data. Press Ctrl+C to abort."
echo "Continuing in 10 seconds..."
sleep 10

# Extract backup
mkdir -p "$RESTORE_DIR"
tar xzf "$BACKUP_FILE" -C "$RESTORE_DIR"
BACKUP_DATE=$(ls "$RESTORE_DIR")
BACKUP_PATH="$RESTORE_DIR/$BACKUP_DATE"

echo "Backup date: $BACKUP_DATE"

# Stop services
echo "Stopping services..."
cd /opt/asterisk-docker
docker compose down

# Restore database
if [ -f "$BACKUP_PATH/mariadb-all-databases.sql" ]; then
    echo "Restoring database..."
    docker compose up -d mariadb
    sleep 10    # Wait for MariaDB to be ready
    docker exec -i asterisk-mariadb mysql -u root -p"${DB_ROOT_PASSWORD}" \
        < "$BACKUP_PATH/mariadb-all-databases.sql"
    echo "  Database restored."
fi

# Restore configs
if [ -f "$BACKUP_PATH/configs.tar.gz" ]; then
    echo "Restoring configurations..."
    tar xzf "$BACKUP_PATH/configs.tar.gz" -C /opt/asterisk-docker/
    echo "  Configs restored."
fi

# Restore voicemail
if [ -f "$BACKUP_PATH/voicemail.tar.gz" ]; then
    echo "Restoring voicemail..."
    tar xzf "$BACKUP_PATH/voicemail.tar.gz" -C /opt/asterisk-docker/data/
    echo "  Voicemail restored."
fi

# Restore certificates
if [ -f "$BACKUP_PATH/certs.tar.gz" ]; then
    echo "Restoring certificates..."
    tar xzf "$BACKUP_PATH/certs.tar.gz" -C /opt/asterisk-docker/data/
    echo "  Certificates restored."
fi

# Start all services
echo "Starting all services..."
docker compose up -d

# Cleanup
rm -rf "$RESTORE_DIR"

echo "=== Restore Complete ==="
echo "Verify with: docker compose ps"
