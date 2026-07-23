-- Disposition rules and automation

-- View existing rules
SELECT rule_id, disposition, pause_after_call, seconds_pause, pause_type
FROM vicidial_disposition_rules;

-- Force a 60-second pause on agents after they log a sale disposition
INSERT INTO vicidial_disposition_rules
(disposition, pause_after_call, seconds_pause, pause_type)
VALUES
('SALE', 'Y', 60, 'AFTER_SALE_PAUSE');

-- Log which dispositions hit DNC
SELECT COUNT(*), disposition
FROM vicidial_log
WHERE disposition IN ('DNCS', 'DLEADS')
GROUP BY disposition;
