# SIP 403 Forbidden Error — Trunk Authentication Troubleshooting

Code companion for [the tutorial](https://flixzone.icu/tutorials/sip-403-forbidden-error-trunk-authentication-troubleshooting/).

|File|What it does|
|----|------------|
|sip-trunk-peer.conf|Reference trunk peer definition with the authentication fields that cause 403s|
|test_sip.xml|SIPp scenario that sends a raw INVITE to test provider authentication outside Asterisk|
|check_sip_403.sh|Cron script that alerts when 403 errors in the Asterisk log exceed a per-hour threshold|
|check-sip-qualify.sh|Trunk qualify health check snippet for Nagios/Zabbix-style monitoring|
|asterisk-logrotate.conf|logrotate policy for /var/log/asterisk/messages so full disks don't mask 403s|
|check-trunk-assignment.sql|Queries for carrier config, call-log verification, campaign trunk assignment and lead-level carrier filters|
