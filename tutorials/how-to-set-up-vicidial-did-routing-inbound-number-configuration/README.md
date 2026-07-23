# How to Set Up ViciDial DID Routing — Inbound Number Configuration

Code companion for [the tutorial](https://flixzone.icu/tutorials/how-to-set-up-vicidial-did-routing-inbound-number-configuration/).

| File | What it does |
|------|--------------|
| `sip-vicidial.conf` | SIP carrier trunk peer definitions (VoIP.ms and local PBX examples) |
| `extensions-vicidial.conf` | Main dialplan: carrier context, DB-driven route-vicidial subroutine, queue-call |
| `direct-did-routing.conf` | Simplified alternative dialplan mapping specific DIDs straight to queues |
| `queues.conf` | Asterisk queue parameters for the sales_001 inbound group |
| `add-carrier.sql` | Register the SIP carrier in `vicidial_carriers` |
| `create-inbound-group.sql` | Create and verify the sales_001 inbound group |
| `assign-agents.sql` | Assign an agent to the inbound group and verify |
| `map-dids-to-groups.sql` | Map DID numbers to inbound groups via `vicidial_phone_codes` |
| `enable-call-recording.sql` | Enable call recording on the inbound group |
| `advanced-routing.conf` | Time-based, skill-based (IVR) and load-balanced routing scenarios |
| `res_odbc.conf` | ODBC connection pooling for faster dialplan DB lookups |
| `modules.conf` | Required Asterisk modules for queueing and recording |
| `check-vicidial-calls.sh` | Loop that prints active and queued call counts every 5 seconds |
| `add-indexes.sql` | Indexes on phone_codes/users tables for faster routing queries |
| `verify-call-logging.sql` | Queries to confirm inbound calls are logged in carrier and ViciDial logs |
