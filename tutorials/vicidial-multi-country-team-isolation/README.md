# Setting Up Isolated Multi-Country Teams on a Single ViciDial Server

Code companion for [the tutorial](https://flixzone.icu/tutorials/vicidial-multi-country-team-isolation/).

| File | What it does |
|------|--------------|
| create-user-groups.sql | Creates the three per-country ViciDial user groups |
| bulk-create-phones.sql | Bulk-inserts 90 phone records per country via a sequence subquery |
| create-phones.sh | Shell-loop alternative for bulk phone creation |
| setup-sip-peers.sh | Backs up sip-vicidial.conf, appends peers for all countries, reloads SIP |
| generate-sip-peers.sh | Generates SIP peer blocks for a phone range |
| create-agents.sh | Bulk-creates agent user accounts for a country |
| assign-agents-to-ingroups.sql | Assigns each country's agents (plus admin) to their inbound group |
| generate-ringall.sh | Generates a ring-group dialplan extension (N phones, timeout, retries) |
| setup-ringall.sh | Builds /etc/asterisk/ringall.conf for all countries and reloads dialplan |
| route-dids.sql | Routes DIDs to the correct per-country inbound group |
| verify-setup.sql | Verification queries: counts, cross-contamination check, full summary |
| pitfall-fixes.sql | SQL fixes for the 15 production pitfalls found during deployment |
| monitoring-queries.sql | Per-country call volume and live-agent monitoring queries |
