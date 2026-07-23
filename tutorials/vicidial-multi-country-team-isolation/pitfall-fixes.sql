-- Fixes for the 15 production pitfalls described in the tutorial.
-- Run only the fixes that apply to your deployment.

-- Pitfall #1: Agent passwords set to user ID instead of intended password
UPDATE vicidial_users
SET pass = 'SecurePass123'
WHERE user_group = 'COUNTRY_A' AND user BETWEEN '2002' AND '2030';

-- Pitfall #2: Wrong agents assigned to an inbound group
-- Remove wrong agents
DELETE FROM vicidial_inbound_group_agents
WHERE group_id = 'country_b_ingr' AND user BETWEEN '2001' AND '2030';
-- Add correct agents
INSERT IGNORE INTO vicidial_inbound_group_agents (group_id, user, group_rank, group_weight, calls_today, group_type)
SELECT 'country_b_ingr', user, 5, 0, 0, 'C'
FROM vicidial_users WHERE user_group = 'COUNTRY_B' AND user_level = 1;

-- Pitfall #3: ALL agents assigned to an inbound group instead of just one country
DELETE FROM vicidial_inbound_group_agents WHERE group_id = 'country_c_ingr';
INSERT IGNORE INTO vicidial_inbound_group_agents (group_id, user, group_rank, group_weight, calls_today, group_type)
SELECT 'country_c_ingr', user, 5, 0, 0, 'C'
FROM vicidial_users WHERE user_group = 'COUNTRY_C' AND user_level = 1;

-- Pitfall #4: Phone conf_secret set to a placeholder value
UPDATE phones
SET conf_secret = 'SecurePass123'
WHERE user_group IN ('COUNTRY_B', 'COUNTRY_C')
  AND conf_secret = 'test';

-- Pitfall #5: Phone status is NULL instead of ACTIVE
UPDATE phones
SET status = 'ACTIVE'
WHERE user_group IN ('COUNTRY_B', 'COUNTRY_C')
  AND (status IS NULL OR status = '');

-- Pitfall #6: Phone login has wrong format (suffix characters)
UPDATE phones
SET login = extension
WHERE user_group IN ('COUNTRY_A', 'COUNTRY_B', 'COUNTRY_C')
  AND login != extension;

-- Pitfall #7: Inbound group no_agent_action_value has wrong format
-- The format is: extension_name,asterisk_context (comma-separated, no spaces)
UPDATE vicidial_inbound_groups
SET no_agent_action_value = 'ringall_country_a,default'
WHERE group_id = 'country_a_ingr';

-- Pitfall #8: Music on hold and hold prompts configured on inbound groups
UPDATE vicidial_inbound_groups
SET hold_time_option = 'NONE',
    onhold_prompt_filename = 'NONE',
    welcome_message_filename = '---NONE---',
    play_welcome_message = 'NEVER',
    hold_time_option_seconds = 0,
    hold_time_option_exten = '',
    hold_recall_xfer_group = '',
    hold_time_option_callback = 'NONE'
WHERE group_id IN ('country_a_ingr', 'country_b_ingr', 'country_c_ingr');

-- Pitfall #10: Phone user_group set to ---ALL--- instead of country group
UPDATE phones SET user_group = 'COUNTRY_B'
WHERE extension BETWEEN '3001' AND '3090' AND user_group = '---ALL---';

UPDATE phones SET user_group = 'COUNTRY_C'
WHERE extension BETWEEN '4001' AND '4090' AND user_group = '---ALL---';

-- Pitfall #11: Phone context set to 'default' instead of 'defaultlog'
UPDATE phones
SET phone_context = 'defaultlog'
WHERE phone_context = 'default'
  AND user_group IN ('COUNTRY_A', 'COUNTRY_B', 'COUNTRY_C');

-- Pitfall #14: agent_choose_ingroups was 0 for two countries
UPDATE vicidial_users
SET agent_choose_ingroups = 1
WHERE user_group IN ('COUNTRY_B', 'COUNTRY_C');

-- Pitfall #15: Outbound caller ID inconsistent (NULL vs empty vs zeros)
UPDATE vicidial_users
SET outbound_cid = ''
WHERE user_group IN ('COUNTRY_A', 'COUNTRY_B', 'COUNTRY_C')
  AND (outbound_cid IS NULL OR outbound_cid = '0000000000');
