#!/bin/bash
# backup-monitoring.sh — Backup all monitoring configs
# Run daily via cron: 0 2 * * * /opt/monitoring/scripts/backup-monitoring.sh

BACKUP_DIR="/var/backups/monitoring"
DATE=$(date +%Y%m%d_%H%M%S)
TARGET="${BACKUP_DIR}/monitoring_${DATE}.tar.gz"

mkdir -p "${BACKUP_DIR}"

tar czf "${TARGET}" \
  /opt/monitoring/docker-compose.yml \
  /opt/monitoring/.env \
  /opt/monitoring/prometheus/ \
  /opt/monitoring/grafana/ \
  /opt/monitoring/loki/ \
  /opt/monitoring/smokeping/ \
  /opt/monitoring/scripts/ \
  2>/dev/null

# Keep last 7 backups, delete older ones
ls -t "${BACKUP_DIR}"/monitoring_*.tar.gz | tail -n +8 | xargs rm -f 2>/dev/null

echo "Backup saved: ${TARGET} ($(du -h ${TARGET} | cut -f1))"
