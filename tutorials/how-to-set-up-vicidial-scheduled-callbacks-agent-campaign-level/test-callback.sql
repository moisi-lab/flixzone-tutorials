-- Insert a test callback 5 minutes in the future
INSERT INTO vicidial_callbacks
(lead_id, campaign_id, callback_time, callback_type, user_id, phone_number, notes, status, max_attempts)
VALUES
(12345, 'TESTCAMP', DATE_ADD(NOW(), INTERVAL 5 MINUTE), 'AGENT', 'testuser', '15551234567', 'Test callback', 'PENDING', 3);

-- Verify the insert
SELECT callback_id, lead_id, callback_time, status, attempt_count
FROM vicidial_callbacks
WHERE lead_id = 12345;

-- Check the status after the callback attempt
SELECT callback_id, lead_id, status, attempt_count, processed_date
FROM vicidial_callbacks
WHERE lead_id = 12345
ORDER BY processed_date DESC;
