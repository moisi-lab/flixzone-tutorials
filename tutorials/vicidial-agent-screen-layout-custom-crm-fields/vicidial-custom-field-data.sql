-- Custom field data storage table (per-lead field values)

CREATE TABLE IF NOT EXISTS vicidial_custom_field_data (
    id INT AUTO_INCREMENT PRIMARY KEY,
    lead_id INT NOT NULL,
    field_name VARCHAR(100) NOT NULL,
    field_value LONGTEXT,
    date_created DATETIME DEFAULT CURRENT_TIMESTAMP,
    date_modified DATETIME ON UPDATE CURRENT_TIMESTAMP,
    INDEX idx_lead_id (lead_id),
    INDEX idx_field_name (field_name),
    UNIQUE KEY unique_lead_field (lead_id, field_name)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
