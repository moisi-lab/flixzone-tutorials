#!/bin/bash
# Replicate backups to remote server via SFTP

BACKUP_ROOT="/mnt/backups/vicidial"
REMOTE_HOST="backup-server.example.com"
REMOTE_USER="vicidial-backup"
REMOTE_PATH="/backups/vicidial/"
SFTP_KEY="/root/.ssh/id_rsa_vicidial_backup"

replicate_to_remote() {
    local local_file="$1"
    local remote_file="$2"

    if ! scp -i ${SFTP_KEY} -q ${local_file} ${REMOTE_USER}@${REMOTE_HOST}:${REMOTE_PATH}${remote_file}; then
        echo "[$(date)] Failed to replicate ${local_file}" >> ${BACKUP_ROOT}/replicate.log
        return 1
    fi

    echo "[$(date)] Replicated ${local_file}" >> ${BACKUP_ROOT}/replicate.log
    return 0
}

# Replicate today's backups
for backup in $(find ${BACKUP_ROOT}/mysql/daily -type f -mtime -1); do
    replicate_to_remote "${backup}" "mysql/$(basename ${backup})"
done

for backup in $(find ${BACKUP_ROOT}/configs/daily -type f -mtime -1); do
    replicate_to_remote "${backup}" "configs/$(basename ${backup})"
done
