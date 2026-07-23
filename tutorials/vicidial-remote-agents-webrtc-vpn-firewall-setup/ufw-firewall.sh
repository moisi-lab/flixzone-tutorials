#!/bin/bash
# Simple UFW firewall rules for ViciDial remote agent setup

apt-get install -y ufw

# Default policies
ufw default deny incoming
ufw default allow outgoing

# Allow SSH (change 22 if using different port)
ufw allow 22/tcp

# Allow SIP
ufw allow 5060/udp
ufw allow 5060/tcp

# Allow RTP range
ufw allow 10000:20000/udp

# Allow WebRTC TURN
ufw allow 3478/tcp
ufw allow 3478/udp
ufw allow 3479/tcp
ufw allow 3479/udp
ufw allow 5349/tcp
ufw allow 5349/udp

# Allow OpenVPN
ufw allow 1194/udp

# Allow HTTPS for web UI
ufw allow 443/tcp

# Allow HTTP (redirect to HTTPS)
ufw allow 80/tcp

# Enable firewall
ufw enable
ufw status verbose
