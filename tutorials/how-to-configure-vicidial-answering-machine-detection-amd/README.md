# How to Configure ViciDial Answering Machine Detection (AMD)

Code companion for [the tutorial](https://flixzone.icu/tutorials/how-to-configure-vicidial-answering-machine-detection-amd/).

| File | What it does |
|------|--------------|
| `enable-amd-campaign.sql` | Enable AMD and set actions/sensitivity for a campaign, then verify |
| `extensions-vicidial.conf` | Dialplan with AMD application call in from-internal and vicidial_dial contexts |
| `amd-parameter-presets.conf` | Commented AMD() parameter presets (aggressive, conservative, international, low-CPU) |
| `sip-vicidial.conf` | Carrier SIP trunk settings tuned for AMD audio analysis |
| `voicemail.conf` | Voicemail drop-box context for machine-detected calls |
| `setup-voicemail-drop.sh` | Create voicemail drop directories and generate a TTS drop message |
| `configure-amd-actions.sql` | Machine/human action options (VOICEMAIL, HANGUP, CALLBACK, AGENT) and sensitivity |
| `amd-monitoring-queries.sql` | AMD result distribution, per-campaign analytics, daily performance view, NOTSURE review |
| `optimize-amd-database.sql` | Index amd_result, archive/purge logs older than 90 days, optimize table |
| `ab-test-amd.sql` | Set up control vs AMD test campaigns and compare conversion metrics |
