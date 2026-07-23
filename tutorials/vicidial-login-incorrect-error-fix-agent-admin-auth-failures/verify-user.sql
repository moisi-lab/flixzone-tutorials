-- Verify a ViciDial user exists and is properly configured.
-- Replace 'agentname' with the user you are troubleshooting.

-- Retrieve the user record
SELECT user_id, user_name, user_pass, user_email, full_name, user_level,
       user_group, active, user_phone FROM vicidial_users
WHERE user_name = 'agentname' LIMIT 1\G

-- Verify user status and permissions
SELECT user_id, user_name, user_level, user_group, active,
       closer_login_allowed, lead_search_enabled
FROM vicidial_users
WHERE user_name = 'agentname'\G

-- Check for duplicate users
SELECT user_name, COUNT(*) as count
FROM vicidial_users
GROUP BY user_name
HAVING count > 1;

-- If duplicates exist, delete the obsolete record
DELETE FROM vicidial_users
WHERE user_id = (SELECT MIN(user_id) FROM (SELECT user_id FROM vicidial_users WHERE user_name = 'agentname') AS t);
