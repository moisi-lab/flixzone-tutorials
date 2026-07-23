-- ============================================
-- COUNTRY A: Phones 2001-2090
-- ============================================
-- IMPORTANT: Replace YOUR.SERVER.IP with your actual ViciDial server IP address.
-- Repeat for Country B (change @row := 3000, COUNTRY_B) and
-- Country C (change @row := 4000, COUNTRY_C).

-- Generate 90 phone records for Country A
-- Using a number sequence joined approach

INSERT INTO phones (
  extension, dialplan_number, voicemail_id, phone_ip, computer_ip,
  server_ip, login, pass, status, active_agent_login_server,
  phone_type, fullname, company, picture, messages, old_messages,
  protocol, local_gmt, ASTmgrUSERNAME, ASTmgrSECRET, login_user,
  login_pass, login_campaign, phone_ring_timeout, delete_vm_after_email,
  is_webphone, use_external_server_ip, template_id, on_hook_agent,
  active, phone_context, conf_secret, user_group, voicemail_dump_exten,
  voicemail_timezone, server_phone_ring
)
SELECT
  n.ext, n.ext, n.ext, '', '',
  'YOUR.SERVER.IP', n.ext, 'SecurePass123', 'ACTIVE', 'YOUR.SERVER.IP',
  'SIP', CONCAT('Country A Phone ', n.ext), '', '', 0, 0,
  'SIP', '-5.00', '', '', '',
  '', '', 60, 'N',
  'N', '', '', 'N',
  'Y', 'defaultlog', 'SecurePass123', 'COUNTRY_A', '', '', 'n'
FROM (
  SELECT @row := @row + 1 AS ext
  FROM information_schema.columns a,
       information_schema.columns b,
       (SELECT @row := 2000) r
  LIMIT 90
) n
WHERE NOT EXISTS (SELECT 1 FROM phones WHERE extension = n.ext);
