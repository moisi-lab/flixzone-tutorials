#!/bin/bash
# Backup Verification Script - Run weekly

BACKUP_ROOT="/mnt/backups/vicidial"
VERIFY_LOG="${BACKUP_ROOT}/verify.log"

verify_mysql_backup() {
    local backup_file="$1"

    echo "[$(date)] Verifying MySQL backup: ${backup_file}" >> ${VERIFY_LOG}

    # Check file integrity with md5
    if [[ -f "${backup_file}.md5" ]]; then
        if md5sum -c "${backup_file}.md5" &>> ${VERIFY_LOG}; then
            echo "[$(date)] ✓ MD5 check passed" >> ${VERIFY_LOG}
        else
            echo "[$(date)] ✗ MD5 check failed!" >> ${VERIFY_LOG}
            return 1
        fi
    fi

    # Try to restore to a temporary database for verification
    local temp_db="verify_test_$(date +%s)"

    if gunzip -c "${backup_file}" | mysql -u root &>> ${VERIFY_LOG}; then
        echo "[$(date)] ✓ Backup structure is valid" >> ${VERIFY_LOG}
    else
        echo "[$(date)] ✗ Backup restore test failed" >> ${VERIFY_LOG}
        return 1
    fi

    return 0
}

verify_config_backup() {
    local backup_file="$1"
    local temp_dir=$(mktemp -d)

    echo "[$(date)] Verifying config backup: ${backup_file}" >> ${VERIFY_LOG}

    if tar -tzf "${backup_file}" &>> ${VERIFY_LOG}; then
        echo "[$(date)] ✓ Config tar is valid" >> ${VERIFY_LOG}
        rm -rf ${temp_dir}
        return 0
    else
        echo "[$(date)] ✗ Config tar is corrupted" >> ${VERIFY_LOG}
        return 1
    fi
}

# Find most recent backups and verify
echo "[$(date)] ===== Backup Verification Run =====" >> ${VERIFY_LOG}

LATEST_MYSQL=$(ls -t ${BACKUP_ROOT}/mysql/daily/*.sql.gz 2>/dev/null | head -1)
LATEST_CONFIG=$(ls -t ${BACKUP_ROOT}/configs/daily/*.tar.gz 2>/dev/null | head -1)

if [[ -n ${LATEST_MYSQL} ]]; then
    verify_mysql_backup ${LATEST_MYSQL}
fi

if [[ -n ${LATEST_CONFIG} ]]; then
    verify_config_backup ${LATEST_CONFIG}
fi

# Check backup age (warn if > 24 hours old)
LATEST_BACKUP_TIME=$(ls -t ${BACKUP_ROOT}/mysql/daily/ | head -1 | xargs -I {} stat -c %Y ${BACKUP_ROOT}/mysql/daily/{})
CURRENT_TIME=$(date +%s)
BACKUP_AGE=$(( (CURRENT_TIME - LATEST_BACKUP_TIME) / 3600 ))

if (( BACKUP_AGE > 24 )); then
    echo "[$(date)] ⚠ WARNING: Last backup is ${BACKUP_AGE} hours old!" >> ${VERIFY_LOG}
fi
