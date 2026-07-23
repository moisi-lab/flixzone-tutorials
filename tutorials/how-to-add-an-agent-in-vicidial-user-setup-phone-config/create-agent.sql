-- Scripted agent creation (for automated deployments).
-- Replace 123 with the actual user_id, 100001 with your agent ID scheme,
-- and SALES_OUTBOUND with your campaign name.

USE asterisk;

INSERT INTO vicidial_agents
(user_id, agent_id, user, phone_number, phone_type, status,
 campaign_id, closer_group, email, active, last_login, last_call_time)
VALUES
(123, 100001, 'agent001', '1001', 'SIP', 'ACTIVE',
 'SALES_OUTBOUND', 'SALES', 'john@company.com', 'Y', NOW(), 0);

-- Verify insertion
SELECT user_id, agent_id, user, phone_number, status FROM vicidial_agents
WHERE user = 'agent001';

-- Assign agent to campaign
UPDATE vicidial_agents SET campaign_id = 'SALES_OUTBOUND' WHERE user = 'agent001';

-- Optional: restrict to a specific inbound queue
UPDATE vicidial_agents
SET closer_group = 'SALES'
WHERE user = 'agent001';

-- Optional: enable blind and attended transfers
UPDATE vicidial_users
SET blind_transfer_enabled = 'Y',
    attended_transfer_enabled = 'Y'
WHERE user = 'agent001';
