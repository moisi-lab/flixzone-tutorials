# How to Set Up ViciDial Scheduled Callbacks — Agent & Campaign Level

Code companion for [the tutorial](https://flixzone.icu/tutorials/how-to-set-up-vicidial-scheduled-callbacks-agent-campaign-level/).

| File | What it does |
|------|--------------|
| `callbacks-schema.sql` | Create the vicidial_callbacks table and add callback columns/indexes to list and closer_log tables |
| `configure-campaign-callbacks.sql` | Enable and verify campaign-level callback settings in vicidial_campaigns |
| `schedule-callback-form.js` | Agent-screen JavaScript that collects callback details and POSTs them to the handler |
| `schedule_callback.php` | Server-side handler (`/agc/schedule_callback.php`) that validates, formats the phone, and stores the callback |
| `extensions-vicidial.conf` | callback-outbound dialplan context with per-DIALSTATUS result handling |
| `sip-vicidial.conf` | callback-carrier SIP peer for outbound callback routing |
| `vicidial_callbacks_processor.pl` | Cron-driven Perl processor: rate limiting, originate due callbacks, expire/fail stale ones |
| `add-callback-indexes.sql` | Performance indexes for callback queries |
| `add-timezone-support.sql` | Add and populate a timezone_offset column on vicidial_callbacks |
| `test-callback.sql` | Insert a test callback and verify its status before/after processing |
| `callback-reports.sql` | Callback success-rate report and agent scheduling-activity report |
