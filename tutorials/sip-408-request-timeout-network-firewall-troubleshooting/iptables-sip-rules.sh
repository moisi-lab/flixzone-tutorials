#!/bin/bash
# Proper iptables firewall rules for a ViciDial system.
# Replace 203.0.113.50 with your carrier's IP.

# Allow SIP from your carrier (CRITICAL)
iptables -I INPUT -p udp --dport 5060 -s 203.0.113.50 -j ACCEPT
iptables -I INPUT -p tcp --dport 5060 -s 203.0.113.50 -j ACCEPT
iptables -I INPUT -p udp --dport 5061 -s 203.0.113.50 -j ACCEPT
iptables -I INPUT -p tcp --dport 5061 -s 203.0.113.50 -j ACCEPT

# Allow RTP audio stream (critical!)
iptables -I INPUT -p udp --dport 10000:20000 -s 203.0.113.50 -j ACCEPT

# Allow established/related connections
iptables -I INPUT -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT

# Allow loopback (internal communication)
iptables -I INPUT -i lo -j ACCEPT

# Outbound: Allow SIP to carrier
iptables -I OUTPUT -p udp --dport 5060 -d 203.0.113.50 -j ACCEPT
iptables -I OUTPUT -p tcp --dport 5060 -d 203.0.113.50 -j ACCEPT
iptables -I OUTPUT -p udp --dport 5061 -d 203.0.113.50 -j ACCEPT
iptables -I OUTPUT -p tcp --dport 5061 -d 203.0.113.50 -j ACCEPT

# Allow RTP outbound
iptables -I OUTPUT -p udp --dport 10000:20000 -d 203.0.113.50 -j ACCEPT

# Save rules permanently (iptables-persistent)
iptables-save > /etc/iptables/rules.v4
