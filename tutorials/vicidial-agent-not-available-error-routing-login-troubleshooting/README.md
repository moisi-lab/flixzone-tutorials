# ViciDial 'Agent Not Available' Error — Routing & Login Troubleshooting

Code companion for [the tutorial](https://flixzone.icu/tutorials/vicidial-agent-not-available-error-routing-login-troubleshooting/).

| File | What it does |
|------|--------------|
| vicidial-agent-check.sh | One-shot diagnostic: agent DB record, SIP registration, campaign assignment, recent calls, process status |
| agent-availability-diagnostics.sql | Queries and fixes for agent status, campaign assignment, stale sessions, user groups, duplicate extensions |
| sip-agent-peer.conf | Agent SIP peer config with NAT and keep-alive settings for stable registration |
| extensions-vicidial-agents.conf | Example dialplan contexts routing calls to agent extensions and campaign inbound |
