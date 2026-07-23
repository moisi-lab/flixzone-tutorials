# Advanced ViciDial Inbound Call Flow Customization

Code companion for [the tutorial](https://flixzone.icu/tutorials/vicidial-advanced-inbound-call-flow/).

| File | What it does |
|------|--------------|
| trunkinbound-dialplan.conf | Complete reference dialplan: 5-stage filter pipeline, ring-back delay, rejection handlers |
| load-blacklist.sh | Bulk-loads a blacklist text file into the Asterisk AstDB |
| weekly-filter-report.sh | Weekly cron report of rejected-call counts per filter |
| daily-filter-stats.sh | Daily cron summary of filter rejections vs passed calls |
| recording-security.conf | Apache mod_rewrite config: IP whitelist for direct MP3, others redirected to the player |
| recording-player.php | HTML5 streaming recording player with byte-range support and no-download controls |
| agent-ranking.sql | View, update, and verify agent ranks in vicidial_inbound_group_agents |
| sip-quality-settings.conf | sip.conf tuning: codec order (alaw first), jitter buffer, RTP timers, session timers, QoS |
| confbridge-quality.conf | ConfBridge profile with dsp_drop_silence=no to prevent speech clipping |
| modules-noload.conf | modules.conf snippet disabling native RTP bridging |
| rtp-port-range.conf | rtp.conf snippet tightening the RTP port range |
