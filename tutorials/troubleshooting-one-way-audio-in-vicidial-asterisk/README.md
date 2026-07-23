# Troubleshooting One-Way Audio in ViciDial / Asterisk

Code companion for [the tutorial](https://flixzone.icu/tutorials/troubleshooting-one-way-audio-in-vicidial-asterisk/).

| File | What it does |
|------|--------------|
| `agent-peer-sip-vicidial.conf` | Reference agent SIP peer definition with correct codec and NAT settings |
| `carrier-trunk-sip-vicidial.conf` | Example carrier/trunk peer definitions incl. `nat=yes` + `directmedia=no` NAT-safe media settings |
| `asterisk-performance.conf` | `asterisk.conf` tuning for high-call-volume ViciDial (threadpool, maxcalls, wider RTP range) |
| `sip-reliability.conf` | `sip.conf` general-section tuning: retransmit timers, codecs, localnet/externip NAT settings |
| `monitor_vicidial_audio.sh` | Loop script logging active calls, codec mismatches, and RTP errors every minute |
