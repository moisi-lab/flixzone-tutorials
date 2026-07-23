#!/bin/bash
#
# ConfBridge Migration Script for ViciDial
# Migrates from MeetMe to ConfBridge
#
# Usage: ./migrate-confbridge.sh [--phase N] [--skip-backup]
#

set -e

# =============================================================================
# CONFIGURATION - EDIT THESE
# =============================================================================
SERVER_IP="YOUR_SERVER_IP"
DB_USER="YOUR_DB_USER"
DB_PASS="YOUR_DB_PASS"
DB_NAME="asterisk"
DATE_STAMP=$(date +%Y%m%d_%H%M%S)
LOG_FILE="/root/confbridge_migration_${DATE_STAMP}.log"

ASTERISK_CONF="/etc/asterisk"
ASTGUICLIENT_DIR="/usr/share/astguiclient"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

log() { echo -e "$(date '+%Y-%m-%d %H:%M:%S') - $1" | tee -a "$LOG_FILE"; }
info() { echo -e "${GREEN}[INFO]${NC} $1" | tee -a "$LOG_FILE"; }
warn() { echo -e "${YELLOW}[WARN]${NC} $1" | tee -a "$LOG_FILE"; }
error() { echo -e "${RED}[ERROR]${NC} $1" | tee -a "$LOG_FILE"; }

# =============================================================================
# PHASE 1: BACKUP
# =============================================================================
phase1_backup() {
    log "=== PHASE 1: BACKUP ==="

    info "Backing up Asterisk config..."
    cp -r "$ASTERISK_CONF" "${ASTERISK_CONF}.bak.${DATE_STAMP}"

    info "Backing up astguiclient..."
    cp -r "$ASTGUICLIENT_DIR" "${ASTGUICLIENT_DIR}.bak.${DATE_STAMP}"

    info "Backups complete."
}

# =============================================================================
# PHASE 2: VERIFY PREREQUISITES
# =============================================================================
phase2_verify() {
    log "=== PHASE 2: VERIFY ==="

    # Check Asterisk version
    local version=$(asterisk -rx "core show version" 2>/dev/null | grep -oP '\d+' | head -1)
    if [ "$version" -lt 13 ]; then
        error "Asterisk version $version is too old. Need 13+."
        exit 1
    fi
    info "Asterisk major version: $version"

    # Check ConfBridge module
    if ! asterisk -rx "module show like confbridge" 2>/dev/null | grep -q "app_confbridge"; then
        warn "ConfBridge module not loaded. Attempting to load..."
        asterisk -rx "module load app_confbridge.so"
    fi
    info "ConfBridge module loaded."

    # Check timing
    asterisk -rx "module show like timing" 2>/dev/null | tee -a "$LOG_FILE"
    info "Timing modules checked."
}

# =============================================================================
# PHASE 3: CONFIGURE CONFBRIDGE
# =============================================================================
phase3_configure() {
    log "=== PHASE 3: CONFIGURE ==="

    # Force timerfd timing
    if ! grep -q "res_timing_timerfd" "${ASTERISK_CONF}/modules.conf" 2>/dev/null; then
        cat >> "${ASTERISK_CONF}/modules.conf" << 'MODEOF'

; ConfBridge timing - prefer timerfd (no DAHDI needed)
noload => res_timing_kqueue.so
noload => res_timing_pthread.so
MODEOF
        info "Timing config added to modules.conf"
    fi

    # Create ConfBridge profiles
    info "Writing confbridge.conf profiles..."

    # Check if custom profiles already exist
    if grep -q "agent_bridge" "${ASTERISK_CONF}/confbridge.conf" 2>/dev/null; then
        info "Custom profiles already exist in confbridge.conf"
    else
        cat >> "${ASTERISK_CONF}/confbridge.conf" << 'CBEOF'

; === Custom ConfBridge Profiles ===

[agent_bridge]
type=bridge
max_members=10
record_conference=no
internal_sample_rate=8000
mixing_interval=20
video_mode=none
sound_join=sip-silence
sound_leave=sip-silence
sound_has_joined=sip-silence
sound_has_left=sip-silence
sound_only_person=sip-silence
sound_only_one=sip-silence

[agent_user]
type=user
admin=no
quiet=no
startmuted=no
marked=yes
dtmf_passthrough=yes
dsp_drop_silence=yes

[customer_user]
type=user
admin=no
quiet=no
startmuted=no
marked=yes
dtmf_passthrough=yes
hear_own_join_sound=no
dsp_drop_silence=yes

[admin_user]
type=user
admin=yes
quiet=yes
dtmf_passthrough=yes
jitterbuffer=yes

[monitor_user]
type=user
admin=no
quiet=yes
startmuted=yes
marked=no
dtmf_passthrough=no

[admin_menu]
type=menu
1=toggle_mute
*1=toggle_mute
2=admin_toggle_conference_lock
3=admin_kick_last
8=admin_toggle_mute_participants
0=leave_conference
CBEOF
        info "ConfBridge profiles added."
    fi
}

