# ViciDial Agent Screen Blank or Not Loading — PHP & Browser Fixes

Code companion for [the tutorial](https://flixzone.icu/tutorials/vicidial-agent-screen-blank-or-not-loading-php-browser-fixes/).

|File|What it does|
|----|------------|
|test_db.php|PHP script that tests the MySQL connection and counts rows in critical ViciDial tables (save as /var/www/html/test_db.php)|
|php-vicidial.ini|Recommended PHP settings (timeouts, memory, sessions, logging) to merge into php.ini|
|vicidial.conf|Apache HTTPS vhost with HSTS and CORS headers for the agent screen AJAX calls|
|mpm_prefork.conf|Apache prefork worker limits for busy agent-screen loads|
|vicidial_health_check.sh|Daily cron health check: services, DB connectivity, PHP syntax, disk, recent errors|
|vicidial-alert.conf|rsyslog rule that routes PHP Fatal/Warning messages to /var/log/vicidial-alerts.log|
|check-db-permissions.sql|Verifies/repairs the cron MySQL user's grants, checks the test user and session table|
|optimize-tables.sql|ANALYZE/CHECK/REPAIR on core ViciDial tables plus index statistics|
|test-agent-screen.sh|curl-based simulation of an agent login to test PHP output outside the browser|
|TROUBLESHOOTING.md|Team runbook with a quick-fix checklist and escalation paths|
