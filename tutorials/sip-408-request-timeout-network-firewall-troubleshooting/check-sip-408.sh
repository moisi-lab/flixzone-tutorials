#!/bin/bash
# ViciDial SIP 408 Diagnostic Checklist
# Save as /usr/local/bin/check-sip-408.sh

echo "=== SIP 408 Troubleshooting Checklist ==="
echo ""

# 1. Network Connectivity
echo "[1] Testing carrier connectivity..."
CARRIER_IP="203.0.113.50"
timeout 5 bash -c "echo > /dev/tcp/$CARRIER_IP/5060" && echo "✓ Port 5060 accessible" || echo "✗ Port 5060 blocked"

# 2. Asterisk Binding
echo "[2] Checking Asterisk SIP bindings..."
netstat -tlnp 2>/dev/null | grep asterisk | grep 5060 && echo "✓ Asterisk listening on 5060" || echo "✗ Asterisk not bound to 5060"

# 3. Firewall Rules
echo "[3] Verifying firewall rules..."
iptables -L -n 2>/dev/null | grep -q "5060" && echo "✓ Firewall rules exist" || echo "✗ No firewall rules found"

# 4. RTP Configuration
echo "[4] Checking RTP port range..."
grep -E "rtpstart|rtpend" /etc/asterisk/rtp.conf && echo "✓ RTP configured" || echo "✗ RTP config missing"

# 5. NAT Configuration
echo "[5] Verifying NAT settings..."
grep "externip\|nat" /etc/asterisk/sip-vicidial.conf | head -3

# 6. Timeout Values
echo "[6] SIP timeout settings..."
grep -E "sip_invite_timeout|sip_t1|max_retries" /etc/asterisk/sip-vicidial.conf | head -5

# 7. Active Channels
echo "[7] Current SIP channels..."
asterisk -rx "sip show channels" 2>/dev/null | head -10

# 8. Carrier Status
echo "[8] Carrier registration status..."
asterisk -rx "sip show peers" 2>/dev/null | grep -i carrier

# 9. Recent Errors
echo "[9] Recent SIP errors in logs..."
tail -20 /var/log/asterisk/messages | grep -i "408\|timeout\|sip"

echo ""
echo "=== End Diagnostic ==="
