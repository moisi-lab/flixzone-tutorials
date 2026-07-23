#!/bin/bash
# Open SIP port 5060 in the firewall

# Check iptables rules
sudo iptables -L -n | grep 5060

# If nothing, add rule (CentOS/RHEL with firewalld):
sudo firewall-cmd --permanent --add-port=5060/udp
sudo firewall-cmd --permanent --add-port=5060/tcp
sudo firewall-cmd --reload

# Or with iptables directly:
sudo iptables -I INPUT -p udp --dport 5060 -j ACCEPT
sudo iptables -I INPUT -p tcp --dport 5060 -j ACCEPT
sudo service iptables save
