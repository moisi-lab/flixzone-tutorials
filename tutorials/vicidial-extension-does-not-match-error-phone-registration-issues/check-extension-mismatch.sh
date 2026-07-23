#!/bin/bash
# Check for mismatched extensions

mysql -u root -p asterisk -e "
SELECT vu.user_name, vu.extension as user_ext, ve.extension as db_ext
FROM vicidial_users vu
LEFT JOIN vicidial_extensions ve ON vu.extension = ve.extension
WHERE vu.extension != ve.extension OR ve.extension IS NULL
" | mail -s "ViciDial Extension Mismatch Alert" admin@company.com
