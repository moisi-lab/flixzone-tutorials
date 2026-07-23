# ViciDial Troubleshooting Mega Guide

Code companion for [the tutorial](https://flixzone.icu/tutorials/vicidial-troubleshooting-mega-guide/).

| File | What it does |
|---|---|
| `sip-nat-settings.conf` | chan_sip `[general]` NAT fix: externip, localnet, force_rport/comedia, directmedia=no |
| `pjsip-nat-settings.conf` | PJSIP transport equivalent of the NAT fix for Asterisk 16+/ViciBox 11+ |
| `my-cnf-tuning.cnf` | MariaDB/MySQL tuning for a slow ViciDial database (buffers, connections, MyISAM settings) |
| `missing-indexes.sql` | Indexes that speed up the most common ViciDial report queries |
| `recording-cleanup.cron` | Cron entries that purge old ORIG/MP3 recordings and astguiclient/Asterisk logs |
| `asterisk-logrotate.conf` | Logrotate config for /var/log/asterisk/messages |
| `mysql-table-repair.sh` | Crashed-table repair: mysqlcheck quick repair, myisamchk recovery, repair-all |
| `webrtc-ssl-setup.sh` | Let's Encrypt certificate install, copy to Asterisk, and auto-renew cron for WebRTC |
| `asterisk-http.conf` | /etc/asterisk/http.conf enabling the TLS WebSocket server on port 8089 |
| `pjsip-transport-wss.conf` | PJSIP WSS transport block for WebRTC clients |
| `webrtc-phone-template.conf` | ViciDial WebRTC phone template (DTLS, ICE, avpf, rtcp_mux) |
| `amd.conf` | Annotated Answering Machine Detection parameters with recommended ViciDial values |

Note: examples use the standard ViciDial default database credentials (`cron`/`1234`) — change them to your own.
