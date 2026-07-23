#!/bin/bash
# Provision SIP peers from database

mysql -u root -p asterisk -e "
SELECT extension, pass FROM vicidial_extensions WHERE active = 'Y'
" | while read ext pass; do
  echo "[$ext]" >> /etc/asterisk/sip-vicidial.conf
  echo "type=friend" >> /etc/asterisk/sip-vicidial.conf
  echo "secret=$pass" >> /etc/asterisk/sip-vicidial.conf
  echo "extension=$ext" >> /etc/asterisk/sip-vicidial.conf
done
