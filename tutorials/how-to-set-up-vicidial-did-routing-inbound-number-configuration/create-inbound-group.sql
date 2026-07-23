-- Create an inbound group via direct database insertion
INSERT INTO vicidial_inbound_groups
(inbound_group_id, inbound_group_name, active, calls_in_queue_limit,
 greeting_id, hold_id, voicemail_id, cid_group_id, call_recording,
 web_form_address, web_form_recording, default_group, park_extension,
 park_timeout)
VALUES
('sales_001', 'Sales_Queue_001', 'Y', 100, 1, 1, 1, 'EXTERNAL', 'Y',
 '', 'N', 'Y', '6900', 1800);

-- Verify creation
SELECT inbound_group_id, inbound_group_name, active FROM vicidial_inbound_groups
WHERE inbound_group_id = 'sales_001';
