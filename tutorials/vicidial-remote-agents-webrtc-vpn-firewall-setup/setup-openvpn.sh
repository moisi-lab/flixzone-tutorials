#!/bin/bash
# OpenVPN server setup for ViciDial remote agents:
# install, PKI generation, IP forwarding/NAT, and service start.
# Place openvpn-server.conf at /etc/openvpn/server.conf before starting.

# --- Install OpenVPN ---
apt-get install -y openvpn easy-rsa

# Copy easy-rsa to OpenVPN directory
make-cadir /etc/openvpn/easy-rsa
cd /etc/openvpn/easy-rsa

# --- Generate PKI certificates ---
# Initialize PKI
./easyrsa init-pki

# Build CA
./easyrsa build-ca nopass

# Generate server certificate
./easyrsa gen-req server nopass
./easyrsa sign-req server server

# Generate client certificate (for remote agents)
./easyrsa gen-req agent-template nopass
./easyrsa sign-req client agent-template

# Generate Diffie-Hellman parameters
./easyrsa gen-dh

# Copy to OpenVPN config directory
cp pki/ca.crt pki/issued/server.crt pki/private/server.key pki/dh.pem /etc/openvpn/

# --- Enable IP forwarding and NAT ---
echo "net.ipv4.ip_forward=1" >> /etc/sysctl.conf
sysctl -p

# Configure NAT for VPN clients
iptables -A FORWARD -i tun0 -o eth0 -m state --state RELATED,ESTABLISHED -j ACCEPT
iptables -A FORWARD -i eth0 -o tun0 -j ACCEPT
iptables -t nat -A POSTROUTING -o eth0 -j MASQUERADE

# Save rules persistently
apt-get install -y iptables-persistent
iptables-save > /etc/iptables/rules.v4

# --- Start OpenVPN server ---
systemctl enable openvpn@server
systemctl start openvpn@server
systemctl status openvpn@server

# Verify tun0 interface
ip addr show tun0
