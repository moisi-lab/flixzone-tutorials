-- Map a single DID number to an inbound group
INSERT INTO vicidial_phone_codes
(phone_code, phone_code_name, inbound_group, call_type, active,
 description)
VALUES
('2015550123', 'Sales DID Main', 'sales_001', 'INGROUP', 'Y',
 'Primary sales inbound DID');

-- Map multiple DIDs to the same group
INSERT INTO vicidial_phone_codes
(phone_code, phone_code_name, inbound_group, call_type, active, description)
VALUES
('2015550123', 'Sales DID 1', 'sales_001', 'INGROUP', 'Y', 'Sales line'),
('2015550124', 'Sales DID 2', 'sales_001', 'INGROUP', 'Y', 'Sales line'),
('2015550125', 'Sales DID 3', 'sales_001', 'INGROUP', 'Y', 'Sales line');

-- Verify mapping
SELECT phone_code, inbound_group, call_type, active
FROM vicidial_phone_codes
WHERE inbound_group = 'sales_001' ORDER BY phone_code;
