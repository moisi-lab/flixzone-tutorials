-- Calls per country today (inbound)
SELECT group_id AS country_group,
       COUNT(*) AS total_calls,
       SUM(CASE WHEN status = 'SALE' THEN 1 ELSE 0 END) AS sales,
       AVG(length_in_sec) AS avg_talk_seconds
FROM vicidial_closer_log
WHERE call_date >= CURDATE()
  AND group_id IN ('country_a_ingr', 'country_b_ingr', 'country_c_ingr')
GROUP BY group_id;

-- Agents logged in per country right now
SELECT u.user_group AS country,
       COUNT(*) AS agents_logged_in,
       SUM(CASE WHEN la.status = 'READY' THEN 1 ELSE 0 END) AS agents_ready
FROM vicidial_live_agents la
JOIN vicidial_users u ON la.user = u.user
WHERE u.user_group IN ('COUNTRY_A', 'COUNTRY_B', 'COUNTRY_C')
GROUP BY u.user_group;
