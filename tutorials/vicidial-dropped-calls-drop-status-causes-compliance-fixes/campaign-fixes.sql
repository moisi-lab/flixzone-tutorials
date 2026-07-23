-- Check campaign dial timeout and channel settings
SELECT campaign_id, campaign_name, dial_timeout, agent_max_calls
FROM vicidial_campaigns
WHERE campaign_id = 'YOUR_CAMPAIGN_ID';

-- If dial_timeout is too short, increase it:
UPDATE vicidial_campaigns
SET dial_timeout = 45
WHERE campaign_id = 'YOUR_CAMPAIGN_ID';

-- Fix for "Resource Unavailable" DROPs: increase max channels in campaign
UPDATE vicidial_campaigns
SET max_calls_queue = 100,
    dial_timeout = 45
WHERE campaign_id = 'YOUR_CAMPAIGN';

-- Verify agents are in proper state
SELECT user_id, status, calls_today
FROM vicidial_users
WHERE user_group = 'YOUR_GROUP'
  AND user_id NOT IN ('ADMIN','DEBUG')
ORDER BY calls_today DESC;
