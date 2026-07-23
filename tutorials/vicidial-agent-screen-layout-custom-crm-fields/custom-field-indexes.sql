-- Performance indexes for custom field tables

-- Optimize custom_fields table
ALTER TABLE custom_fields
ADD INDEX idx_field_name (field_name),
ADD INDEX idx_active (active);

-- Optimize custom field data table
ALTER TABLE vicidial_custom_field_data
ADD INDEX idx_lead_field (lead_id, field_name),
ADD INDEX idx_modified (date_modified);
