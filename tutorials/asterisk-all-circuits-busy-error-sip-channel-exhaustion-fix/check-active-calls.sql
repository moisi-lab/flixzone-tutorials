-- Active outbound calls
SELECT COUNT(*) as active_calls
FROM vicidial_log
WHERE end_epoch = 0;

-- Active closer calls
SELECT COUNT(*) as active_calls
FROM vicidial_closer_log
WHERE end_epoch = 0;

-- Carrier usage breakdown
SELECT carrier_id, COUNT(*) as call_count
FROM vicidial_log
WHERE end_epoch = 0
GROUP BY carrier_id
ORDER BY call_count DESC;

-- Distribute campaigns across carriers
UPDATE vicidial_campaign
SET carrier_id = 'carrier1'
WHERE campaign_id = 'CAMP01';

UPDATE vicidial_campaign
SET carrier_id = 'carrier2'
WHERE campaign_id = 'CAMP02';
