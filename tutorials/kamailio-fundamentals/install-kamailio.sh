# Install prerequisites
apt update
apt install -y gnupg2 curl apt-transport-https

# --- For Debian 12 (Bookworm) ---
curl -fsSL https://deb.kamailio.org/kamailiodebkey.gpg | \
  gpg --dearmor -o /usr/share/keyrings/kamailio-archive-keyring.gpg

cat > /etc/apt/sources.list.d/kamailio.list << 'EOF'
deb [signed-by=/usr/share/keyrings/kamailio-archive-keyring.gpg] https://deb.kamailio.org/kamailio60 bookworm main
EOF

# --- For Ubuntu 24.04 (Noble) ---
curl -fsSL https://deb.kamailio.org/kamailiodebkey.gpg | \
  gpg --dearmor -o /usr/share/keyrings/kamailio-archive-keyring.gpg

cat > /etc/apt/sources.list.d/kamailio.list << 'EOF'
deb [signed-by=/usr/share/keyrings/kamailio-archive-keyring.gpg] https://deb.kamailio.org/kamailio60 noble main
EOF

apt update

apt install -y \
  kamailio \
  kamailio-mysql-modules \
  kamailio-tls-modules \
  kamailio-websocket-modules \
  kamailio-json-modules \
  kamailio-extra-modules \
  kamailio-xml-modules \
  kamailio-presence-modules

# Verify installation
kamailio -v
# Output: version: kamailio 6.0.x ...
