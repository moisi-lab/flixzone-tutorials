#!/bin/bash
# create-extensions.sh
# Creates 10 SIP extensions (1001-1010) for FreeSWITCH

DIRECTORY="/etc/freeswitch/directory/default"

declare -A USERS=(
  [1001]="Alice Johnson:sales"
  [1002]="Bob Williams:sales"
  [1003]="Carol Davis:sales"
  [1004]="Dan Miller:support"
  [1005]="Eve Wilson:support"
  [1006]="Frank Brown:support"
  [1007]="Grace Taylor:billing"
  [1008]="Hank Anderson:billing"
  [1009]="Ivy Martinez:management"
  [1010]="Jack Thompson:management"
)

for EXT in "${!USERS[@]}"; do
  IFS=':' read -r NAME GROUP <<< "${USERS[$EXT]}"

  # Generate a random password
  PASS=$(openssl rand -base64 12 | tr -dc 'A-Za-z0-9' | head -c 16)

  cat > "${DIRECTORY}/${EXT}.xml" << XMLEOF
<include>
  <user id="${EXT}">
    <params>
      <param name="password" value="${PASS}"/>
      <param name="vm-password" value="${EXT}"/>
    </params>
    <variables>
      <variable name="toll_allow" value="domestic,local"/>
      <variable name="accountcode" value="${EXT}"/>
      <variable name="user_context" value="default"/>
      <variable name="effective_caller_id_name" value="${NAME}"/>
      <variable name="effective_caller_id_number" value="${EXT}"/>
      <variable name="outbound_caller_id_name" value="My Company"/>
      <variable name="outbound_caller_id_number" value="15551234567"/>
      <variable name="callgroup" value="${GROUP}"/>
    </variables>
  </user>
</include>
XMLEOF

  echo "Created ${EXT} — ${NAME} (${GROUP}) — Password: ${PASS}"
done

chown -R freeswitch:freeswitch "${DIRECTORY}"
echo ""
echo "Done. Run 'fs_cli -x reloadxml' to apply."
echo "IMPORTANT: Save the passwords above — they will not be displayed again."
