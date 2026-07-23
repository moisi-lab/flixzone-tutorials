# Asterisk Fail2ban — Blocking SIP Brute Force Attacks

Code companion for [the tutorial](https://flixzone.icu/tutorials/asterisk-fail2ban-blocking-sip-brute-force-attacks/).

| File | What it does |
|------|--------------|
| `asterisk-sip-vicidial.conf` | Main Fail2ban filter matching SIP registration failures, rejected calls, and credential stuffing (`/etc/fail2ban/filter.d/`) |
| `asterisk-sip-enum.conf` | Fail2ban filter detecting extension enumeration attacks (`/etc/fail2ban/filter.d/`) |
| `asterisk-sip-flood.conf` | Fail2ban filter detecting INVITE flood attacks (`/etc/fail2ban/filter.d/`) |
| `asterisk-sip-jail.conf` | Jail definitions for all three filters with production thresholds (`/etc/fail2ban/jail.d/asterisk-sip.conf`) |
| `jail.local` | DEFAULT section whitelisting localhost/private ranges and setting notification email (`/etc/fail2ban/jail.local`) |
| `ip-whitelist.txt` | Static carrier/internal IP whitelist file (`/etc/fail2ban/ip-whitelist.txt`) |
| `update-fail2ban-whitelist.sh` | Daily cron script that pulls active carrier IPs from the ViciDial DB into the whitelist |
| `sip-attack-monitor.sh` | Quick status script showing banned IPs and recent failed registrations, with a high-volume alert |
| `fail2ban-audit.sh` | Weekly audit report of jails, bans, and failed registrations (email via cron) |
