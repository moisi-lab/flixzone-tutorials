-- Primary table for inbound/outbound call logs
SELECT * FROM vicidial_log
WHERE status = 'DROP'
AND call_date >= DATE_SUB(NOW(), INTERVAL 1 DAY)
LIMIT 50;

-- Agent-specific call dispositions
SELECT * FROM vicidial_closer_log
WHERE call_status = 'DROP'
AND call_date >= DATE_SUB(NOW(), INTERVAL 1 DAY);

-- For carrier/trunk issues
SELECT * FROM vicidial_carrier_log
WHERE status = 'DROP';

-- Detailed list of recent DROP calls (last 24 hours)
SELECT
    call_id,
    callerid,
    phone_number,
    call_date,
    call_duration,
    status,
    agent_log_id
FROM vicidial_log
WHERE status = 'DROP'
  AND call_date >= DATE_SUB(NOW(), INTERVAL 24 HOUR)
ORDER BY call_date DESC
LIMIT 100;

-- DROP spike by hour (last 48 hours)
SELECT DATE(call_date) as date, HOUR(call_date) as hour, COUNT(*) as drops
FROM vicidial_log
WHERE status = 'DROP'
  AND call_date >= DATE_SUB(NOW(), INTERVAL 48 HOUR)
GROUP BY DATE(call_date), HOUR(call_date)
ORDER BY call_date DESC;

-- Drops by carrier (last 24 hours)
SELECT carrier_id, COUNT(*) as drop_count
FROM vicidial_log
WHERE status = 'DROP' AND call_date >= DATE_SUB(NOW(), INTERVAL 24 HOUR)
GROUP BY carrier_id
ORDER BY drop_count DESC;
