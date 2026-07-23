#!/bin/bash
# /usr/local/bin/update-fail2ban-whitelist.sh
# Run daily via cron to whitelist all ViciDial carriers
# Crontab: 0 2 * * * /usr/local/bin/update-fail2ban-whitelist.sh

mysql -u root -pYOURPASSWORD -e "
SELECT DISTINCT carrier_ip FROM asterisk.vicidial_carrier_log
WHERE call_date > DATE_SUB(NOW(), INTERVAL 7 DAY)
AND carrier_ip IS NOT NULL
AND carrier_ip != '0.0.0.0';" | grep -v carrier_ip >> /etc/fail2ban/ip-whitelist.txt

# Remove duplicates
sort /etc/fail2ban/ip-whitelist.txt | uniq > /tmp/whitelist && mv /tmp/whitelist /etc/fail2ban/ip-whitelist.txt
fail2ban-client set asterisk-sip banip 0.0.0.0
