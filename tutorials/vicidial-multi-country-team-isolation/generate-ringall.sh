#!/bin/bash
# generate-ringall.sh -- Generate ring group dialplan
# Usage: ./generate-ringall.sh <ext_name> <start> <end> <timeout> <retries>
# Example: ./generate-ringall.sh ringall_country_a 2031 2070 4 25

EXT_NAME=$1
START=$2
END=$3
TIMEOUT=$4
RETRIES=$5

# Build the dial string (SIP/2031&SIP/2032&...&SIP/2070)
DIAL_STRING=""
for PHONE in $(seq $START $END); do
  if [ -z "$DIAL_STRING" ]; then
    DIAL_STRING="SIP/$PHONE"
  else
    DIAL_STRING="$DIAL_STRING&SIP/$PHONE"
  fi
done

echo "; $(echo $EXT_NAME | tr '_' ' ') -- phones $START-$END, ${TIMEOUT}s timeout, $RETRIES retries"
echo "exten => $EXT_NAME,1,Dial($DIAL_STRING,$TIMEOUT,tTo)"

for i in $(seq 2 $RETRIES); do
  echo "same => n,Dial($DIAL_STRING,$TIMEOUT,tTo)"
done

echo "same => n,Hangup()"
echo ""
