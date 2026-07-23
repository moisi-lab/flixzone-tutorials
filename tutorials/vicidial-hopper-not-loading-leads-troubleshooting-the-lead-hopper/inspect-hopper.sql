-- Check current hopper contents
SELECT hopper_id, lead_id, campaign_id, user_id, phone_number,
       status, load_id, called_count
FROM vicidial_hopper
WHERE campaign_id = 'TEST_CAMP'
LIMIT 10;

-- Check if leads were ever populated
SELECT COUNT(*) as hopper_count
FROM vicidial_hopper
WHERE campaign_id = 'TEST_CAMP';

-- Check hopper load history (if the table exists)
SELECT * FROM vicidial_hopper_log
WHERE campaign_id = 'TEST_CAMP'
ORDER BY load_date DESC
LIMIT 20;

-- Verify the agent session is active
SELECT user_id, campaign_id, session_id, login_date, last_update,
       status
FROM vicidial_user_log
WHERE user_id = 'AGENT001'
AND logout_date IS NULL;

-- Test hopper insert manually (verifies table isn't locked/corrupted)
INSERT INTO vicidial_hopper
(lead_id, campaign_id, user_id, phone_number, status)
VALUES (99999, 'TEST_CAMP', 'ADMIN', '5551234567', 'NEW');
