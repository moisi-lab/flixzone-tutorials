-- View current rankings
SELECT group_id, user, group_rank, group_weight, group_grade
FROM vicidial_inbound_group_agents
WHERE group_id = 'your_ingroup'
ORDER BY group_rank ASC, user ASC;

-- Promote AGENT_A to rank 5 in the "primary" inbound group
UPDATE vicidial_inbound_group_agents
SET group_rank = 5
WHERE group_id = 'primary' AND user = 'AGENT_A';

-- Set all trainees to rank 9
UPDATE vicidial_inbound_group_agents
SET group_rank = 9
WHERE group_id = 'primary' AND user IN ('AGENT_G', 'AGENT_H', 'AGENT_I');

-- Add a new agent to an inbound group with a specific rank
INSERT INTO vicidial_inbound_group_agents
  (group_id, user, group_rank, group_weight, group_grade, group_web_vars)
VALUES
  ('primary', 'NEW_AGENT', 7, 0, 1, '');

-- Verify the inbound group uses ranked routing
-- (next_agent_call must be 'inbound_group_rank' for rankings to take effect)
SELECT group_id, group_name, next_agent_call, no_delay_call_route
FROM vicidial_inbound_groups
WHERE group_id = 'your_ingroup';

-- Fix: enable ranked routing on an inbound group
UPDATE vicidial_inbound_groups
SET next_agent_call = 'inbound_group_rank'
WHERE group_id = 'your_ingroup';

-- See which agents are logged into the inbound group and their ranks
SELECT
    vla.user,
    vla.status,
    vla.campaign_id,
    viga.group_rank,
    vla.closer_campaigns
FROM vicidial_live_agents vla
JOIN vicidial_inbound_group_agents viga
    ON viga.user = vla.user
WHERE viga.group_id = 'your_ingroup'
    AND vla.closer_campaigns LIKE '%your_ingroup%'
ORDER BY viga.group_rank ASC;
