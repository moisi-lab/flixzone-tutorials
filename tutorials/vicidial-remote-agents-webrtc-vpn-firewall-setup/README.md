# ViciDial Remote Agents — WebRTC, VPN & Firewall Setup

Code companion for [the tutorial](https://flixzone.icu/tutorials/vicidial-remote-agents-webrtc-vpn-firewall-setup/).

| File | What it does |
|------|--------------|
| `sip-vicidial-webrtc.conf` | WebRTC settings and DTLS/agent peer template for `/etc/asterisk/sip-vicidial.conf` |
| `generate-dtls-certs.sh` | Generates self-signed DTLS certificates for Asterisk WebRTC |
| `pjsip-vicidial.conf` | PJSIP WebSocket transport and WebRTC endpoint template (modern alternative to chan_sip) |
| `extensions-vicidial-webrtc.conf` | Dialplan contexts routing remote WebRTC agent calls |
| `turnserver.conf` | coturn TURN/STUN server configuration for NAT traversal |
| `setup-openvpn.sh` | Installs OpenVPN, generates PKI certificates, enables IP forwarding/NAT, starts the service |
| `openvpn-server.conf` | OpenVPN server configuration (`/etc/openvpn/server.conf`) |
| `agent-template.ovpn` | Client VPN profile template for remote agent laptops |
| `ufw-firewall.sh` | Simple UFW rules opening SIP, RTP, TURN, VPN, and web ports |
| `vicidial-firewall.sh` | Production iptables rules with connection tracking and brute-force rate limiting |
| `nginx-vicidial.conf` | Nginx HTTPS reverse proxy: agent screen, WebSocket endpoint, VPN-restricted admin |
| `remote-agent-setup.sql` | Creates the remote agent user, test campaign, assignment, and activity report |
| `build-agent-package.sh` | Bundles VPN profile and setup instructions into a distributable tarball |
| `vicidial-remote-logrotate.conf` | Logrotate rules for OpenVPN and coturn logs |
