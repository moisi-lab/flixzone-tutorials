#!/bin/bash
# create-phones.sh -- Bulk create phones for one country
# Usage: ./create-phones.sh <start> <end> <user_group> <server_ip> <password>

START=$1
END=$2
GROUP=$3
SERVER_IP=$4
PASS=$5

for EXT in $(seq $START $END); do
  mysql -e "
    INSERT IGNORE INTO phones (
      extension, dialplan_number, voicemail_id, server_ip,
      login, pass, status, active_agent_login_server,
      phone_type, fullname, protocol, on_hook_agent,
      active, phone_context, conf_secret, user_group, server_phone_ring
    ) VALUES (
      '$EXT', '$EXT', '$EXT', '$SERVER_IP',
      '$EXT', '$PASS', 'ACTIVE', '$SERVER_IP',
      'SIP', 'Phone $EXT', 'SIP', 'N',
      'Y', 'defaultlog', '$PASS', '$GROUP', 'n'
    );
  " asterisk
done

echo "Created phones $START-$END for group $GROUP"
