#!/bin/bash
# Backup Health Monitor - Run hourly

BACKUP_ROOT="/mnt/backups/vicidial"
ALERT_EMAIL="admin@example.com"
ALERT_THRESHOLD=86400  # 24 hours in seconds

check_backup_freshness() {
    local backup_dir="$1"
    local backup_name="$2"

    if [[ ! -d ${backup_dir} ]]; then
        send_alert "CRITICAL" "${backup_name} backup directory missing: ${backup_dir}"
        return 1
    fi

    local latest_backup=$(find ${backup_dir} -type f -name "*.gz" -o -name "*.sql" | sort -r | head -1)

    if [[ -z ${latest_backup} ]]; then
        send_alert "CRITICAL" "No backups found in ${backup_name}"
        return 1
    fi

    local backup_time=$(stat -c %Y "${latest_backup}")
    local current_time=$(date +%s)
    local backup_age=$((current_time - backup_time))

    if (( backup_age > ALERT_THRESHOLD )); then
        send_alert "WARNING" "${backup_name} backup is ${backup_age} seconds old"
        return 1
    fi

    return 0
}

send_alert() {
    local severity="$1"
    local message="$2"

    echo "${message}" | mail -s "[${severity}] ViciDial Backup Alert" ${ALERT_EMAIL}
    echo "[$(date)] ${severity}: ${message}" >> ${BACKUP_ROOT}/health.log
}

# Run checks
check_backup_freshness "${BACKUP_ROOT}/mysql/daily" "MySQL"
check_backup_freshness "${BACKUP_ROOT}/configs/daily" "Config"
check_backup_freshness "${BACKUP_ROOT}/recordings/daily" "Recordings"
