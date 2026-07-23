cat > /etc/fail2ban/filter.d/kamailio.conf << 'EOF'
[Definition]
failregex = AUTH_FAILED:.*from=<HOST>
ignoreregex =
EOF

cat > /etc/fail2ban/jail.d/kamailio.conf << 'EOF'
[kamailio]
enabled  = true
filter   = kamailio
logpath  = /var/log/kamailio/kamailio.log
maxretry = 5
findtime = 300
bantime  = 3600
action   = iptables-allports[name=kamailio, protocol=all]
EOF

# Make sure Kamailio logs to a file (rsyslog)
cat > /etc/rsyslog.d/kamailio.conf << 'EOF'
local0.*    /var/log/kamailio/kamailio.log
EOF

mkdir -p /var/log/kamailio
systemctl restart rsyslog
systemctl restart fail2ban
