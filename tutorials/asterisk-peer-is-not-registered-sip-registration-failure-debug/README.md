# Asterisk 'Peer Is Not Registered' — SIP Registration Failure Debug

Code companion for [the tutorial](https://flixzone.icu/tutorials/asterisk-peer-is-not-registered-sip-registration-failure-debug/).

|File|What it does|
|----|------------|
|sip-vicidial.conf|Recommended production sip-vicidial.conf for agents: NAT-safe [general] settings, an agent peer template, and per-extension peers|
|monitor_sip_registrations.sh|Hourly cron script that flags unhealthy peers, expired registrations and failed registration attempts|
|open-sip-firewall.sh|firewalld/iptables commands to open SIP port 5060 (UDP+TCP)|
