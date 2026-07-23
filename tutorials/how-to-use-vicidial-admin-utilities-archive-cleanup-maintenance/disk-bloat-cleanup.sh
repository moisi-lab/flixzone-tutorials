#!/bin/bash
# Scenario: database bloat — drive 90% full, ViciDial slow.
# Frees an expected 200-300GB and makes the database responsive again.

# 1. Check current size
du -sh /var/lib/mysql/asterisk/

# 2. Archive aggressively
/usr/share/astguiclient/ARCHIVE_MANAGER.pl \
  --archiveolderthandays 90 \
  --deletearchived 1

# 3. Clean orphaned records
mysql -u vicidialuser -p asterisk << 'EOF'
DELETE FROM vicidial_log WHERE call_date < DATE_SUB(NOW(), INTERVAL 120 DAY);
DELETE FROM vicidial_closer_log WHERE call_date < DATE_SUB(NOW(), INTERVAL 120 DAY);
OPTIMIZE TABLE vicidial_log;
OPTIMIZE TABLE vicidial_closer_log;
EOF

# 4. Verify space reclaimed
du -sh /var/lib/mysql/asterisk/
