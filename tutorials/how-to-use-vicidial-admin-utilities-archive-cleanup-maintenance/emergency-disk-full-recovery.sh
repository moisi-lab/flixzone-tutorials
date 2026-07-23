#!/bin/bash
# Emergency recovery: cron job failed, disk suddenly 100% full, MySQL won't start.

# 1. Check what's consuming space
du -sh /var/lib/mysql/* | sort -rh | head -10

# 2. Manually archive highest-priority tables
# STOP ViciDial first to avoid conflicts
systemctl stop asterisk
systemctl stop php-fpm  # or apache2

# 3. Run archive with delete
/usr/share/astguiclient/ARCHIVE_MANAGER.pl \
  --archiveolderthandays 30 \
  --deletearchived 1

# 4. Restart services
systemctl start asterisk
systemctl start php-fpm
