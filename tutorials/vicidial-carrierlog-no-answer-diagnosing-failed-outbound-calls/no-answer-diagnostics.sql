-- Diagnostic queries for "No Answer" failures in vicidial_carrier_log.
-- Run against the asterisk database, e.g.: mysql -u cron -p'YOURPASSWORD' asterisk

-- Recent "No Answer" calls (last 2 hours)
SELECT
    carrier_log_id,
    call_date,
    phone_number,
    sip_code,
    sip_hangup_cause,
    call_duration,
    hangup_source,
    carrier_id
FROM vicidial_carrier_log
WHERE sip_hangup_cause LIKE 'NO_ANSWER%'
    AND call_date >= DATE_SUB(NOW(), INTERVAL 2 HOUR)
ORDER BY call_date DESC
LIMIT 20;

-- Detailed carrier_log entry (replace the id)
SELECT
    carrier_log_id,
    call_date,
    phone_number,
    session_id,
    sip_code,
    sip_hangup_cause,
    call_duration,
    hangup_source,
    carrier_id,
    tried_count,
    user_only
FROM vicidial_carrier_log
WHERE carrier_log_id = 567890\G

-- SIP code patterns for a carrier (last 24 hours)
SELECT
    sip_code,
    sip_hangup_cause,
    COUNT(*) as count,
    AVG(call_duration) as avg_duration
FROM vicidial_carrier_log
WHERE call_date >= DATE_SUB(NOW(), INTERVAL 24 HOUR)
    AND carrier_id = 3
GROUP BY sip_code, sip_hangup_cause
ORDER BY count DESC;

-- Carrier definition
SELECT
    carrier_id,
    carrier_name,
    protocol,
    active,
    port,
    server_ip,
    failover_server_ip
FROM carriers
WHERE carrier_id = 3\G

-- Campaign timeout settings
SELECT
    campaign_id,
    campaign_name,
    dial_timeout,
    ringback_time,
    answer_detect,
    amd_level
FROM vicidial_campaigns
WHERE active = 'Y'\G

-- List-level overrides
SELECT
    list_id,
    list_name,
    dial_timeout,
    ringback_time
FROM vicidial_lists
WHERE list_id = 101\G

-- Calls that rang (180) but ended NO_ANSWER
SELECT
    carrier_log_id,
    call_date,
    phone_number,
    sip_code,
    call_duration,
    hangup_source
FROM vicidial_carrier_log
WHERE sip_code = 180
    AND sip_hangup_cause = 'NO_ANSWER'
    AND call_date >= DATE_SUB(NOW(), INTERVAL 24 HOUR)
    AND carrier_id = 3
LIMIT 10;

-- Compare NO_ANSWER rate across carriers (last 24 hours)
SELECT carrier_id, COUNT(*) as total,
    SUM(CASE WHEN sip_hangup_cause='NO_ANSWER' THEN 1 ELSE 0 END) as no_answer_count
FROM vicidial_carrier_log
WHERE call_date >= DATE_SUB(NOW(), INTERVAL 24 HOUR)
GROUP BY carrier_id
ORDER BY no_answer_count DESC;

-- Numbers that repeatedly fail with NO_ANSWER (last 7 days)
SELECT
    phone_number,
    COUNT(*) as attempts,
    SUM(CASE WHEN sip_hangup_cause='NO_ANSWER' THEN 1 ELSE 0 END) as no_answers
FROM vicidial_carrier_log
WHERE call_date >= DATE_SUB(NOW(), INTERVAL 7 DAYS)
GROUP BY phone_number
HAVING no_answers > 3
ORDER BY no_answers DESC;

-- FIX: increase dial_timeout if calls time out while destination is still ringing
UPDATE vicidial_campaigns
SET dial_timeout = 45
WHERE campaign_id = 'TESTCAMP';

-- Verify the change
SELECT campaign_id, dial_timeout FROM vicidial_campaigns WHERE campaign_id = 'TESTCAMP';