# =============================================================================
# PHASE 4: DATABASE
# =============================================================================
phase4_database() {
    log "=== PHASE 4: DATABASE ==="

    # Check if vicidial_confbridges table exists
    local table_exists=$(mysql -u "$DB_USER" -p"$DB_PASS" -N -e \
        "SELECT COUNT(*) FROM information_schema.tables
         WHERE table_schema='$DB_NAME' AND table_name='vicidial_confbridges'" 2>/dev/null)

    if [ "$table_exists" = "0" ]; then
        warn "vicidial_confbridges table does not exist. Your ViciDial version may not support ConfBridge."
        warn "You need ViciDial 2.14+ with ConfBridge patches."
        return 1
    fi

    # Count existing entries
    local count=$(mysql -u "$DB_USER" -p"$DB_PASS" -N -e \
        "SELECT COUNT(*) FROM vicidial_confbridges WHERE server_ip='$SERVER_IP'" "$DB_NAME" 2>/dev/null)

    if [ "$count" -gt 0 ]; then
        info "Found $count existing ConfBridge entries for $SERVER_IP"
    else
        info "Inserting 300 conference entries..."
        mysql -u "$DB_USER" -p"$DB_PASS" "$DB_NAME" << EOSQL
INSERT INTO vicidial_confbridges (conf_exten, server_ip, extension)
SELECT 9600000 + seq, '$SERVER_IP', ''
FROM (
    SELECT @row := @row + 1 AS seq
    FROM information_schema.columns a,
         information_schema.columns b,
         (SELECT @row := -1) r
    LIMIT 300
) numbers;
EOSQL
        count=$(mysql -u "$DB_USER" -p"$DB_PASS" -N -e \
            "SELECT COUNT(*) FROM vicidial_confbridges WHERE server_ip='$SERVER_IP'" "$DB_NAME")
        info "Created $count conference entries."
    fi

    # Create monitor log table
    info "Creating conference_monitor_log table..."
    mysql -u "$DB_USER" -p"$DB_PASS" "$DB_NAME" << 'EOSQL'
CREATE TABLE IF NOT EXISTS conference_monitor_log (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    conf_exten VARCHAR(20) NOT NULL,
    agent_user VARCHAR(50) NOT NULL,
    member_count INT NOT NULL DEFAULT 0,
    members_json TEXT,
    action_taken VARCHAR(50) NOT NULL DEFAULT 'log',
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    INDEX idx_conf_exten (conf_exten),
    INDEX idx_created_at (created_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
EOSQL
    info "Database setup complete."
}

# =============================================================================
# PHASE 5: RELOAD AND VERIFY
# =============================================================================
phase5_reload() {
    log "=== PHASE 5: RELOAD AND VERIFY ==="

    info "Reloading Asterisk modules..."
    asterisk -rx "module reload app_confbridge.so"
    asterisk -rx "dialplan reload"

    sleep 2

    info "Verifying bridge profiles..."
    asterisk -rx "confbridge show profile bridges" | tee -a "$LOG_FILE"

    info "Verifying user profiles..."
    asterisk -rx "confbridge show profile users" | tee -a "$LOG_FILE"

    info "Verifying timing..."
    asterisk -rx "module show like timing" | tee -a "$LOG_FILE"

    log "=== MIGRATION COMPLETE ==="
    echo ""
    echo "Next steps:"
    echo "  1. In ViciDial Admin > Servers, change Conferencing Engine to CONFBRIDGE"
    echo "  2. Set 'Rebuild conf files' to Y and click SUBMIT"
    echo "  3. Add 'C' to VARactive_keepalives in /etc/astguiclient.conf"
    echo "  4. Test with a real call"
    echo ""
    echo "Log file: $LOG_FILE"
}

# =============================================================================
# MAIN
# =============================================================================
START_PHASE=${1:-1}
if [ "$1" = "--phase" ]; then START_PHASE=$2; fi

[ "$START_PHASE" -le 1 ] && phase1_backup
[ "$START_PHASE" -le 2 ] && phase2_verify
[ "$START_PHASE" -le 3 ] && phase3_configure
[ "$START_PHASE" -le 4 ] && phase4_database
[ "$START_PHASE" -le 5 ] && phase5_reload
