#!/bin/bash
# /usr/local/bin/extract_backtrace.sh
# Unattended backtrace generation from a core file.
# Usage: /usr/local/bin/extract_backtrace.sh /var/spool/asterisk/core-asterisk-12345-1700731920

CORE_FILE=$1
BINARY="/usr/sbin/asterisk"
OUTPUT="${CORE_FILE}.backtrace.txt"

gdb -batch \
  -ex "thread apply all bt full" \
  -ex "quit" \
  $BINARY $CORE_FILE > $OUTPUT 2>&1

echo "Backtrace written to: $OUTPUT"
cat $OUTPUT
