-- Creating custom CRM fields and assigning them to campaigns

-- Example 1: Customer Tier dropdown
INSERT INTO custom_fields
(field_name, field_label, field_type, active, field_options, date_created)
VALUES
(
  'customer_tier',
  'Customer Tier',
  'SELECT',
  1,
  'Standard|Gold|Platinum',
  NOW()
);

-- Example 2: Previous Purchase Amount field
INSERT INTO custom_fields
(field_name, field_label, field_type, active, date_created)
VALUES
('previous_purchase_amount', 'Previous Purchase Amount ($)', 'NUMERIC', 1, NOW());

-- Example 3: Last Contact Date field
INSERT INTO custom_fields
(field_name, field_label, field_type, active, date_created)
VALUES
('last_contact_date', 'Last Contact Date', 'DATE', 1, NOW());

-- Example 4: Compliance Notes field
INSERT INTO custom_fields
(field_name, field_label, field_type, active, date_created)
VALUES
('compliance_notes', 'Compliance Notes', 'TEXTAREA', 1, NOW());

-- Get the campaign ID
SELECT campaign_id, campaign_name FROM vicidial_campaigns
WHERE campaign_name = 'Sales_Campaign_001';

-- Assign custom field to campaign (assuming campaign_id = 101)
INSERT INTO vicidial_campaign_fields
(campaign_id, field_id, field_position, active, date_created)
VALUES
(101, (SELECT field_id FROM custom_fields WHERE field_name = 'customer_tier'), 1, 1, NOW());

-- Update field positions for campaign 101 (display order on agent screen)
UPDATE vicidial_campaign_fields
SET field_position = 1
WHERE campaign_id = 101 AND field_id = (SELECT field_id FROM custom_fields WHERE field_name = 'customer_tier');

UPDATE vicidial_campaign_fields
SET field_position = 2
WHERE campaign_id = 101 AND field_id = (SELECT field_id FROM custom_fields WHERE field_name = 'previous_purchase_amount');

UPDATE vicidial_campaign_fields
SET field_position = 3
WHERE campaign_id = 101 AND field_id = (SELECT field_id FROM custom_fields WHERE field_name = 'last_contact_date');
