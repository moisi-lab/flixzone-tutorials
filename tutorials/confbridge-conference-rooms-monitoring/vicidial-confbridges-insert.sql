-- Create conference entries for ViciDial
-- Replace YOUR_SERVER_IP with your Asterisk server's IP

INSERT INTO vicidial_confbridges (conf_exten, server_ip, extension)
SELECT 9600000 + seq, 'YOUR_SERVER_IP', ''
FROM (
    SELECT @row := @row + 1 AS seq
    FROM information_schema.columns a,
         information_schema.columns b,
         (SELECT @row := -1) r
    LIMIT 300
) numbers;

-- Verify
SELECT COUNT(*) FROM vicidial_confbridges
WHERE server_ip = 'YOUR_SERVER_IP';
