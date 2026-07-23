-- Real-world configuration example: complete working test campaign setup

-- Create a test campaign
INSERT INTO vicidial_campaigns
(campaign_id, campaign_name, active, dial_method, agents_logged_in,
 rate_frame, calls_queued, carrier_id, max_leads_for_24hrs)
VALUES
('TEST_CAMPAIGN', 'Test Campaign', 'Y', 'ADAPT', 0,
 60, 10, 'SIP_CARRIER', 100);

-- Assign a user to the campaign
UPDATE vicidial_users
SET campaign_id = 'TEST_CAMPAIGN', active = 'Y'
WHERE user = 'test_agent';

-- Insert test leads
INSERT INTO vicidial_list
(campaign_id, phone_number, status, gmt_offset_now, entry_date)
VALUES
('TEST_CAMPAIGN', '5551234567', 'NEW', '-5', NOW()),
('TEST_CAMPAIGN', '5559876543', 'NEW', '-5', NOW()),
('TEST_CAMPAIGN', '5552468135', 'NEW', '-5', NOW());
