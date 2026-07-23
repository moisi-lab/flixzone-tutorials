-- Complete working example for extension 6001
USE asterisk;

INSERT INTO vicidial_users
(user_id, user_name, pass, full_name, user_level, active,
 extension, phone_login, phone_pass, voicemail_id, voicemail_pass,
 vm_from_email, email, manager_id, created_date)
VALUES
(125, 'john.smith', 'userpass123', 'John Smith', 1, 'Y',
 '6001', 'john.smith', 'pin123', '6001', '1234',
 'john@company.com', 'john@company.com', 1, NOW());

INSERT INTO vicidial_extensions
(extension, dialplan_number, voicemail_id, voicemail_password,
 outbound_cid, recording_status, active, description)
VALUES
('6001', '6001', '6001', '1234', '6001', '', 'Y', 'John Smith Agent');
