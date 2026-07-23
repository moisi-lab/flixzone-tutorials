# Asterisk Voicemail System — Setup, Email Integration & IVR

Code companion for [the tutorial](https://flixzone.icu/tutorials/asterisk-voicemail-system-setup-email-integration-ivr/).

| File | What it does |
|------|--------------|
| `voicemail.conf` | Complete `/etc/asterisk/voicemail.conf` with recording limits, email/pager templates, and mailbox definitions |
| `vicidial-voicemail-map.sql` | Mapping table linking `vicidial_users` to voicemail boxes, with populate query |
| `voicemail-dialplan.conf` | Voicemail entry, agent main-menu, and direct-access dialplan contexts |
| `vicidial-ivr-main.conf` | IVR menu routing callers to sales/support queues with voicemail fallback |
| `voicemail-handler.sh` | Post-recording handler: converts to MP3, looks up agent email in the ViciDial DB, mails the attachment |
| `voicemail-msgs-odbc.sql` | MySQL table for ODBC-based voicemail metadata storage |
| `res_odbc.conf` | Asterisk ODBC connection definition for the voicemail store |
| `agent-voicemail-access.conf` | `*98` retrieval and `*99` temporary-greeting dialplan for agents |
| `voicemail.php` | Web voicemail manager page for logged-in ViciDial agents |
| `voicemail-api.php` | Backend API originating calls to VoiceMailMain via AMI |
| `transcribe-voicemail.sh` | Voicemail transcription via Google Speech-to-Text, stored to DB |
| `voicemail-maintenance.sh` | Nightly archival/purge of voicemails older than 90 days |
| `voicemail-analytics.sql` | Reporting queries: voicemails per agent and retrieval times |
