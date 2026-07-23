# Install prerequisites
apt-get update && apt-get install -y gnupg2 wget lsb-release

# Set your SignalWire PAT
TOKEN="YOUR_SIGNALWIRE_PAT_HERE"

# Add SignalWire GPG key
wget --http-user=signalwire --http-password=$TOKEN \
  -O /usr/share/keyrings/signalwire-freeswitch-repo.gpg \
  https://freeswitch.signalwire.com/repo/deb/debian-release/signalwire-freeswitch-repo.gpg

# Add repository
echo "machine freeswitch.signalwire.com login signalwire password $TOKEN" \
  > /etc/apt/auth.conf.d/freeswitch.conf
chmod 600 /etc/apt/auth.conf.d/freeswitch.conf

echo "deb [signed-by=/usr/share/keyrings/signalwire-freeswitch-repo.gpg] \
  https://freeswitch.signalwire.com/repo/deb/debian-release/ noble main" \
  > /etc/apt/sources.list.d/freeswitch.list

apt-get update

# Full install (recommended for learning — includes all modules)
apt-get install -y freeswitch-meta-all

# OR minimal install (production — add modules as needed)
# apt-get install -y freeswitch-meta-vanilla

# Enable and start FreeSWITCH
systemctl enable freeswitch
systemctl start freeswitch

# Verify it is running
systemctl status freeswitch

# Check ownership (FreeSWITCH runs as freeswitch user)
ls -la /etc/freeswitch/
ls -la /var/lib/freeswitch/
ls -la /var/log/freeswitch/

# Fix ownership if needed
chown -R freeswitch:freeswitch /etc/freeswitch
chown -R freeswitch:freeswitch /var/lib/freeswitch
chown -R freeswitch:freeswitch /var/log/freeswitch
