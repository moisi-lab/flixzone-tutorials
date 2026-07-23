#!/bin/bash
# Firewall rules for monitoring traffic

# --- On each VoIP server: allow monitoring server to scrape exporters ---
iptables -I INPUT -s YOUR_MONITORING_SERVER -p tcp --dport 9100 -j ACCEPT
iptables -I INPUT -s YOUR_MONITORING_SERVER -p tcp --dport 9101 -j ACCEPT

# Persist rules (distribution-dependent)
# CentOS/RHEL:
iptables-save > /etc/sysconfig/iptables

# openSUSE:
iptables-save > /etc/sysconfig/iptables

# Ubuntu/Debian:
iptables-save > /etc/iptables/rules.v4

# --- On the monitoring server: allow agents to push data ---
for SERVER_IP in SERVER_A_IP SERVER_B_IP SERVER_C_IP SERVER_D_IP; do
    iptables -I INPUT -s ${SERVER_IP} -p tcp --dport 3100 -j ACCEPT
    iptables -I INPUT -s ${SERVER_IP} -p udp --dport 9060 -j ACCEPT
    iptables -I INPUT -s ${SERVER_IP} -p tcp --dport 9060 -j ACCEPT
done

# Persist
iptables-save > /etc/iptables/rules.v4

# If the monitoring stack runs in Docker, use the DOCKER-USER chain instead of INPUT:
iptables -I DOCKER-USER -s SERVER_A_IP -p tcp --dport 3100 -j ACCEPT
iptables -I DOCKER-USER -s SERVER_A_IP -p udp --dport 9060 -j ACCEPT
