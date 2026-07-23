# ViciDial Custom Dialplan — Advanced extensions.conf Patterns

Code companion for [the tutorial](https://flixzone.icu/tutorials/vicidial-custom-dialplan-advanced-extensionsconf-patterns/).

| File | What it does |
|------|--------------|
| `custom-pattern-routing.conf` | Prefix-based trunk selection (7/6 prefixes) and internal 2XX extension routing with voicemail fallback |
| `advanced-variable-extraction.conf` | Extract area code/prefix/line number from `${EXTEN}` and strip leading 9 for PSTN calls |
| `conditional-routing.conf` | Premium vs standard carrier routing based on the calling extension number |
| `vicidial-campaign-variables.conf` | Read ViciDial `v_campaign_id` / `v_lead_id` variables in a custom context |
| `custom-cdr-hooks.conf` | Tag calls with custom userfield/accountcode before they hit `vicidial_log` |
| `dynamic-caller-id.conf` | Enforce caller ID from campaign variable or a default number |
| `call-recording-patterns.conf` | Unconditional and campaign-conditional MixMonitor call recording |
| `cdr-enhancement.conf` | Populate CDR userfield/accountcode and capture final DIALSTATUS |
| `failover-routing.conf` | Primary/secondary carrier failover with retry counter |
| `load-balancing.conf` | Weighted 40/40/20 random load balancing across three carriers |
| `inbound-did-routing.conf` | Map specific DIDs and DID ranges to campaigns with catch-all |
| `inbound-call-screening.conf` | Block anonymous callers and astdb-blocklisted numbers before queueing |
| `gosub-modular-routing.conf` | Reusable number-validation subroutine with GoSub/Return |
| `route-caching.conf` | Cache routing decisions in astdb to reduce lookups |
| `time-based-routing.conf` | Business-hours vs after-hours carrier selection |
| `geographic-routing.conf` | Area-code-to-region carrier routing via astdb lookups |
