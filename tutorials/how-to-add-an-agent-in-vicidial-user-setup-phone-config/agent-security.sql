-- Security best practices when adding agents

-- 1. Use strong credentials
UPDATE vicidial_users
SET password = MD5('Tr0pic@l!Mang0#2024SecurePass')
WHERE user = 'agent001';

-- 3. Enable user-level restrictions
UPDATE vicidial_users
SET user_level = 1,
    admin = 'N',
    active = 'Y'
WHERE user = 'agent001';

-- 4. Require password change on first login
UPDATE vicidial_users
SET force_password_change = 'Y'
WHERE user = 'agent001';

-- 5. Monitor agent activity
SELECT user, last_login, active, status
FROM vicidial_users
WHERE user = 'agent001';
