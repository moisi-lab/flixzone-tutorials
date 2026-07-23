#!/bin/bash
# generate-sip-peers.sh -- Generate SIP peer blocks for a phone range
# Usage: ./generate-sip-peers.sh <start> <end> <secret> >> /etc/asterisk/sip-vicidial.conf

START=$1
END=$2
SECRET=$3

echo ""
echo "; ============================================"
echo "; SIP peers $START-$END (auto-generated)"
echo "; Generated: $(date '+%Y-%m-%d %H:%M:%S')"
echo "; ============================================"

for EXT in $(seq $START $END); do
  cat <<EOF

[$EXT]
username=$EXT
secret=$SECRET
accountcode=$EXT
mailbox=$EXT
context=defaultlog
type=friend
host=dynamic
EOF
done
