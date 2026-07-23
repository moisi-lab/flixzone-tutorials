-- Mapping table linking ViciDial users to voicemail boxes

CREATE TABLE IF NOT EXISTS vicidial_voicemail_map (
  user_id INT NOT NULL PRIMARY KEY,
  vm_ext VARCHAR(10),
  vm_password VARCHAR(10),
  vm_email VARCHAR(100),
  vm_enabled ENUM('Y','N') DEFAULT 'Y',
  INDEX idx_user_id (user_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8;

-- Populate from existing active agents
INSERT INTO vicidial_voicemail_map (user_id, vm_ext, vm_password, vm_email, vm_enabled)
SELECT user_id, extension, '9999', email, 'Y'
FROM vicidial_users
WHERE user_status='ACTIVE' AND role='AGENT';
