# How to Change Campaign Dial Speed in ViciDial

Code companion for [the tutorial](https://flixzone.icu/tutorials/how-to-change-campaign-dial-speed-in-vicidial/).

| File | What it does |
|------|--------------|
| update-dial-speed-api.sh | Updates a campaign's dial speed through the ViciDial non-agent API with success/failure handling |
| adjust_dial_speed.sh | Cron-driven script that sets dial speed by time of day (conservative mornings, aggressive evenings) |
| dynamic_dial_speed.sh | Adjusts dial speed dynamically based on the number of logged-in agents |
| dial-speed-monitoring-queries.sql | SQL for changing dial speed and monitoring its impact: answer rates, agent idle time, abandonment, weekly report |
| mysql-tuning.ini | my.cnf settings (connections, buffer pool, caches) for high dial speeds |
| extensions-vicidial-channel-limit.conf | Dialplan snippet capping simultaneous channels for high-volume campaigns |
