#!/bin/bash
# setup-ringall.sh -- Build /etc/asterisk/ringall.conf from generate-ringall.sh
# and reload Asterisk. Ensure extensions.conf has: #include ringall.conf

# Create the ring group config file
echo "[default]" > /etc/asterisk/ringall.conf
echo "" >> /etc/asterisk/ringall.conf

./generate-ringall.sh ringall_country_a 2031 2070 4 25 >> /etc/asterisk/ringall.conf
./generate-ringall.sh ringall_country_b 3031 3070 4 25 >> /etc/asterisk/ringall.conf
./generate-ringall.sh ringall_country_c 4031 4070 4 25 >> /etc/asterisk/ringall.conf

# Reload dialplan (ring group extensions)
asterisk -rx "dialplan reload"

# Verify dialplan extensions exist
asterisk -rx "dialplan show ringall_country_a@default"
asterisk -rx "dialplan show ringall_country_b@default"
asterisk -rx "dialplan show ringall_country_c@default"
