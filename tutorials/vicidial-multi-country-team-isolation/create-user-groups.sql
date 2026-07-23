-- Create 3 user groups at once
INSERT INTO vicidial_user_groups (user_group, group_name, allowed_campaigns, forced_timeclock_login, group_level)
VALUES
  ('COUNTRY_A', 'Country A Team', ' country_a -', 'N', 1),
  ('COUNTRY_B', 'Country B Team', ' country_b -', 'N', 1),
  ('COUNTRY_C', 'Country C Team', ' country_c -', 'N', 1);
