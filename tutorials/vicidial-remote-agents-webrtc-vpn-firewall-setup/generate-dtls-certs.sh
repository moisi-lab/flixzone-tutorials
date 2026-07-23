#!/bin/bash
# Generate self-signed DTLS certificates for ViciDial WebRTC

mkdir -p /etc/asterisk/keys
cd /etc/asterisk/keys

# Generate private key (4096-bit RSA)
openssl genrsa -out asterisk.key 4096

# Generate certificate valid for 3 years
openssl req -new -x509 -key asterisk.key -out asterisk.crt \
  -days 1095 -subj "/CN=your-vicidial-domain.com/O=YourOrg"

# Set permissions
chown asterisk:asterisk asterisk.key asterisk.crt
chmod 600 asterisk.key asterisk.crt
