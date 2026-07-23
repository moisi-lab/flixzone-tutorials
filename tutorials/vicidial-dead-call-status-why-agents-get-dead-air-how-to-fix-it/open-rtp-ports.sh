#!/bin/bash
# Open the Asterisk RTP port range (10000-20000) in the firewall.
# Use the ufw OR the iptables section depending on your distro.

# --- ufw ---
ufw allow 10000:20000/udp comment "Asterisk RTP"
ufw allow 10000:20000/tcp comment "Asterisk RTP"
ufw reload

# --- iptables ---
iptables -I INPUT 1 -p udp --dport 10000:20000 -j ACCEPT
iptables -I INPUT 1 -p tcp --dport 10000:20000 -j ACCEPT
iptables-save > /etc/iptables/rules.v4
