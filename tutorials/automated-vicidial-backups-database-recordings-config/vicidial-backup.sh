#!/bin/bash
#
# ViciDial Complete Backup Script
# Backs up: MySQL database, recordings, configs, logs
# Usage: ./vicidial-backup.sh [full|quick]
# Full = all components, Quick = DB + configs only
#

set -o pipefail
trap 'echo "Backup interrupted at $(date)" | mail -s "ViciDial Backup Error" admin@example.com' EXIT

# ===== CONFIGURATION =====
BACKUP_ROOT="/mnt/backups/vicidial"
MYSQL_BACKUPS="${BACKUP_ROOT}/mysql"
RECORDING_BACKUPS="${BACKUP_ROOT}/recordings"
CONFIG_BACKUPS="${BACKUP_ROOT}/configs"
ARCHIVE_BACKUPS="${BACKUP_ROOT}/archives"

MYSQL_USER="root"
MYSQL_PASSWORD=""  # Leave empty to use ~/.my.cnf
MYSQL_HOST="localhost"
MYSQL_DB="asterisk"

ASTERISK_USER="asterisk"
BACKUP_USER="vicidial-backup"

LOG_FILE="${BACKUP_ROOT}/backup.log"
BACKUP_DATE=$(date +%Y%m%d_%H%M%S)
BACKUP_TIMESTAMP=$(date +%Y-%m-%d\ %H:%M:%S)

RETENTION_DAYS=7
COMPRESSION="pigz"  # faster than gzip; fallback to gzip
MAX_BACKUP_SIZE="50G"

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# ===== FUNCTION: Logging =====
log_info() {
    echo "[${BACKUP_TIMESTAMP}] [INFO] $1" | tee -a ${LOG_FILE}
}

log_error() {
    echo -e "${RED}[${BACKUP_TIMESTAMP}] [ERROR] $1${NC}" | tee -a ${LOG_FILE}
}

log_success() {
    echo -e "${GREEN}[${BACKUP_TIMESTAMP}] [SUCCESS] $1${NC}" | tee -a ${LOG_FILE}
}

# ===== FUNCTION: Check Prerequisites =====
check_prerequisites() {
    log_info "Checking prerequisites..."

    # Check if running as root or sudoer
    if [[ ${EUID} -ne 0 ]]; then
        log_error "This script must be run as root"
        exit 1
    fi

    # Check required commands
    for cmd in mysqldump mysql tar ${COMPRESSION:-gzip} md5sum; do
        if ! command -v ${cmd} &> /dev/null; then
            log_error "Required command not found: ${cmd}"
            exit 1
        fi
    done

    # Check ViciDial directories
    for dir in /etc/asterisk /var/spool/asterisk/monitor /usr/share/astguiclient; do
        if [[ ! -d ${dir} ]]; then
            log_error "ViciDial directory not found: ${dir}"
            exit 1
        fi
    done

    # Test MySQL connectivity
    if ! mysql -h ${MYSQL_HOST} -u ${MYSQL_USER} -e "SELECT 1;" &> /dev/null; then
        log_error "Cannot connect to MySQL at ${MYSQL_HOST}"
        exit 1
    fi

    # Check backup storage space
    AVAILABLE_SPACE=$(df ${BACKUP_ROOT} | awk 'NR==2 {print $4}')
    REQUIRED_SPACE=$(($(du -sb ${RECORDING_BACKUPS} 2>/dev/null | awk '{print $1}') + 10737418240)) # +10GB buffer

    if (( AVAILABLE_SPACE < REQUIRED_SPACE )); then
        log_error "Insufficient disk space. Available: ${AVAILABLE_SPACE}KB, Required: ${REQUIRED_SPACE}KB"
        exit 1
    fi

    log_success "All prerequisites met"
}

