-- Troubleshooting queries for disposition issues

-- Issue: Callbacks not triggering
-- Verify callback disposition config (should show: CALLB | Y | Y | SAME_AGENT or ANY_AGENT)
SELECT status, scheduled_status, scheduled_callback, callback_type
FROM vicidial_statuses
WHERE status = 'CALLB';

-- If not, update:
UPDATE vicidial_statuses
SET scheduled_status = 'Y', scheduled_callback = 'Y', callback_type = 'SAME_AGENT'
WHERE status = 'CALLB';

-- Verify callback queue
SELECT * FROM vicidial_callbacks WHERE callback_datetime > NOW() LIMIT 5;

-- Issue: Disposition missing or NULL in vicidial_log
SELECT call_id, user, phone_number, disposition
FROM vicidial_log
WHERE disposition IS NULL OR disposition = ''
LIMIT 20;

-- Set a default disposition if missing
UPDATE vicidial_log
SET disposition = 'REVIEW'
WHERE disposition IS NULL AND call_date >= CURDATE();

-- Issue: Disposition count mismatch in reports
SELECT COUNT(*) as total_calls FROM vicidial_log WHERE call_date >= CURDATE();

SELECT COUNT(*) as calls_with_disposition FROM vicidial_log
WHERE call_date >= CURDATE() AND disposition IS NOT NULL AND disposition != '';

SELECT COUNT(*) as calls_no_disposition FROM vicidial_log
WHERE call_date >= CURDATE() AND (disposition IS NULL OR disposition = '');

SELECT call_type, COUNT(*) FROM vicidial_log
WHERE call_date >= CURDATE() GROUP BY call_type;

-- Outbound only
SELECT disposition, COUNT(*) FROM vicidial_log
WHERE call_date >= CURDATE() AND call_type = 'OUT'
GROUP BY disposition;
