-- Diagnostic queries for DEAD call status in ViciDial.
-- Run against the asterisk database.

-- Recent DEAD calls (last 24 hours)
SELECT call_date, vicidial_id, user, phone_number, call_length,
       status, call_status, pause_sec, talk_sec, dispo
FROM vicidial_log
WHERE call_status = 'DEAD'
AND call_date > DATE_SUB(NOW(), INTERVAL 1 DAY)
ORDER BY call_date DESC LIMIT 50;

-- Campaign caller-ID lookup config (dead air while waiting for lookup)
SELECT campaign_id, carrier_id, phone_code, lead_filter_id,
       cid_filter_id, wait_for_callid_lookup
FROM vicidial_campaigns
WHERE campaign_id = 'TEST_CAMP' \G

-- Trace an entire call by vicidial_id
SELECT call_date, user, phone_number, call_length, talk_sec,
       pause_sec, status, call_status, message, vicidial_id
FROM vicidial_log
WHERE vicidial_id = '1234567890-1234567890' \G

-- Also check transferred calls
SELECT call_date, user, phone_number, closer_sec, status,
       call_status, message FROM vicidial_closer_log
WHERE vicidial_id = '1234567890-1234567890' \G

-- Breakdown by call_status (last hour) — is it ALL calls?
SELECT COUNT(*), call_status FROM vicidial_log
WHERE call_date > DATE_SUB(NOW(), INTERVAL 1 HOUR)
GROUP BY call_status;

-- Scope check: DEAD calls per carrier (last 24 hours)
SELECT carrier_id, COUNT(*) as dead_count FROM vicidial_log
WHERE call_status = 'DEAD'
AND call_date > DATE_SUB(NOW(), INTERVAL 24 HOUR)
GROUP BY carrier_id;

-- FIX: disable caller-ID lookup wait for high-volume campaigns
UPDATE vicidial_campaigns
SET wait_for_callid_lookup = 'N'
WHERE campaign_id = 'TEST_CAMP';
