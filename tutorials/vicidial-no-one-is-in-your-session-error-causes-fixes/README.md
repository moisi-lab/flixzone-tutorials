# ViciDial 'No One Is in Your Session' Error — Causes & Fixes

Code companion for [the tutorial](https://flixzone.icu/tutorials/vicidial-no-one-is-in-your-session-error-causes-fixes/).

| File | What it does |
|------|--------------|
| vicidial_cleanup.sh | Cron script that clears stale INCALL/QUEUE/LIVE sessions from `vicidial_log` and `vicidial_users_log` |
| sip-agent-extension.conf | Production-ready SIP agent extension config for `sip-vicidial.conf` (NAT, codecs, session timers) |
| extensions-vicidial-from-internal.conf | Complete `[from-internal]` dialplan context with agent Dial and hangup handler |
| rtp.conf | RTP port range and keepalive settings for Asterisk |
| sip-nat-settings.conf | `sip.conf` general-section NAT settings (externip / localnet) |
