# Tutorial 41: FreeSWITCH Fundamentals — Installation, Dialplan, SIP & IVR

Code companion for [the tutorial](https://flixzone.icu/tutorials/freeswitch-fundamentals/).

| File | What it does |
|---|---|
| `install-freeswitch-package.sh` | Install FreeSWITCH from the SignalWire package repository |
| `compile-from-source.sh` | Build FreeSWITCH from source (deps, configure, make, user setup) |
| `firewall-rules.sh` | UFW rules for SIP, RTP, and Event Socket ports |
| `firewall-hardening.sh` | Minimal iptables ruleset for production |
| `internal.xml` | Internal SIP profile (registrations, port 5060) |
| `external.xml` | External SIP profile (trunks, port 5080) |
| `1001.xml` | Sample user directory entry for extension 1001 |
| `create-extensions.sh` | Generate 10 SIP extensions (1001-1010) in the directory |
| `my_provider.xml` | Registration-based SIP trunk gateway |
| `ip_auth_provider.xml` | IP-authenticated SIP trunk gateway |
| `public.xml` | Inbound DID routing in the public context |
| `default.xml` | Complete internal dialplan: extensions, features, outbound routing |
| `ivr.conf.xml` | Multi-level IVR menu definitions for mod_ivr |
| `voicemail.conf.xml` | Voicemail profile configuration |
| `voicemail-dialplan.xml` | Dialplan integration for leaving/checking voicemail |
| `call-recording-dialplan.xml` | Full-call recording with record_session |
| `convert-recordings.sh` | Cron job converting WAV recordings to MP3 archive |
| `cleanup-recordings.sh` | Retention cleanup for recordings |
| `conference.conf.xml` | Conference profiles and caller controls for mod_conference |
| `conference-dialplan.xml` | Dialplan for PIN-protected conference rooms |
| `event_socket.conf.xml` | Event Socket (ESL) listener configuration |
| `freeswitch_monitor.py` | Python ESL inbound-mode event monitor / concurrent call tracker |
| `call_queue.py` | Simple ESL-based call queue with hold music |
| `outbound_ivr.py` | ESL outbound-mode IVR server |
| `freeswitch_monitor.js` | Node.js (modesl) event monitor |
| `cdr_csv.conf.xml` | CDR to CSV configuration |
| `cdr_sqlite.conf.xml` | CDR to SQLite configuration |
| `cdr_pg.conf.xml` | CDR to PostgreSQL configuration |
| `cdr-postgres-schema.sql` | PostgreSQL CDR table schema |
| `logfile.conf.xml` | Log levels and rotation settings |
| `setup-logrotate.sh` | Install logrotate policy for FreeSWITCH logs |
| `acl.conf.xml` | Access control lists for SIP profiles |
| `fail2ban-filter-freeswitch.conf` | fail2ban filter matching FreeSWITCH auth failures |
| `fail2ban-jail-freeswitch.conf` | fail2ban jail for FreeSWITCH |
| `verto-webrtc-demo.html` | Minimal browser client for mod_verto WebRTC |
| `xml_curl.conf.xml` | mod_xml_curl binding for dynamic config |
| `freeswitch_api.py` | Flask service serving dynamic directory XML via mod_xml_curl |
| `api_route.lua` | Lua dialplan script routing calls from a REST API lookup |
| `asterisk-gateway.xml` | FreeSWITCH gateway pointing at an Asterisk box |
| `asterisk-pjsip-interop.conf` | Asterisk pjsip.conf trunk for FreeSWITCH interop |
