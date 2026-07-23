# Tutorial 42: Kamailio Fundamentals — Installation, Routing, Authentication & TLS

Code companion for [the tutorial](https://flixzone.icu/tutorials/kamailio-fundamentals/).

| File | What it does |
|---|---|
| `install-kamailio.sh` | Add the official repo and install Kamailio + essential modules |
| `setup-database.sh` | Install MariaDB, configure kamctlrc, create the Kamailio DB with kamdbctl |
| `default-kamailio.conf` | /etc/default/kamailio startup options (user, shared memory) |
| `firewall-rules.sh` | UFW rules for SIP UDP/TCP/TLS ports |
| `kamailio-minimal.cfg` | Complete minimal working kamailio.cfg (registrar + proxy) |
| `kamailio-routing.cfg` | Complete routing config: registration, in-dialog, trunk routing |
| `kamailio-auth-proxy.cfg` | Complete config with digest authentication and IP-auth trunks |
| `kamailio-nat-aware.cfg` | Complete NAT-aware config with nathelper + RTPEngine |
| `setup-rtpengine.sh` | Write /etc/rtpengine/rtpengine.conf (control socket, port range) |
| `tls.cfg` | TLS profiles for server/client connections |
| `letsencrypt-tls.sh` | Obtain and deploy Let's Encrypt certificates for SIP TLS |
| `self-signed-tls.sh` | Generate self-signed certificates for testing |
| `setup-fail2ban.sh` | fail2ban filter + jail + rsyslog config for auth failures |
| `dispatcher-setup.sql` | Insert backend gateways into the dispatcher table |
| `dispatcher.list` | File-based dispatcher destination list |
| `kamailio-dispatcher.cfg` | Complete load-balancer config for 3 Asterisk backends with failover |
| `cdr-schema.sql` | acc/CDR table schema |
| `nginx-wss-proxy.conf` | Nginx reverse proxy for secure WebSocket (WSS) |
| `jssip-browser-client.html` | JsSIP browser softphone example |
| `kamailio-webrtc-gateway.cfg` | Complete WebRTC gateway config (WebSocket + RTPEngine bridging) |
| `asterisk-behind-kamailio.conf` | Asterisk pjsip.conf when running behind Kamailio |
| `kamailio-integration.cfg` | Complete integration config example (SBC in front of PBX) |
| `install-prometheus-exporter.sh` | Install kamailio_exporter binary + systemd unit |
| `kamailio-diag.sh` | Quick diagnostic script (service, sockets, registrations, dispatcher) |
