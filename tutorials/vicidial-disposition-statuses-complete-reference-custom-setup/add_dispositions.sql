-- Add custom disposition statuses to ViciDial
-- Run: mysql -u root -p asterisk < add_dispositions.sql
-- Always test in a development environment first.

USE asterisk;

INSERT INTO vicidial_statuses
(status, status_name, status_details, scheduled_status, customer_viewable, agent_viewable, callback_type, scheduled_callback)
VALUES
('WARM', 'Warm Lead', 'Prospect interested, needs follow-up', 'N', 'N', 'Y', NULL, 'N'),
('SURVEY', 'Survey Completed', 'Customer completed survey', 'N', 'N', 'Y', NULL, 'N'),
('DISPUTE', 'Dispute', 'Customer reports payment issue', 'Y', 'N', 'Y', 'SAME_AGENT', 'Y'),
('DCNTCT', 'Do Not Contact', 'Customer requests no contact', 'N', 'N', 'Y', NULL, 'N'),
('RESCHL', 'Rescheduled', 'Appointment rescheduled', 'Y', 'N', 'Y', 'SAME_AGENT', 'Y'),
('PARTIAL', 'Trial Signup', 'Customer signed up for trial', 'Y', 'N', 'Y', 'ANY_AGENT', 'Y');

-- Verify insertion
SELECT status, status_name, scheduled_status, agent_viewable
FROM vicidial_statuses
WHERE status IN ('WARM', 'SURVEY', 'DISPUTE', 'DCNTCT', 'RESCHL', 'PARTIAL');
