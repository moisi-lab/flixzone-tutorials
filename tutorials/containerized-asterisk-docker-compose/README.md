# Tutorial 38: Containerized Asterisk — Production Docker Compose Stack

Code companion for [the tutorial](https://flixzone.icu/tutorials/containerized-asterisk-docker-compose/).

| File | What it does |
|---|---|
| `docker-compose.yml` | Full stack definition: Asterisk, MariaDB, Redis, Nginx, Certbot, Coturn, ARI app, Promtail |
| `docker-compose.scale.yml` | Multi-instance Asterisk behind a Kamailio dispatcher for scaling |
| `.env` | Environment variables (IPs, domains, passwords) consumed by the stack — customize before use |
| `asterisk/Dockerfile` | Multi-stage build compiling Asterisk 21 from source with selected modules (~250 MB image) |
| `asterisk/entrypoint.sh` | Container entrypoint: renders config templates with envsubst, fixes permissions, waits for DB |
| `asterisk/prometheus-exporter.py` | Sidecar exporter exposing Asterisk metrics (channels, calls, endpoints) via AMI |
| `asterisk/configs/pjsip.conf.template` | PJSIP transports (UDP/TCP/TLS/WSS), NAT settings, endpoint templates, sample extensions |
| `asterisk/configs/extensions.conf.template` | Dialplan: internal calls, ring groups, conferences, IVR, voicemail, ARI routing |
| `asterisk/configs/modules.conf` | Explicit module load/noload list |
| `asterisk/configs/http.conf.template` | Built-in HTTP server config for ARI/WebSocket |
| `asterisk/configs/ari.conf.template` | ARI user credentials |
| `asterisk/configs/rtp.conf` | RTP port range, STUN, ICE support |
| `asterisk/configs/cdr.conf` | CDR core settings |
| `asterisk/configs/cdr_adaptive_odbc.conf` | CDR-to-MariaDB mapping via ODBC |
| `asterisk/configs/res_odbc.conf.template` | ODBC connection pool to MariaDB |
| `asterisk/configs/odbc.ini.template` | unixODBC DSN definition |
| `asterisk/configs/voicemail.conf.template` | Voicemail contexts and mailboxes |
| `asterisk/configs/confbridge.conf` | ConfBridge bridge/user/admin profiles |
| `asterisk/configs/sorcery.conf` | Maps PJSIP objects to realtime database tables |
| `asterisk/configs/extconfig.conf` | Maps Asterisk subsystems to ODBC tables |
| `asterisk/configs/manager.conf.template` | AMI config used by the Prometheus exporter |
| `mariadb/init/01-schema.sql` | Database schema: CDR, PJSIP realtime tables, voicemail, queues |
| `ari-app/app.py` | Python ARI auto-attendant (IVR) application over REST + WebSocket |
| `ari-app/requirements.txt` | Python dependencies for the ARI app |
| `ari-app/Dockerfile` | Container image for the ARI app |
| `nginx/nginx.conf` | Reverse proxy: TLS termination, ARI/WebSocket proxying, web phone hosting |
| `nginx/webphone/index.html` | Browser softphone built on SIP.js (WebRTC) |
| `coturn/turnserver.conf` | TURN/STUN server config for WebRTC NAT traversal |
| `promtail/config.yml` | Promtail scrape config shipping Asterisk logs to Loki |
| `scripts/host-setup.sh` | Host prep: install Docker + Compose, open firewall ports, create project dirs |
| `scripts/backup.sh` | Full stack backup (DB dump, configs, voicemail, certs) with retention |
| `scripts/restore.sh` | Restore the stack from a backup archive |
| `scripts/cleanup-recordings.sh` | Cron job deleting recordings older than N days |
| `scripts/upload-recording.sh` | MixMonitor post-recording hook uploading recordings to S3 |
| `scripts/blue-green-deploy.sh` | Blue-green container upgrade procedure |
| `scripts/logrotate-asterisk.conf` | Logrotate policy for Asterisk log files |
