#!/bin/bash
# Tiered checks for missing ViciDial recordings (file system + Asterisk runtime).

# --- Tier 2: File system checks ---
ls -ld /var/spool/asterisk/monitor/ || echo "FAIL: Directory missing"
touch /var/spool/asterisk/monitor/test.txt && rm /var/spool/asterisk/monitor/test.txt && echo "PASS: Write permission OK" || echo "FAIL: Permission denied"
df -h /var/spool/asterisk/ | tail -1 | awk '{print $5}' | sed 's/%//' | awk '{if ($1 > 90) print "FAIL: Disk full"; else print "PASS: Disk OK"}'

# --- Tier 3: Asterisk runtime checks ---
# Check if MixMonitor is loaded
asterisk -rx "module show like mixmonitor" | grep -q "res_mixmonitor" && echo "PASS: MixMonitor loaded" || echo "FAIL: MixMonitor not loaded"

# Check for recent Asterisk errors
grep -i "mixmonitor\|record" /var/log/asterisk/full | tail -20 | grep -i "error\|fail"

# Make a test call and check channels for MixMonitor
asterisk -rx "core show channels verbose" | grep -i "mixmonitor"
