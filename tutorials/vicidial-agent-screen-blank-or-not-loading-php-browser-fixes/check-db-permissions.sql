-- Check current grants
SHOW GRANTS FOR 'cron'@'localhost';

-- If permissions are missing, grant them:
GRANT ALL PRIVILEGES ON asterisk.* TO 'cron'@'localhost' IDENTIFIED BY 'PASSWORD';
FLUSH PRIVILEGES;

-- Verify vicidial_users table has your test user
SELECT user_id, user, pass, user_level, active FROM vicidial_users
WHERE user = 'YOURTESTUSER' LIMIT 1;

-- Check if sessions table exists and is writable
SELECT TABLE_NAME FROM information_schema.TABLES
WHERE TABLE_SCHEMA='asterisk' AND TABLE_NAME='session_tbl';

-- Clear stale sessions (optional)
DELETE FROM session_tbl WHERE expire < UNIX_TIMESTAMP();
