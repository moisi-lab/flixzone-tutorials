-- Fix admin login issues.
-- Replace 'adminname' with the admin user.

-- Verify admin user level (must be 1-5; 1 = superadmin)
SELECT user_name, user_level, user_group, active
FROM vicidial_users
WHERE user_level <= 5
AND user_name = 'adminname'\G

-- Promote user to admin level
UPDATE vicidial_users
SET user_level = 1
WHERE user_name = 'adminname';

-- Check admin-specific permissions
SELECT user_name, admin_login_allowed, admin_phonebook,
       admin_reports, admin_settings, admin_users
FROM vicidial_users
WHERE user_name = 'adminname'\G

-- Grant admin privileges
UPDATE vicidial_users
SET admin_login_allowed = 'Y',
    admin_reports = 'Y',
    admin_settings = 'Y',
    admin_users = 'Y'
WHERE user_name = 'adminname';

-- Full admin fix in one shot (level, login flag, remove IP restriction)
UPDATE vicidial_users
SET user_level = 1,
    admin_login_allowed = 'Y',
    ip_address = '0.0.0.0/0'
WHERE user_name = 'adminname';
