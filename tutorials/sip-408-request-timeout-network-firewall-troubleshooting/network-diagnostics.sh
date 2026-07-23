#!/bin/bash
# Foundational network diagnostics for SIP 408 troubleshooting.
# Replace 203.0.113.50 with your carrier's IP.

# --- Step 1: Verify basic connectivity ---

# Test carrier IP/hostname resolution
nslookup sip.yourcarrier.com
dig sip.yourcarrier.com +short

# Ping the carrier (may be disabled by carrier, but worth trying)
ping -c 5 203.0.113.50

# Test SIP port connectivity with nc (netcat)
nc -zv 203.0.113.50 5060
nc -zv 203.0.113.50 5061

# More detailed test with timeout
timeout 5 bash -c 'echo > /dev/tcp/203.0.113.50/5060' && echo "Port 5060 is open" || echo "Port 5060 is closed"

# --- Step 2: Check Asterisk binding ---

# View all SIP ports Asterisk is listening on
netstat -tlnp | grep asterisk | grep -E '5060|5061'

# --- Step 3: Analyze outbound packet flow ---

# Capture SIP traffic to/from your carrier
tcpdump -i any -n -s 0 -vvv host 203.0.113.50 and port 5060 -w /tmp/sip_capture.pcap

# In another terminal, initiate a test call, then stop capture with Ctrl+C

# View the capture in human-readable format
tcpdump -r /tmp/sip_capture.pcap -vvv | head -100

# Count SIP messages by type
tcpdump -r /tmp/sip_capture.pcap | grep -oE 'SIP/2.0 [A-Z]+ |^[A-Z]+ sip:' | sort | uniq -c

# --- Step 4: Monitor real-time SIP sessions ---

asterisk -rx "sip show channels" | grep -E 'Channel|TO|FROM'

# Get detailed info on a specific channel
asterisk -rx "sip show channel SIP/carrier-0000001f"
