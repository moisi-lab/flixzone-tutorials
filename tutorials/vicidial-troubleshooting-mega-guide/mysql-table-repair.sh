#!/bin/bash
# ViciDial MySQL/MariaDB table repair procedures

# --- Quick repair (while MySQL is running) ---
# Repair all tables in the asterisk database:
mysqlcheck -u cron -p1234 --auto-repair asterisk

# Or repair a specific table:
mysql -u cron -p1234 asterisk -e "REPAIR TABLE vicidial_live_agents;"
mysql -u cron -p1234 asterisk -e "REPAIR TABLE vicidial_log;"
mysql -u cron -p1234 asterisk -e "REPAIR TABLE call_log;"

# --- If quick repair fails: use myisamchk (MySQL must be stopped) ---
# Stop MySQL first
systemctl stop mariadb

# Navigate to the data directory
cd /var/lib/mysql/asterisk/

# Step 1: Quick recovery (try this first)
myisamchk -r -q vicidial_live_agents

# Step 2: Full recovery (if quick fails)
myisamchk -r vicidial_live_agents

# Step 3: Safe recovery (last resort — slow but handles edge cases)
myisamchk --safe-recover vicidial_live_agents

# Fix permissions after repair
chown mysql:mysql /var/lib/mysql/asterisk/*

# Start MySQL
systemctl start mariadb

# --- Repair all tables at once (while MySQL is running) ---
# While MySQL is running — repairs all databases
mysqlcheck -u cron -p1234 --auto-repair --all-databases
