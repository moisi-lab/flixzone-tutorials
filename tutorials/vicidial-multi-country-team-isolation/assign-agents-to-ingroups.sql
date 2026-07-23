-- Assign Country A agents to country_a_ingr
INSERT IGNORE INTO vicidial_inbound_group_agents (group_id, user, group_rank, group_weight, calls_today, group_type)
SELECT 'country_a_ingr', user, 5, 0, 0, 'C'
FROM vicidial_users
WHERE user_group = 'COUNTRY_A' AND user_level = 1 AND active = 'Y';

-- Assign Country B agents to country_b_ingr
INSERT IGNORE INTO vicidial_inbound_group_agents (group_id, user, group_rank, group_weight, calls_today, group_type)
SELECT 'country_b_ingr', user, 5, 0, 0, 'C'
FROM vicidial_users
WHERE user_group = 'COUNTRY_B' AND user_level = 1 AND active = 'Y';

-- Assign Country C agents to country_c_ingr
INSERT IGNORE INTO vicidial_inbound_group_agents (group_id, user, group_rank, group_weight, calls_today, group_type)
SELECT 'country_c_ingr', user, 5, 0, 0, 'C'
FROM vicidial_users
WHERE user_group = 'COUNTRY_C' AND user_level = 1 AND active = 'Y';

-- Add admin (user 6666) to all 3 inbound groups
INSERT IGNORE INTO vicidial_inbound_group_agents (group_id, user, group_rank, group_weight, calls_today, group_type)
VALUES
  ('country_a_ingr', '6666', 1, 0, 0, 'C'),
  ('country_b_ingr', '6666', 1, 0, 0, 'C'),
  ('country_c_ingr', '6666', 1, 0, 0, 'C');
