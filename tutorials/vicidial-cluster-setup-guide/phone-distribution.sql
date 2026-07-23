-- Example: Create 50 phone entries for Dialer 2
INSERT INTO phones (extension, dialplan_number, voicemail_id, phone_ip,
    computer_ip, server_ip, login, pass, status, active, phone_type,
    fullname, company, picture, protocol, local_gmt, ASTmgrUSERNAME,
    ASTmgrSECRET, login_user, login_pass, login_campaign, conf_exten,
    phone_context, phone_ring_timeout, conf_override, codecs_list,
    codecs_with_template, carrier_id, phone_context_a_b)
VALUES
('150', '150', '150', '', '', '10.0.0.12', 'cc150', 'P@ss150!',
 'ACTIVE', 'Y', 'SIP', 'Agent Phone 150', '', '', 'SIP', '-5.00',
 'cron', '1234', '', '', '', '8600150', 'default', '60', '',
 '', '', '', 'default---agent');
-- Repeat for 151-199...
