-- ViciDial carrier configuration for trunk failover / load balancing
-- Run against the `asterisk` database: mysql -u root -p asterisk

-- Create carrier entries if missing
INSERT INTO vicidial_carrier_log
(carrier_id, carrier_name, active, failover_carrier_id, calls_today, concurrent_limit, cost_per_minute)
VALUES
(1, 'Carrier A - Trunk1', 'Y', 2, 0, 100, 0.02),
(2, 'Carrier B - Trunk2', 'Y', 1, 0, 100, 0.025);

-- Configure campaign to use multiple carriers (comma-separated carrier IDs)
UPDATE vicidial_campaigns
SET carrier_id = '1,2'
WHERE campaign_id = 'YOUR_CAMPAIGN_ID';

-- Verification: check call routing over the last hour
SELECT DATE_FORMAT(call_date, '%Y-%m-%d %H:%i:%S') as call_time,
       carrier_id,
       call_duration,
       status
FROM vicidial_carrier_log
WHERE call_date > DATE_SUB(NOW(), INTERVAL 1 HOUR)
ORDER BY call_date DESC LIMIT 20;
