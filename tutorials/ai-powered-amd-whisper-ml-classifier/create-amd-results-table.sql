-- Create a table to store AI AMD results
CREATE TABLE IF NOT EXISTS ai_amd_log (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    uniqueid VARCHAR(50) NOT NULL,
    call_date DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    amd_result ENUM('HUMAN','MACHINE','NOTSURE') NOT NULL,
    confidence DECIMAL(5,4) NOT NULL,
    transcript TEXT,
    processing_time_ms INT NOT NULL,
    campaign_id VARCHAR(20),
    phone_number VARCHAR(20),
    agent_disposition VARCHAR(10) DEFAULT NULL,
    INDEX idx_uniqueid (uniqueid),
    INDEX idx_call_date (call_date),
    INDEX idx_result (amd_result)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
