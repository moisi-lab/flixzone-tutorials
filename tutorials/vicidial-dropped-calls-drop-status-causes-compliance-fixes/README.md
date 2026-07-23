# ViciDial Dropped Calls (DROP Status) — Causes & Compliance Fixes

Code companion for [the tutorial](https://flixzone.icu/tutorials/vicidial-dropped-calls-drop-status-causes-compliance-fixes/).

|File|What it does|
|----|------------|
|check-drop-calls.sql|Diagnostic queries: recent DROP calls, hourly DROP spikes, drops per carrier|
|sip-vicidial-trunk.conf|Correct carrier trunk peer definition (insecure/nat/port plus RTP timeouts)|
|sip-vicidial-general.conf|[general] SIP fixes: keepalive, directmedia, session timers, retries, NAT/ICE|
|res_mysql.conf|Asterisk MySQL connection settings|
|res_odbc.conf|ODBC connection pooling to avoid DB-related drops under load|
|rtp.conf|RTP port range configuration|
|res_rtp_asterisk.conf|Adaptive jitter buffer settings to reduce dropped audio|
|asterisk.conf|Asterisk channel/thread/file-descriptor tuning|
|mysqld.cnf|MySQL tuning for high call volume (connections, InnoDB, timeouts)|
|iptables-sip-rtp.sh|Firewall rules opening SIP (5060-5090) and RTP (10000-20000) UDP ports|
|campaign-fixes.sql|Campaign dial_timeout / max_calls_queue fixes and agent state check|
|compliance-checks.sql|TCPA/DNC compliance checks for auto-retried and DNC-listed DROP calls|
|drop-rate-dashboard.sql|Hourly DROP-rate dashboard query for real-time monitoring|
|monitor_drop_calls.sh|Cron script that emails an alert when DROPs exceed a 5-minute threshold|
