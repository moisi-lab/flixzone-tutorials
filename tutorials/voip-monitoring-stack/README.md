# Building a Complete VoIP Monitoring Stack with Docker

Code companion for [the tutorial](https://flixzone.icu/tutorials/voip-monitoring-stack/).

| File | What it does |
|---|---|
| `env.example` | Environment variables (passwords, IPs, ports, retention) — copy to `.env` |
| `docker-compose.yml` | The full 8-service stack: Grafana, Prometheus, Loki, Homer, heplify-server, Blackbox, Smokeping, PostgreSQL |
| `01-init-dbs.sql` | PostgreSQL init script creating the Homer user and databases |
| `prometheus.yml` | Prometheus scrape configuration for all exporters and Blackbox probes |
| `blackbox.yml` | Blackbox Exporter probe modules (ICMP, TCP SIP, HTTP) |
| `alerts.yml` | 14 Prometheus alert rules in 8 groups (trunks, RTP, resources, security, agents) |
| `loki-config.yml` | Loki config: TSDB v13 schema, filesystem storage, 7-day retention |
| `Targets` | Smokeping ping targets (VoIP servers + SIP providers) |
| `grafana-datasources.yml` | Grafana datasource provisioning (Prometheus, Loki, Homer, MySQL) |
| `grafana-dashboard-provider.yml` | Grafana dashboard folder provisioning |
| `asterisk_exporter.py` | Custom Prometheus exporter for Asterisk/ViciDial metrics on :9101 |
| `install-agents.sh` | One-command remote installer for heplify, node_exporter, promtail, asterisk_exporter |
| `backup-monitoring.sh` | Daily config backup with 7-day retention |
| `nginx-grafana.conf` | Optional nginx TLS reverse proxy in front of Grafana |
