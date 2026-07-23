# ViciDial carrier_log No Answer — Diagnosing Failed Outbound Calls

Code companion for [the tutorial](https://flixzone.icu/tutorials/vicidial-carrierlog-no-answer-diagnosing-failed-outbound-calls/).

| File | What it does |
|------|--------------|
| no-answer-diagnostics.sql | Full set of queries against `vicidial_carrier_log`, `carriers`, campaigns and lists to diagnose NO_ANSWER patterns, plus the dial_timeout fix |
| logger.conf | Asterisk logger.conf enabling verbose SIP logging for call tracing |
| sip-carrier-peer.conf | Example SIP carrier peer definition for `sip-vicidial.conf` |
| extensions-from-vicidial.conf | Typical `[from-vicidial]` outbound dialplan context showing the Dial() timeout |
| capture-sip-trace.sh | tcpdump/tshark procedure to capture and inspect SIP INVITEs to the carrier |
