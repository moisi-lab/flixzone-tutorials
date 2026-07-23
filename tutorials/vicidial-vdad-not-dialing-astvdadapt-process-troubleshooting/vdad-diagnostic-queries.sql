-- VDAD not dialing: diagnostic queries against the asterisk database.
-- Replace TEST_CAMPAIGN / SIP_CARRIER / AGENT1 with your own IDs.

-- === Campaign checks ===

-- Verify campaign is active
SELECT campaign_id, campaign_name, active, dial_method,
       max_leads_for_24hrs, agents_logged_in
FROM vicidial_campaigns
WHERE campaign_id = 'TEST_CAMPAIGN';

-- Activate a paused campaign
UPDATE vicidial_campaigns
SET active = 'Y'
WHERE campaign_id = 'TEST_CAMPAIGN';

-- === Lead checks ===

-- Check for available leads
SELECT COUNT(*) as total_leads,
       SUM(CASE WHEN status = 'NEW' THEN 1 ELSE 0 END) as new_leads,
       SUM(CASE WHEN status = 'CALLBACK' THEN 1 ELSE 0 END) as callback_leads
FROM vicidial_list
WHERE campaign_id = 'TEST_CAMPAIGN';

-- Insert a test lead
INSERT INTO vicidial_list
(campaign_id, phone_number, phone_code, status, gmt_offset_now)
VALUES
('TEST_CAMPAIGN', '5551234567', '1', 'NEW', '-5');

-- Lead status breakdown (VDAD typically dials NEW, CALLBACK, RECALL)
SELECT status, COUNT(*)
FROM vicidial_list
WHERE campaign_id = 'TEST_CAMPAIGN'
GROUP BY status;

-- Check timezone/callback time constraints
SELECT phone_number, status, entry_date, callback_date, callback_time
FROM vicidial_list
WHERE campaign_id = 'TEST_CAMPAIGN'
  AND status = 'CALLBACK'
  AND callback_date IS NOT NULL;

-- Reset stuck leads to NEW
UPDATE vicidial_list
SET status = 'NEW'
WHERE campaign_id = 'TEST_CAMPAIGN'
  AND status IN ('DNCL', 'XDEL');

-- === DNC checks ===

-- How many NEW leads are blocked by the DNC list
SELECT COUNT(*) as dnc_count
FROM vicidial_dnc_list
WHERE phone_number IN
  (SELECT phone_number FROM vicidial_list
   WHERE campaign_id = 'TEST_CAMPAIGN' AND status = 'NEW');

-- Remove a test number from DNC temporarily
DELETE FROM vicidial_dnc_list
WHERE phone_number = '5551234567';

-- Campaign-level DNC enforcement
SELECT campaign_id, dnc_enforce_state, dnc_enforce_county
FROM vicidial_campaigns
WHERE campaign_id = 'TEST_CAMPAIGN';

-- === Carrier checks ===

-- List configured carriers
SELECT carrier_id, carrier_name, active, calling_codec,
       technology, outbound_proxy
FROM vicidial_carrier_log
WHERE campaign_id = 'TEST_CAMPAIGN' OR campaign_id = 'AGENT' OR carrier_id = 'default_carrier';

-- Create a carrier if missing
INSERT INTO vicidial_carrier_log
(carrier_id, carrier_name, active, technology, calling_codec, campaign_id)
VALUES
('SIP_CARRIER', 'SIP Trunk', 'Y', 'SIP', 'ULAW', 'TEST_CAMPAIGN');

-- Verify campaign-to-carrier mapping
SELECT campaign_id, carrier_id
FROM vicidial_campaigns
WHERE campaign_id = 'TEST_CAMPAIGN';

-- Link campaign to carrier
UPDATE vicidial_campaigns
SET carrier_id = 'SIP_CARRIER'
WHERE campaign_id = 'TEST_CAMPAIGN';

-- Verify carrier is active
SELECT carrier_id, active FROM vicidial_carrier_log
WHERE carrier_id = 'SIP_CARRIER';

-- === Agent checks ===

-- Verify agents are logged in (last 5 minutes)
SELECT user, campaign_id, status, channel
FROM vicidial_agent_log
WHERE campaign_id = 'TEST_CAMPAIGN'
  AND event_epoch > (UNIX_TIMESTAMP() - 300)
ORDER BY event_epoch DESC;

-- Check agent campaign assignment
SELECT user, campaign_id, active
FROM vicidial_users
WHERE user = 'AGENT1';

-- Assign agent to campaign
UPDATE vicidial_users
SET campaign_id = 'TEST_CAMPAIGN', active = 'Y'
WHERE user = 'AGENT1';

-- === Database health ===

-- Check for blocked processes / locks
SHOW PROCESSLIST;

-- Kill a problematic query (replace 12345 with the process ID)
-- KILL QUERY 12345;

-- Rebuild table permissions for the asterisk user
GRANT INSERT, UPDATE, SELECT ON asterisk.vicidial_log TO 'asterisk'@'localhost';
GRANT INSERT, UPDATE, SELECT ON asterisk.vicidial_list TO 'asterisk'@'localhost';
GRANT INSERT, UPDATE, SELECT ON asterisk.vicidial_campaigns TO 'asterisk'@'localhost';
FLUSH PRIVILEGES;

-- === Performance ===

-- Enable slow query log
SET GLOBAL slow_query_log = 'ON';
SET GLOBAL long_query_time = 2;

-- Add indexes to improve query performance
CREATE INDEX idx_campaign_status ON vicidial_list (campaign_id, status);
CREATE INDEX idx_dnc_phone ON vicidial_dnc_list (phone_number);
