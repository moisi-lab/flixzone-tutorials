-- Count phones per group
SELECT user_group, COUNT(*) AS phone_count,
       MIN(extension) AS first_ext, MAX(extension) AS last_ext
FROM phones
WHERE user_group IN ('COUNTRY_A', 'COUNTRY_B', 'COUNTRY_C')
GROUP BY user_group;

-- Count agents per group
SELECT user_group, COUNT(*) AS agent_count,
       MIN(user) AS first_agent, MAX(user) AS last_agent
FROM vicidial_users
WHERE user_group IN ('COUNTRY_A', 'COUNTRY_B', 'COUNTRY_C')
  AND user_level = 1
GROUP BY user_group;

-- Check agent counts per inbound group
SELECT group_id, COUNT(*) AS agent_count
FROM vicidial_inbound_group_agents
WHERE group_id IN ('country_a_ingr', 'country_b_ingr', 'country_c_ingr')
GROUP BY group_id;

-- Check for cross-contamination (agents in wrong groups)
SELECT a.group_id, a.user, u.user_group
FROM vicidial_inbound_group_agents a
JOIN vicidial_users u ON a.user = u.user
WHERE a.group_id LIKE '%_ingr'
  AND a.group_id NOT LIKE CONCAT(LOWER(u.user_group), '%')
  AND u.user_group NOT IN ('---ALL---', 'ADMIN');
-- This query should return ZERO rows. Any results indicate cross-assignment.

-- Summary of the entire setup
SELECT 'Phones' AS component,
       user_group AS country,
       COUNT(*) AS count
FROM phones
WHERE user_group IN ('COUNTRY_A', 'COUNTRY_B', 'COUNTRY_C')
GROUP BY user_group

UNION ALL

SELECT 'Agents', user_group, COUNT(*)
FROM vicidial_users
WHERE user_group IN ('COUNTRY_A', 'COUNTRY_B', 'COUNTRY_C')
  AND user_level = 1
GROUP BY user_group

UNION ALL

SELECT 'Ingroup Agents', group_id, COUNT(*)
FROM vicidial_inbound_group_agents
WHERE group_id IN ('country_a_ingr', 'country_b_ingr', 'country_c_ingr')
GROUP BY group_id

UNION ALL

SELECT 'DIDs', group_id, COUNT(*)
FROM vicidial_inbound_dids
WHERE group_id IN ('country_a_ingr', 'country_b_ingr', 'country_c_ingr')
GROUP BY group_id;
