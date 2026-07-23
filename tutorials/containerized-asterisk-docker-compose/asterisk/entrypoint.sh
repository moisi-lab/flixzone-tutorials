#!/bin/bash
set -e

# =============================================================================
# Asterisk Container Entrypoint
# - Processes config templates (envsubst)
# - Sets up ODBC configuration
# - Fixes permissions
# - Starts Asterisk with proper flags
# =============================================================================

echo "=== Asterisk Container Starting ==="
echo "Hostname: $(hostname)"
echo "Date: $(date -u '+%Y-%m-%d %H:%M:%S UTC')"

# ---- Step 1: Process configuration templates ----
# Any file ending in .template gets processed with envsubst
# Environment variables like ${PJSIP_EXTERNAL_IP} are replaced with values
echo "Processing configuration templates..."

TEMPLATE_DIR="/etc/asterisk/templates"
CONFIG_DIR="/etc/asterisk"

if [ -d "$TEMPLATE_DIR" ]; then
    for template in "$TEMPLATE_DIR"/*.template; do
        [ -f "$template" ] || continue
        filename=$(basename "$template" .template)
        echo "  Rendering: $filename"
        envsubst < "$template" > "$CONFIG_DIR/$filename"
    done
fi

# ---- Step 2: Process ODBC configuration ----
if [ -f "/etc/odbc.ini.template" ]; then
    echo "Rendering ODBC configuration..."
    envsubst < /etc/odbc.ini.template > /etc/odbc.ini
fi

# ---- Step 3: Set NAT/network variables ----
# Auto-detect public IP if not provided
if [ -z "$PJSIP_EXTERNAL_IP" ]; then
    echo "PJSIP_EXTERNAL_IP not set, auto-detecting..."
    PJSIP_EXTERNAL_IP=$(curl -s -4 --max-time 5 https://ifconfig.me || echo "")
    if [ -n "$PJSIP_EXTERNAL_IP" ]; then
        echo "  Detected external IP: $PJSIP_EXTERNAL_IP"
        export PJSIP_EXTERNAL_IP
    else
        echo "  WARNING: Could not detect external IP. NAT may not work correctly."
    fi
fi

# Re-process templates now that PJSIP_EXTERNAL_IP might be set
if [ -d "$TEMPLATE_DIR" ]; then
    for template in "$TEMPLATE_DIR"/*.template; do
        [ -f "$template" ] || continue
        filename=$(basename "$template" .template)
        envsubst < "$template" > "$CONFIG_DIR/$filename"
    done
fi

# ---- Step 4: Fix permissions ----
echo "Setting permissions..."
chown -R asterisk:asterisk /var/run/asterisk
chown -R asterisk:asterisk /var/log/asterisk
chown -R asterisk:asterisk /var/spool/asterisk
chown -R asterisk:asterisk /etc/asterisk
chown -R asterisk:asterisk /var/lib/asterisk

# ---- Step 5: Wait for database ----
if [ -n "$DB_HOST" ]; then
    echo "Waiting for database at $DB_HOST:${DB_PORT:-3306}..."
    for i in $(seq 1 30); do
        if curl -sf "telnet://$DB_HOST:${DB_PORT:-3306}" --max-time 2 >/dev/null 2>&1 || \
           bash -c "echo >/dev/tcp/$DB_HOST/${DB_PORT:-3306}" 2>/dev/null; then
            echo "  Database is ready!"
            break
        fi
        echo "  Attempt $i/30 - waiting..."
        sleep 2
    done
fi

# ---- Step 6: Start Asterisk ----
echo "Starting Asterisk..."
echo "Command: $@"

# If the command is 'asterisk', run as the asterisk user
if [ "$1" = "asterisk" ]; then
    exec "$@" -U asterisk -G asterisk
else
    exec "$@"
fi
