mkdir -p /etc/kamailio/certs
cd /etc/kamailio/certs

# Generate CA
openssl genrsa -out ca-key.pem 4096
openssl req -x509 -new -nodes -key ca-key.pem -sha256 -days 3650 \
    -out ca-cert.pem \
    -subj "/C=US/ST=State/L=City/O=MyOrg/CN=SIP-CA"

# Generate server certificate
openssl genrsa -out privkey.pem 2048
openssl req -new -key privkey.pem -out server.csr \
    -subj "/C=US/ST=State/L=City/O=MyOrg/CN=YOUR_DOMAIN"

# Sign with CA
openssl x509 -req -in server.csr -CA ca-cert.pem -CAkey ca-key.pem \
    -CAcreateserial -out fullchain.pem -days 365 -sha256

# Copy CA cert as chain
cp ca-cert.pem chain.pem

# Set ownership
chown -R kamailio:kamailio /etc/kamailio/certs/
chmod 600 /etc/kamailio/certs/privkey.pem
