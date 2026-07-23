-- Diagnostic queries for missing ViciDial call recordings.
-- Run against the asterisk database.

-- Global recording setting
SELECT * FROM system_settings WHERE vari_name LIKE '%record%'\G

-- Recording format setting (GSM, WAV, ULAW, ALAW)
SELECT * FROM system_settings
WHERE vari_name = 'RECORDING_FORMAT'\G

-- Campaign recording settings
SELECT campaign_id, campaign_name, record_calls, record_agents
FROM vicidial_campaigns
WHERE campaign_id = 'YOUR_CAMPAIGN'\G

-- Agent group recording override (DISABLED blocks recordings)
SELECT user_group, call_recording_override
FROM vicidial_user_groups
WHERE user_group = 'AGENT_GROUP'\G

-- Are calls being logged at all today?
SELECT COUNT(*) as total_calls
FROM vicidial_log
WHERE call_date >= DATE(NOW());

-- Last call for an extension: check recording flag and filename
SELECT * FROM vicidial_log
WHERE extension = '2001'
ORDER BY call_date DESC
LIMIT 1\G

-- Inbound recordings in the closer log
SELECT call_id, filename, length_of_call, call_date
FROM vicidial_closer_log
WHERE closer_emp_id = 'AGENT_ID'
ORDER BY call_date DESC
LIMIT 5\G

-- Was recording recently disabled in a campaign?
SELECT campaign_id, campaign_name, record_calls,
       DATE(modify_date) as last_modified
FROM vicidial_campaigns
ORDER BY modify_date DESC
LIMIT 10\G

-- Tier 4 checks: last hour totals, recording flags, filenames
SELECT COUNT(*) as total_calls, COUNT(DISTINCT(extension)) as agents
FROM vicidial_log
WHERE call_date > DATE_SUB(NOW(), INTERVAL 1 HOUR);

SELECT COUNT(*) as with_recording
FROM vicidial_log
WHERE call_date > DATE_SUB(NOW(), INTERVAL 1 HOUR)
AND recording = 'Y';

SELECT filename, length_of_call
FROM vicidial_log
WHERE call_date > DATE_SUB(NOW(), INTERVAL 1 HOUR)
LIMIT 5;
