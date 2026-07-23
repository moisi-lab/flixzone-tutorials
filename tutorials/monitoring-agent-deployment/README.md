# Deploying Monitoring Agents on VoIP Servers

Code companion for [the tutorial](https://flixzone.icu/tutorials/monitoring-agent-deployment/).

| File | What it does |
|------|--------------|
| install-agents.sh | One-shot SSH deployment of all four agents (heplify, node_exporter, promtail, asterisk_exporter) to a remote VoIP server |
| promtail-config.yml | Standalone promtail config: Asterisk, ViciDial and syslog scrape jobs pushing to Loki |
| node_exporter.service | systemd unit for node_exporter (port 9100) |
| promtail.service | systemd unit for promtail |
| heplify.service | systemd unit for heplify SIP capture (HEP to Homer, OPTIONS/NOTIFY filtered) |
| asterisk_exporter.service | systemd unit for the custom Asterisk/ViciDial exporter (port 9101) |
| prometheus-scrape-config.yml | Prometheus scrape config for node/asterisk exporters across all servers |
| firewall-rules.sh | iptables rules on both sides (scrape ports 9100/9101, push ports 3100/9060) |
| verify-agents.sh | Post-install verification commands for VoIP server and monitoring server |
| update-node-exporter.sh | Bulk node_exporter update loop across all servers |