# ===== FUNCTION: Backup MySQL Database =====
backup_mysql() {
    log_info "Starting MySQL backup of database: ${MYSQL_DB}"

    local BACKUP_FILE="${MYSQL_BACKUPS}/daily/asterisk_${BACKUP_DATE}.sql"
    local BACKUP_COMPRESSED="${BACKUP_FILE}.${COMPRESSION:-gz}"

    # Use mysqldump with optimizations for large databases
    if ! mysqldump \
        -h ${MYSQL_HOST} \
        -u ${MYSQL_USER} \
        --single-transaction \
        --lock-tables=false \
        --routines \
        --triggers \
        --events \
        --master-data=2 \
        --flush-logs \
        ${MYSQL_DB} | \
        ${COMPRESSION:-gzip} > ${BACKUP_COMPRESSED}; then

        log_error "MySQL backup failed"
        rm -f ${BACKUP_COMPRESSED}
        return 1
    fi

    # Verify backup integrity
    local BACKUP_SIZE=$(du -h ${BACKUP_COMPRESSED} | awk '{print $1}')
    local LINE_COUNT=$(${COMPRESSION:-gzip} -dc ${BACKUP_COMPRESSED} | wc -l)

    if (( LINE_COUNT < 1000 )); then
        log_error "MySQL backup appears incomplete (only ${LINE_COUNT} lines)"
        rm -f ${BACKUP_COMPRESSED}
        return 1
    fi

    # Calculate checksum
    md5sum ${BACKUP_COMPRESSED} > "${BACKUP_COMPRESSED}.md5"

    log_success "MySQL backup completed: ${BACKUP_SIZE} (${LINE_COUNT} lines)"
    echo "${BACKUP_COMPRESSED}" >> ${LOG_FILE}

    return 0
}

# ===== FUNCTION: Backup Call Recordings =====
backup_recordings() {
    log_info "Starting call recordings backup"

    local RECORDINGS_DIR="/var/spool/asterisk/monitor"
    local BACKUP_FILE="${RECORDING_BACKUPS}/daily/recordings_${BACKUP_DATE}.tar.${COMPRESSION:-gz}"

    # Find recordings modified in last 24 hours
    local RECORDING_COUNT=$(find ${RECORDINGS_DIR} -type f -mtime -1 | wc -l)
    log_info "Found ${RECORDING_COUNT} recordings from last 24 hours"

    if (( RECORDING_COUNT == 0 )); then
        log_info "No new recordings to backup"
        return 0
    fi

    # Backup with tar + compression, excluding temp files
    if ! tar \
        --exclude='*.tmp' \
        --exclude='*.lock' \
        -C ${RECORDINGS_DIR} \
        -cf - \
        $(find ${RECORDINGS_DIR} -type f -mtime -1 -printf '%f\n' | head -c 100000) 2>/dev/null | \
        ${COMPRESSION:-gzip} > ${BACKUP_FILE}; then

        log_error "Recordings backup failed"
        rm -f ${BACKUP_FILE}
        return 1
    fi

    local BACKUP_SIZE=$(du -h ${BACKUP_FILE} | awk '{print $1}')
    md5sum ${BACKUP_FILE} > "${BACKUP_FILE}.md5"

    log_success "Recordings backup completed: ${BACKUP_SIZE}"
    echo "${BACKUP_FILE}" >> ${LOG_FILE}

    return 0
}

# ===== FUNCTION: Backup Configuration Files =====
backup_configs() {
    log_info "Starting configuration files backup"

    local BACKUP_FILE="${CONFIG_BACKUPS}/daily/configs_${BACKUP_DATE}.tar.gz"

    # Tar all critical config files
    if ! tar \
        --gzip \
        -cf ${BACKUP_FILE} \
        /etc/asterisk/sip-vicidial.conf \
        /etc/asterisk/extensions-vicidial.conf \
        /etc/asterisk/voicemail-vicidial.conf \
        /usr/share/astguiclient/config.php \
        /etc/asterisk/manager.conf \
        /etc/asterisk/iax.conf \
        2>/dev/null; then

        log_error "Config backup failed"
        rm -f ${BACKUP_FILE}
        return 1
    fi

    local BACKUP_SIZE=$(du -h ${BACKUP_FILE} | awk '{print $1}')
    md5sum ${BACKUP_FILE} > "${BACKUP_FILE}.md5"

    log_success "Config backup completed: ${BACKUP_SIZE}"
    echo "${BACKUP_FILE}" >> ${LOG_FILE}

    return 0
}

