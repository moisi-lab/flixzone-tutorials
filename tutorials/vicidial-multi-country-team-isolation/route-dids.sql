-- Route a batch of DIDs to Country A's inbound group
INSERT INTO vicidial_inbound_dids (did_pattern, did_description, did_active, did_route, group_id)
VALUES
  ('441234567001', 'Country A DID 1', 'Y', 'IN_GROUP', 'country_a_ingr'),
  ('441234567002', 'Country A DID 2', 'Y', 'IN_GROUP', 'country_a_ingr'),
  ('441234567003', 'Country A DID 3', 'Y', 'IN_GROUP', 'country_a_ingr');

-- Bulk-update existing DIDs to a different inbound group
UPDATE vicidial_inbound_dids
SET group_id = 'country_b_ingr'
WHERE did_pattern IN ('341234567001', '341234567002', '341234567003');
