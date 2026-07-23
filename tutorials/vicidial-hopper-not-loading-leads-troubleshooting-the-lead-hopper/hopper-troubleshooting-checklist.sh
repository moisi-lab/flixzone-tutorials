#!/bin/bash
# ViciDial hopper troubleshooting checklist
# Replace PASSWORD, TEST_CAMP and AGENT001 with your values.

# 1. Verify campaign exists and is active
mysql -u cron -pPASSWORD asterisk -e "SELECT campaign_id, active FROM vicidial_campaigns WHERE campaign_id = 'TEST_CAMP';"

# 2. Count available leads
mysql -u cron -pPASSWORD asterisk -e "SELECT COUNT(*) FROM vicidial_list WHERE campaign_id = 'TEST_CAMP' AND status IN ('NEW', 'CALL');"

# 3. Check loader is running
ps aux | grep -i loader | grep -v grep

# 4. Verify dial group exists and has dialable leads
mysql -u cron -pPASSWORD asterisk -e "SELECT dial_group_id, dialable_leads, active FROM vicidial_dial_groupz WHERE campaign_id = 'TEST_CAMP';"

# 5. Check hopper is empty
mysql -u cron -pPASSWORD asterisk -e "SELECT COUNT(*) FROM vicidial_hopper WHERE campaign_id = 'TEST_CAMP';"

# 6. Verify agent session is active
mysql -u cron -pPASSWORD asterisk -e "SELECT user_id, campaign_id, last_update FROM vicidial_user_log WHERE user_id = 'AGENT001' AND logout_date IS NULL;"

# 7. Check dial group next_dial_time isn't in the future
mysql -u cron -pPASSWORD asterisk -e "SELECT dial_group_id, next_dial_time FROM vicidial_dial_groupz WHERE campaign_id = 'TEST_CAMP';"

# 8. Review loader logs
tail -50 /var/log/vicidial_loader.log

# 9. Check Asterisk logs for hopper errors
tail -50 /var/log/asterisk/messages | grep -i hopper
