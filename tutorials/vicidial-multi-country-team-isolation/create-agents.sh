#!/bin/bash
# create-agents.sh -- Bulk create agent accounts
# Usage: ./create-agents.sh <start> <end> <user_group> <password>

START=$1
END=$2
GROUP=$3
PASS=$4

for ID in $(seq $START $END); do
  mysql -e "
    INSERT IGNORE INTO vicidial_users (
      user, pass, full_name, user_level, user_group,
      active, phone_login, phone_pass,
      agent_choose_ingroups, closer_default_blended
    ) VALUES (
      '$ID', '$PASS', 'Agent $ID', 1, '$GROUP',
      'Y', '$ID', '$PASS',
      1, 1
    );
  " asterisk
done

echo "Created agents $START-$END for group $GROUP"
