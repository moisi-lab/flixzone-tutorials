# FAS / carrier-fraud detection toolkit

Code from [Detecting False Answer Supervision (FAS) Carrier Fraud](https://flixzone.icu/tutorials/detecting-false-answer-supervision-fas-carrier-fraud/).

| File | What it does |
|---|---|
| `carrier-ab-split.conf` | Asterisk dialplan snippet: 50/50 carrier split with per-call attribution |
| `log_carrier.sh` | Writes (uniqueid, carrier) to the attribution table |
| `fas-triage-card.sql` | Per-carrier ASR / ACD / FASR triage card |
| `tag-coverage-check.sql` | Verifies attribution coverage per call status (read the article — this one matters) |
| `duration-histogram.sh` | ASCII histogram of answered-call durations, spots FAS cutoffs |
| `audio-probe.py` | RMS + FFT check of the inbound leg for post-answer ringback |

Placeholders to replace: `carrier_a` / `carrier_b`, DB credentials, table name `carrier_route_log`.