# ===== FUNCTION: Cleanup Old Backups =====
cleanup_old_backups() {
    log_info "Cleaning up backups older than ${RETENTION_DAYS} days"

    local DELETED_COUNT=0

    for backup_dir in ${MYSQL_BACKUPS}/daily ${RECORDING_BACKUPS}/daily ${CONFIG_BACKUPS}/daily; do
        if [[ -d ${backup_dir} ]]; then
            DELETED_COUNT=$(find ${backup_dir} -type f -mtime +${RETENTION_DAYS} -delete -print | wc -l)
            log_info "Deleted ${DELETED_COUNT} backups from ${backup_dir}"
        fi
    done

    log_success "Cleanup completed"
}

# ===== FUNCTION: Generate Backup Report =====
generate_report() {
    log_info "Generating backup report"

    local REPORT_FILE="${BACKUP_ROOT}/backup_report_${BACKUP_DATE}.txt"

    cat > ${REPORT_FILE} << EOF
=====================================
ViciDial Backup Report
Generated: ${BACKUP_TIMESTAMP}
=====================================

BACKUP SUMMARY:
$(du -sh ${MYSQL_BACKUPS}/daily ${RECORDING_BACKUPS}/daily ${CONFIG_BACKUPS}/daily 2>/dev/null)

TOTAL BACKUP SIZE:
$(du -sh ${BACKUP_ROOT} | awk '{print $1}')

MYSQL BACKUPS (Last 7 Days):
$(ls -lh ${MYSQL_BACKUPS}/daily/ 2>/dev/null | tail -7)

RECORDING BACKUPS (Last 7 Days):
$(ls -lh ${RECORDING_BACKUPS}/daily/ 2>/dev/null | tail -7)

CONFIG BACKUPS (Last 7 Days):
$(ls -lh ${CONFIG_BACKUPS}/daily/ 2>/dev/null | tail -7)

BACKUP INTEGRITY CHECKS:
$(for f in ${MYSQL_BACKUPS}/daily/*.md5; do
  if md5sum -c ${f} &>/dev/null; then
    echo "✓ $(basename ${f%.*})"
  else
    echo "✗ FAILED: $(basename ${f%.*})"
  fi
done)

EOF

    log_success "Report generated: ${REPORT_FILE}"
    cat ${REPORT_FILE} >> ${LOG_FILE}
}

# ===== FUNCTION: Send Alert Email =====
send_alert() {
    local subject="$1"
    local body="$2"
    local recipient="admin@example.com"

    echo "${body}" | mail -s "${subject}" ${recipient}
}

# ===== MAIN EXECUTION =====
main() {
    local BACKUP_MODE="${1:-full}"

    log_info "========== ViciDial Backup Started =========="
    log_info "Backup Mode: ${BACKUP_MODE}"

    check_prerequisites || exit 1

    case ${BACKUP_MODE} in
        full)
            backup_mysql || exit 1
            backup_recordings || exit 1
            backup_configs || exit 1
            cleanup_old_backups
            generate_report
            log_success "========== Full Backup Completed =========="
            ;;
        quick)
            backup_mysql || exit 1
            backup_configs || exit 1
            log_success "========== Quick Backup Completed =========="
            ;;
        *)
            log_error "Unknown backup mode: ${BACKUP_MODE}"
            exit 1
            ;;
    esac
}

main "$@"
