-- Enable call recording at the inbound group level
UPDATE vicidial_inbound_groups
SET call_recording = 'Y',
    record_calls = 'Y'
WHERE inbound_group_id = 'sales_001';
