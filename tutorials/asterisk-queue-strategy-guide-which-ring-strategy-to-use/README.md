# Asterisk Queue Strategy Guide — Which Ring Strategy to Use

Code companion for [the tutorial](https://flixzone.icu/tutorials/asterisk-queue-strategy-guide-which-ring-strategy-to-use/).

| File | What it does |
|------|--------------|
| `queue-strategy-examples.conf` | Example queue definitions for every ring strategy: linear, round-robin, rrmemory, random, fewest-calls, longest-idle, and penalty-based tiering |
| `extensions-vicidial-queue.conf` | Production ViciDial queue config with rrmemory strategy and dialplan entry point |
| `monitor_queues.sh` | Background script logging `queue show` output every 5 minutes to track strategy effectiveness |
| `queue-distribution-reports.sql` | SQL reports: RRQM fairness check, per-hour distribution, agent idle tracking, percentage skew report |
| `custom_route.php` | AGI script for custom routing logic (routes to the active agent with the fewest calls today) |
