-- Assign an agent to the inbound group
UPDATE vicidial_users
SET inbound_group = 'sales_001',
    user_level = 1,
    active = 'Y'
WHERE user = 'agent001';

-- Verify assignment
SELECT user, inbound_group, user_level, active
FROM vicidial_users
WHERE user = 'agent001';
