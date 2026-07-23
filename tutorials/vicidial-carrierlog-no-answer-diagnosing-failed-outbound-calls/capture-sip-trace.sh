#!/bin/bash
# Capture and analyze SIP traffic to/from your carrier during a test call.
# Replace sip.carrier.com with your carrier's SIP gateway.

# Install tcpdump if needed
yum install tcpdump -y

# Capture SIP traffic to/from carrier
# Let it run during a test call, then Ctrl+C
tcpdump -i any -s 0 -w /tmp/sip_capture.pcap "host sip.carrier.com and port 5060"

# Analyze with Wireshark or tshark
tshark -r /tmp/sip_capture.pcap -Y "sip.method==INVITE or sip.CSeq.method==INVITE" -V | head -200
