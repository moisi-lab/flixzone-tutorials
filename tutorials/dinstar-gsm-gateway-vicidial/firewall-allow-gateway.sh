#!/bin/bash
# Allow the Dinstar gateway's public IP through the ViciDial firewall,
# and whitelist it in fail2ban. Run on the ViciDial server.
# Replace GATEWAY_PUBLIC_IP and LINE_NUMBER with your actual values.

# Check current iptables rules to find the right insertion point
# Look for the line number of the final DROP/REJECT rule for UDP 5060
iptables -L INPUT -n --line-numbers | grep -E "5060|DROP"

# Insert an ACCEPT rule BEFORE the DROP rule
# Replace LINE_NUMBER with the position before the DROP
iptables -I INPUT LINE_NUMBER -p udp -s GATEWAY_PUBLIC_IP -j ACCEPT

# Verify the rule was added correctly
iptables -L INPUT -n --line-numbers | grep GATEWAY_PUBLIC_IP

# Save the rules so they persist after reboot
# On CentOS/ViciBox (openSUSE):
iptables-save > /etc/sysconfig/iptables
# On Debian/Ubuntu:
# iptables-save > /etc/iptables/rules.v4

# --- If your server uses ipset (common on ViciBox with many SIP providers) ---
# Check if there's an existing ipset for SIP providers
ipset list -name
# If there's a set like 'sip-providers', add the IP to it:
ipset add sip-providers GATEWAY_PUBLIC_IP
# Save ipset so it persists:
ipset save > /etc/ipset.conf

# --- fail2ban: check for and remove a ban, then whitelist permanently ---
fail2ban-client status asterisk | grep GATEWAY_PUBLIC_IP
fail2ban-client set asterisk unbanip GATEWAY_PUBLIC_IP
# Then add to /etc/fail2ban/jail.local (or jail.d/asterisk.local):
#   [asterisk]
#   ignoreip = 127.0.0.1/8 GATEWAY_PUBLIC_IP
systemctl restart fail2ban
