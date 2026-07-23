# SIP 408 Request Timeout — Network & Firewall Troubleshooting

Code companion for [the tutorial](https://flixzone.icu/tutorials/sip-408-request-timeout-network-firewall-troubleshooting/).

| File | What it does |
|------|--------------|
| network-diagnostics.sh | Foundational diagnostics: DNS/port checks, Asterisk binding, tcpdump SIP capture, live SIP channel monitoring |
| iptables-sip-rules.sh | Bulletproof iptables rules allowing SIP (5060/5061) and RTP (10000-20000) to/from the carrier |
| ufw-sip-rules.sh | Equivalent UFW rules for modern Ubuntu/Debian systems |
| sip-vicidial-timeouts.conf | Timeout, retransmission, session-timer and NAT tuning for sip-vicidial.conf, plus per-carrier and international-carrier examples |
| monitor-sip-408.sh | Background monitor that counts SIP 408 responses via tcpdump and emails an alert above a threshold |
| check-sip-408.sh | 9-point diagnostic checklist script (connectivity, binding, firewall, RTP, NAT, timeouts, channels, peers, logs) |
| vicidial-408-log-queries.sql | SQL queries against vicidial_log / vicidial_closer_log to find 408/timeout hangup causes |
