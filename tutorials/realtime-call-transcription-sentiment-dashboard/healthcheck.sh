#!/bin/bash
# /opt/call-monitor/healthcheck.sh
# Verify all services are running

ERRORS=0

for svc in call-transcription call-sentiment call-dashboard redis-server; do
    if ! systemctl is-active --quiet "$svc"; then
        echo "CRITICAL: $svc is not running"
        ERRORS=$((ERRORS + 1))
    fi
done

# Check Redis connectivity
if ! redis-cli ping > /dev/null 2>&1; then
    echo "CRITICAL: Redis not responding"
    ERRORS=$((ERRORS + 1))
fi

# Check WebSocket server responding
HTTP_CODE=$(curl -s -o /dev/null -w '%{http_code}' "http://127.0.0.1:8095/api/stats?token=your-secret-token-change-me")
if [ "$HTTP_CODE" != "200" ]; then
    echo "WARNING: Dashboard API returned HTTP $HTTP_CODE"
    ERRORS=$((ERRORS + 1))
fi

# Check AudioSocket port
if ! ss -tlnp | grep -q ':9093'; then
    echo "WARNING: AudioSocket port 9093 not listening"
    ERRORS=$((ERRORS + 1))
fi

if [ $ERRORS -eq 0 ]; then
    echo "OK: All services healthy"
fi

exit $ERRORS
