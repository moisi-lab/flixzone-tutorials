-- Monitor 408 errors in ViciDial logs (asterisk database)

-- Check ViciDial call logs for 408 patterns
SELECT call_date, vicidial_id, length_in_sec, hangup_cause
FROM vicidial_log
WHERE hangup_cause LIKE '%408%' OR hangup_cause LIKE '%timeout%'
AND call_date >= DATE_SUB(NOW(), INTERVAL 1 DAY)
LIMIT 20;

-- Check closer log (agent-initiated calls)
SELECT call_date, closer_id, length_in_sec, hangup_reason
FROM vicidial_closer_log
WHERE hangup_reason LIKE '%timeout%'
AND call_date >= DATE_SUB(NOW(), INTERVAL 24 HOUR);
