#!/bin/bash
# /opt/call-monitor/diagnose.sh
# Run this to diagnose common issues

echo "=== Service Status ==="
for svc in redis-server call-transcription call-sentiment call-dashboard; do
    status=$(systemctl is-active "$svc" 2>/dev/null || echo "not-found")
    printf "  %-25s %s\n" "$svc" "$status"
done

echo ""
echo "=== Port Status ==="
for port in 6379 8095 9093; do
    status=$(ss -tlnp | grep -q ":$port " && echo "LISTENING" || echo "NOT LISTENING")
    printf "  Port %-6s %s\n" "$port" "$status"
done

echo ""
echo "=== Redis Health ==="
echo "  Ping: $(redis-cli ping 2>/dev/null || echo 'FAILED')"
echo "  Memory: $(redis-cli info memory 2>/dev/null | grep used_memory_human | cut -d: -f2 | tr -d '\r')"
echo "  Active calls: $(redis-cli hlen calls:active 2>/dev/null || echo '0')"
echo "  Recent alerts: $(redis-cli llen calls:recent_alerts 2>/dev/null || echo '0')"

echo ""
echo "=== Resource Usage ==="
echo "  CPU: $(top -bn1 | grep "Cpu(s)" | awk '{print $2}')% user"
echo "  Memory: $(free -h | awk '/^Mem:/ {print $3 "/" $2}')"
echo "  Disk: $(df -h /opt/call-monitor | tail -1 | awk '{print $5 " used"}')"

echo ""
echo "=== Recent Errors ==="
for svc in call-transcription call-sentiment call-dashboard; do
    errors=$(journalctl -u "$svc" --since "1 hour ago" -p err --no-pager 2>/dev/null | wc -l)
    printf "  %-25s %s errors in last hour\n" "$svc" "$errors"
done
