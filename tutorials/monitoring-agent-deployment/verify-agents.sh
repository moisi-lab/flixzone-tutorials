#!/bin/bash
# Verify all four agents after running install-agents.sh

# === Run on the VoIP server ===
# --- 1. node_exporter ---
systemctl status node_exporter
# Should show: active (running)

curl -s http://localhost:9100/metrics | head -5
# Should show Prometheus metric lines

# --- 2. promtail ---
systemctl status promtail
# Should show: active (running)

curl -s http://localhost:9080/targets
# Should show each scrape target and its status

curl -s http://localhost:9080/ready
# Should return: "ready"

# --- 3. heplify ---
systemctl status heplify
# Should show: active (running)

journalctl -u heplify --no-pager -n 10
# Should show capture statistics (packets captured/sent)

# --- 4. asterisk_exporter ---
systemctl status asterisk_exporter
# Should show: active (running)

curl -s http://localhost:9101/metrics | grep "asterisk_active_calls"
# Should show the current call count

# === Run on the monitoring server ===
# --- Prometheus targets (check all UP) ---
curl -s http://localhost:9090/api/v1/targets | python3 -m json.tool | grep -A2 '"health"'

# --- Query node_exporter data ---
curl -s --data-urlencode 'query=up{job="node"}' http://localhost:9090/api/v1/query \
    | python3 -m json.tool

# --- Query asterisk_exporter data ---
curl -s --data-urlencode 'query=asterisk_active_calls' http://localhost:9090/api/v1/query \
    | python3 -m json.tool

# --- Check Loki is receiving logs ---
curl -s -G --data-urlencode 'query={server="alpha"}' \
    --data-urlencode 'limit=5' \
    http://localhost:3100/loki/api/v1/query_range

# --- Check Homer is receiving SIP ---
# Look at heplify-server logs for packet counts
docker logs --tail 10 heplify-server
