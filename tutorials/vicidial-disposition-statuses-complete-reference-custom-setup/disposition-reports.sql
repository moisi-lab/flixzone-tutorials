-- Reporting & analytics by disposition

-- Disposition summary today
SELECT disposition, COUNT(*) as calls,
       ROUND(COUNT(*) * 100.0 / (SELECT COUNT(*) FROM vicidial_log WHERE call_date >= CURDATE()), 2) as pct
FROM vicidial_log
WHERE call_date >= CURDATE()
GROUP BY disposition
ORDER BY calls DESC;

-- Sales conversion rate by agent (last 7 days)
SELECT user,
       SUM(CASE WHEN disposition = 'SALE' THEN 1 ELSE 0 END) as sales,
       COUNT(*) as total_calls,
       ROUND(SUM(CASE WHEN disposition = 'SALE' THEN 1 ELSE 0 END) * 100.0 / COUNT(*), 2) as conversion_pct
FROM vicidial_log
WHERE call_date >= DATE_SUB(CURDATE(), INTERVAL 7 DAY)
GROUP BY user
ORDER BY sales DESC;

-- Callbacks scheduled vs. completed (last 30 days)
SELECT disposition,
       COUNT(*) as dispositions_selected,
       SUM(CASE WHEN disposition IN ('CALLB', 'DISPUTE', 'RESCHL') THEN 1 ELSE 0 END) as callbacks_scheduled
FROM vicidial_log
WHERE call_date >= DATE_SUB(CURDATE(), INTERVAL 30 DAY)
GROUP BY disposition;

-- Time to disposition (handle time)
SELECT disposition,
       COUNT(*) as calls,
       ROUND(AVG(LENGTH_OF_CALL), 2) as avg_seconds,
       MAX(LENGTH_OF_CALL) as longest_call
FROM vicidial_log
WHERE call_date >= CURDATE()
GROUP BY disposition
ORDER BY avg_seconds DESC;
