-- Reset a ViciDial user's password.
-- Replace 'agentname' / 'newpassword123' as appropriate.

-- MD5 installations (default)
UPDATE vicidial_users
SET user_pass = MD5('newpassword123')
WHERE user_name = 'agentname';

-- Verify the update
SELECT user_name, user_pass FROM vicidial_users WHERE user_name = 'agentname';

-- SHA-256 installations
UPDATE vicidial_users
SET user_pass = SHA2('newpassword123', 256)
WHERE user_name = 'agentname';

-- Check current hash length to identify the algorithm (32 = MD5, 64 = SHA-256)
SELECT user_name, LENGTH(user_pass) FROM vicidial_users LIMIT 5;
