-- Query existing carriers
SELECT carrier_id, carrier_name, active FROM vicidial_carriers LIMIT 10;

-- Insert a new carrier (e.g., VoIP.ms)
INSERT INTO vicidial_carriers
(carrier_id, carrier_name, active, carrier_type, max_inbound, max_outbound,
 inbound_cid, description)
VALUES
('VOIPMS', 'VoIP.ms', 'Y', 'SIP', 50, 100, 'Y', 'Primary SIP carrier');
