-- Queue distribution and idle-time reports (asterisk database)

-- Verify RRQM fairness: agent distribution over the last hour
-- (equal call counts across agents confirms rrmemory is working)
SELECT
  user_extension,
  COUNT(*) as call_count,
  AVG(call_duration) as avg_duration
FROM vicidial_closer_log
WHERE call_date >= DATE_SUB(NOW(), INTERVAL 1 HOUR)
  AND queue_name = 'inbound_sales'
GROUP BY user_extension
ORDER BY call_count DESC;

-- Fewest-calls verification: calls per agent per hour over 24h
SELECT
  user_extension,
  DATE_FORMAT(call_date, '%Y-%m-%d %H:00:00') as hour,
  COUNT(*) as calls
FROM vicidial_closer_log
WHERE queue_name = 'blended_queue'
  AND call_date >= DATE_SUB(NOW(), INTERVAL 24 HOUR)
GROUP BY user_extension, hour
ORDER BY hour DESC, calls DESC;

-- Longest-idle verification: agent idle tracking
SELECT
  user_extension,
  user_name,
  status,
  last_call_time
FROM vicidial_users
WHERE active = 'Y'
ORDER BY last_call_time DESC;

-- Hourly distribution report with percentages (e.g. to expose random-strategy skew)
SELECT
  user_extension,
  COUNT(*) as total_calls,
  ROUND(COUNT(*) * 100.0 / (SELECT COUNT(*) FROM vicidial_closer_log WHERE queue_name = 'yourqueue' AND call_date >= DATE_SUB(NOW(), INTERVAL 1 HOUR)), 2) as percent
FROM vicidial_closer_log
WHERE queue_name = 'yourqueue'
  AND call_date >= DATE_SUB(NOW(), INTERVAL 1 HOUR)
GROUP BY user_extension
ORDER BY total_calls DESC;
