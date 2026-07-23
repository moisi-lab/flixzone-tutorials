#!/bin/bash
# setup-sip-peers.sh -- Append SIP peers for all three countries and reload.

# ALWAYS back up first
cp /etc/asterisk/sip-vicidial.conf /etc/asterisk/sip-vicidial.conf.bak.$(date +%Y%m%d)

# Generate and append peers for each country
./generate-sip-peers.sh 2001 2090 SecurePass123 >> /etc/asterisk/sip-vicidial.conf
./generate-sip-peers.sh 3001 3090 SecurePass123 >> /etc/asterisk/sip-vicidial.conf
./generate-sip-peers.sh 4001 4090 SecurePass123 >> /etc/asterisk/sip-vicidial.conf

# Reload SIP config (does NOT drop active calls)
asterisk -rx "sip reload"

# Verify peers are loaded
asterisk -rx "sip show peers" | grep -c "2[0-9][0-9][0-9]"   # Should show 90
asterisk -rx "sip show peers" | grep -c "3[0-9][0-9][0-9]"   # Should show 90
asterisk -rx "sip show peers" | grep -c "4[0-9][0-9][0-9]"   # Should show 90
