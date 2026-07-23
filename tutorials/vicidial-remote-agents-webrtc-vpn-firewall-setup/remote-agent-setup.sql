-- Remote agent and campaign setup in the ViciDial database

USE asterisk;

-- Insert remote agent with VPN context
INSERT INTO vicidial_users (
  user, pass, full_name, user_level, active,
  allowed_campaigns, phone_login, phone_pass,
  webphone_url, webphone_type
) VALUES (
  'remote-agent-001',
  SHA1('secure-password-here'),
  'John Doe - Remote',
  1,
  'Y',
  'TESTCAMP',
  '6001',
  '9876543210',
  'wss://your-vicidial-domain.com:5061/ws',
  'webrtc'
) ON DUPLICATE KEY UPDATE active='Y';

-- Assign to campaign
UPDATE vicidial_users SET allowed_campaigns='TESTCAMP'
WHERE user='remote-agent-001';

-- Verify
SELECT user, full_name, phone_login, webphone_type FROM vicidial_users
WHERE user='remote-agent-001'\G

-- Create remote test campaign and assign agent
INSERT INTO vicidial_campaigns (
  campaign_id, campaign_name, active, dial_method, lead_order_mix,
  client_greeting, list_name_id, campaign_description
) VALUES (
  'REMOTE01',
  'Remote Test Campaign',
  'Y',
  'POWER',
  50,
  'en-us/welcome',
  1,
  'Campaign for remote agents'
) ON DUPLICATE KEY UPDATE active='Y';

INSERT INTO vicidial_campaign_agents (
  campaign_id, user, active
) VALUES (
  'REMOTE01',
  'remote-agent-001',
  'Y'
);

-- Track remote agent activity (last hour)
SELECT
  vcl.call_date,
  vcl.caller_id_number,
  vcl.called_station_id,
  vcl.call_duration,
  vcl.status,
  vcu.user,
  vcu.phone_login
FROM vicidial_log vcl
JOIN vicidial_users vcu ON vcl.user = vcu.user
WHERE vcu.phone_login LIKE '600%'  -- Remote agent extensions
AND vcl.call_date >= DATE_SUB(NOW(), INTERVAL 1 HOUR)
ORDER BY vcl.call_date DESC;
