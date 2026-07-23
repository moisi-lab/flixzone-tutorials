# SIP Trunk Failover & Load Balancing for ViciDial

Code companion for [the tutorial](https://flixzone.icu/tutorials/sip-trunk-failover-load-balancing-for-vicidial/).

| File | What it does |
|------|--------------|
| `sip-vicidial-trunks.conf` | SIP peer definitions for two trunks with qualify-based health monitoring (for `/etc/asterisk/sip-vicidial.conf`) |
| `extensions-vicidial-lb.conf` | Dialplan contexts: intelligent failover with retry subroutine, plus a round-robin alternative |
| `load-balancing-strategies.conf` | Three alternative strategies: priority failover, active-active round-robin, weighted 70/30, plus ASTDB trunk-status caching |
| `carrier-setup.sql` | Creates ViciDial carrier entries, assigns both carriers to a campaign, and verifies routing |
| `check_trunk_health.sh` | Cron script (every 5 min) that checks trunk status via Asterisk and toggles carrier active flags in the DB |
| `rtp.conf` | RTP port range and interval tuning for high call volume |
| `test-failover.sh` | Manual test procedure: force trunk1 offline and verify calls route via trunk2 |
