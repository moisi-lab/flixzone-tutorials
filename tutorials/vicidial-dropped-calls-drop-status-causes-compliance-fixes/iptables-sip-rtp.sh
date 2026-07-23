#!/bin/bash
# Firewall rules for SIP and RTP traffic

# List current iptables rules for SIP/RTP
sudo iptables -L -n -v | grep -E '5060|5061|10000'

# Typical needed rules:
sudo iptables -A INPUT -p udp --dport 5060 -j ACCEPT
sudo iptables -A INPUT -p udp --dport 5060:5090 -j ACCEPT
sudo iptables -A INPUT -p udp --dport 10000:20000 -j ACCEPT
