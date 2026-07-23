#!/bin/bash
# UFW configuration (modern Ubuntu/Debian) for SIP/RTP from your carrier.
# Replace 203.0.113.50 with your carrier's IP.

# Enable UFW if not already
sudo ufw enable

# Allow from carrier (replace with your carrier IP)
sudo ufw allow from 203.0.113.50 to any port 5060 proto udp
sudo ufw allow from 203.0.113.50 to any port 5061 proto tcp
sudo ufw allow from 203.0.113.50 to any port 10000:20000 proto udp

# Allow SSH to not lock yourself out
sudo ufw allow ssh

# Check active rules
sudo ufw status verbose
