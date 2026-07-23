-- Callback time zone handling
ALTER TABLE vicidial_callbacks ADD COLUMN timezone_offset varchar(10) DEFAULT '+00:00';

UPDATE vicidial_callbacks cb
JOIN vicidial_list vl ON cb.lead_id = vl.lead_id
SET cb.timezone_offset = vl.state -- Assumes state field maps to timezone
WHERE cb.timezone_offset = '+00:00';
