-- Synchronize database records for extension 6001

-- If the extension doesn't exist in vicidial_extensions, create it:
INSERT INTO vicidial_extensions
(extension, dialplan_number, voicemail_id, voicemail_password,
 outbound_cid, recording_status, active, description)
VALUES
('6001', '6001', '6001', '1234', '6001', '', 'Y', 'Agent extension 6001');

-- To update an existing record:
UPDATE vicidial_extensions
SET dialplan_number = '6001',
    voicemail_id = '6001',
    voicemail_password = '1234',
    active = 'Y'
WHERE extension = '6001';

-- Ensure the user's extension matches:
UPDATE vicidial_users
SET extension = '6001',
    active = 'Y'
WHERE user_name = 'john.smith';

-- Verify consistency (both should return 6001):
SELECT vu.user_name, vu.extension, ve.extension as db_extension
FROM vicidial_users vu
LEFT JOIN vicidial_extensions ve ON vu.extension = ve.extension
WHERE vu.user_name = 'john.smith';
