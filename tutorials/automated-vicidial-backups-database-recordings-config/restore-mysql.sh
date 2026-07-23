#!/bin/bash
# Restore MySQL from backup
# Usage: ./restore-mysql.sh /path/to/backup.sql.gz

BACKUP_FILE="$1"

if [[ ! -f ${BACKUP_FILE} ]]; then
    echo "Backup file not found: ${BACKUP_FILE}"
    exit 1
fi

echo "Preparing to restore from: ${BACKUP_FILE}"
echo "This will DROP the current 'asterisk' database. Continue? [y/N]"
read -r response

if [[ ! "${response}" =~ ^[yY]$ ]]; then
    echo "Restore cancelled"
    exit 0
fi

# Stop ViciDial services to prevent connection conflicts
systemctl stop vicidial asterisk 2>/dev/null

# Create backup of current database before restore
mysqldump asterisk > /tmp/asterisk_backup_$(date +%s).sql

# Drop and restore
mysql -u root << EOF
DROP DATABASE IF EXISTS asterisk;
CREATE DATABASE asterisk DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
EOF

# Restore from backup
gunzip -c ${BACKUP_FILE} | mysql -u root asterisk

# Verify restoration
if mysql -u root -e "SELECT COUNT(*) FROM asterisk.vicidial_users LIMIT 1;" &>/dev/null; then
    echo "✓ Database restored successfully"
    systemctl start asterisk vicidial
else
    echo "✗ Restore verification failed"
    exit 1
fi
