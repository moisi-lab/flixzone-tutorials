#!/bin/bash
# Build a deployment package (VPN profile + docs) for remote agents

mkdir -p /tmp/vicidial-remote-package/{ovpn,docs}

# Copy OpenVPN files
cp /etc/openvpn/easy-rsa/pki/ca.crt /tmp/vicidial-remote-package/ovpn/
cp /etc/openvpn/easy-rsa/pki/issued/agent-template.crt /tmp/vicidial-remote-package/ovpn/
cp /etc/openvpn/easy-rsa/pki/private/agent-template.key /tmp/vicidial-remote-package/ovpn/
cp /etc/openvpn/clients/agent-template.ovpn /tmp/vicidial-remote-package/ovpn/

# Create README
cat > /tmp/vicidial-remote-package/docs/README.txt << 'EOF'
ViciDial Remote Agent Setup Instructions

1. Install OpenVPN:
   - Windows: https://openvpn.net/download-open-vpn/
   - macOS: brew install openvpn
   - Linux: apt-get install openvpn

2. Copy OpenVPN files to:
   - Windows: C:\Program Files\OpenVPN\config\
   - macOS: /Applications/Tunnelblick.app/Contents/Resources/
   - Linux: /etc/openvpn/

3. Connect VPN first, then open browser to:
   https://your-vicidial-domain.com/agc/vicidial.php

4. Login credentials will be provided separately.

5. For troubleshooting, check:
   /var/log/openvpn/openvpn.log (server)
   /var/log/asterisk/messages (Asterisk logs)
EOF

tar -czf vicidial-remote-agents-setup.tar.gz -C /tmp vicidial-remote-package/
