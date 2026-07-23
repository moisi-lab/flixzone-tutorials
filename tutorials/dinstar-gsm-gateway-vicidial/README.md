# Dinstar GSM Gateway Integration with ViciDial/Asterisk

Code companion for [the tutorial](https://flixzone.icu/tutorials/dinstar-gsm-gateway-vicidial/).

| File | What it does |
|---|---|
| `carrier-account-ip-peer.conf` | ViciDial carrier Account Entry for IP peer mode (static public IP, Scenario A) |
| `carrier-account-registration.conf` | ViciDial carrier Account Entry for registration mode (dynamic public IP, Scenario B) |
| `carrier-dialplan-entry.conf` | Carrier Dialplan Entry with the `_88X.` prefix pattern routing outbound calls to the gateway |
| `firewall-allow-gateway.sh` | iptables/ipset rules to allow the gateway's public IP plus fail2ban unban and whitelist steps |
| `prometheus-gsm-alerts.yml` | Prometheus alerting rules for peer-down and high SIP latency on the gateway |
