# ViciDial DEAD Call Status — Why Agents Get Dead Air & How to Fix It

Code companion for [the tutorial](https://flixzone.icu/tutorials/vicidial-dead-call-status-why-agents-get-dead-air-how-to-fix-it/).

| File | What it does |
|------|--------------|
| monitor_dead_calls.sh | Background monitor that emails an alert and captures diagnostics when DEAD calls spike |
| dead-call-diagnostics.sql | Queries to find DEAD calls, trace call chains, scope by carrier/campaign, plus the CID-lookup fix |
| logger.conf | Asterisk logger.conf enabling verbose call-detail logging |
| sip-carrier-trunk.conf | Carrier trunk config with early media, NAT and directmedia settings that eliminate dead air |
| sip-agent-default.conf | Agent SIP peer template tuned for stable registration and session keepalive |
| asterisk-rtp.conf | RTP port range and timeout settings for `asterisk.conf` |
| open-rtp-ports.sh | Firewall rules (ufw and iptables variants) to open RTP ports 10000-20000 |
| sysctl-network-tuning.conf | Kernel socket-buffer and backlog tuning for high call volume |
| limits-asterisk.conf | File-descriptor and memlock limits for the asterisk user |
