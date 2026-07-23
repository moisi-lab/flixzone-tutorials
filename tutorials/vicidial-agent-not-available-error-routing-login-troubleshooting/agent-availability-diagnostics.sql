-- Diagnostic and repair queries for "Agent Not Available" errors.
-- Run against the asterisk database. Replace AGENT001 / CAMPAIGN01 / 101.

-- Agent status and phone login
SELECT user, status, calls_today, phone_login, phone_number
FROM vicidial_users
WHERE user = 'AGENT001';

-- Agent status today
SELECT user, status, lead_id, status_date
FROM vicidial_users
WHERE user = 'AGENT001'
AND DATE(status_date) = CURDATE();

-- Campaign assignment for the agent
SELECT * FROM vicidial_campaign_agents
WHERE campaign_id = 'CAMPAIGN01'
AND agent_id = 'AGENT001';

-- Add agent to campaign if missing
INSERT INTO vicidial_campaign_agents
(campaign_id, agent_id, active, user_group)
VALUES ('CAMPAIGN01', 'AGENT001', 'Y', '1');

-- Campaign call-distribution rules
SELECT campaign_id, campaign_name, agent_choose,
       lead_distribution_method, predictive_dialer
FROM vicidial_campaigns
WHERE campaign_id = 'CAMPAIGN01';

-- Agent group membership and campaign group routing
SELECT * FROM vicidial_agent_group_members
WHERE agent_id = 'AGENT001';

SELECT * FROM vicidial_campaign_agent_groups
WHERE campaign_id = 'CAMPAIGN01';

-- Recent call attempts for the agent (last hour)
SELECT * FROM vicidial_log
WHERE user='AGENT001'
AND call_date >= DATE_SUB(NOW(), INTERVAL 1 HOUR)
ORDER BY call_date DESC
LIMIT 10;

-- FIX: mark agents READY if stuck INCALL for over 2 hours
UPDATE vicidial_users
SET status='READY',
    status_date=NOW(),
    calls_today=calls_today
WHERE user='AGENT001'
AND status='INCALL'
AND status_date < DATE_SUB(NOW(), INTERVAL 2 HOUR);

-- Verify the change
SELECT user, status, status_date FROM vicidial_users WHERE user='AGENT001';

-- FIX: force agent logout
UPDATE vicidial_users SET status='LOGGED OUT' WHERE user='AGENT001';

-- FIX (nuclear option, use sparingly): reset all recently-logged-in agents
UPDATE vicidial_users
SET status='READY'
WHERE status IN ('NOT READY', 'BREAK', 'LUNCH', 'UNAVAILABLE')
AND last_login_time > DATE_SUB(NOW(), INTERVAL 8 HOUR);

-- New-agent checks: user group permissions and campaign user groups
SELECT * FROM vicidial_user_groups
WHERE user_group = (SELECT user_group FROM vicidial_users WHERE user='AGENT_NEW');

SELECT * FROM vicidial_campaign_user_groups
WHERE campaign_id='CAMPAIGN01';

-- Ensure the phone extension is not shared by another agent (should return 0 rows)
SELECT user, phone_login FROM vicidial_users WHERE phone_login='101' AND user != 'AGENT_NEW';
