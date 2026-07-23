-- Full database schema for the AI voice agent (Appendix C)

-- DID Company Mapping
CREATE TABLE did_company_map (
    id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    did VARCHAR(20) NOT NULL,
    clean_name VARCHAR(255) NOT NULL,
    trade_type ENUM('plumbing','electrical','drainage','locksmith') NOT NULL,
    callout_fee INT NOT NULL DEFAULT 49,
    area VARCHAR(100) DEFAULT NULL,
    active TINYINT(1) DEFAULT 1,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    UNIQUE KEY idx_did (did)
) ENGINE=InnoDB DEFAULT CHARSET=utf8;

-- Sample data
INSERT INTO did_company_map (did, clean_name, trade_type, callout_fee, area) VALUES
('442039962952', 'George The Plumber', 'plumbing', 48, 'South London'),
('442039962953', 'Robinson Electrical', 'electrical', 49, 'North London'),
('442039962954', 'Express Drainage', 'drainage', 49, 'Central London'),
('442039962955', 'City Locksmiths', 'locksmith', 49, 'East London'),
('442039962956', 'James Plumber''s', 'plumbing', 49, 'West London');

-- Call History (for repeat-caller detection)
CREATE TABLE call_history (
    id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    phone_number VARCHAR(20) NOT NULL,
    did VARCHAR(20) NOT NULL,
    call_time DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    company_name VARCHAR(255) DEFAULT NULL,
    trade_type VARCHAR(20) DEFAULT NULL,
    outcome VARCHAR(30) DEFAULT NULL,
    KEY idx_phone_did (phone_number, did),
    KEY idx_call_time (call_time)
) ENGINE=InnoDB DEFAULT CHARSET=utf8;

-- AI Agent Bookings
CREATE TABLE ai_agent_bookings (
    id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    customer_name VARCHAR(255) NOT NULL,
    customer_phone VARCHAR(30) NOT NULL,
    postcode VARCHAR(10) NOT NULL,
    address VARCHAR(500) NOT NULL,
    problem_description TEXT NOT NULL,
    trade_type VARCHAR(20) NOT NULL,
    callout_fee INT NOT NULL DEFAULT 49,
    did_number VARCHAR(30) DEFAULT NULL,
    company_name VARCHAR(255) DEFAULT NULL,
    is_repeat TINYINT(1) DEFAULT 0,
    outcome VARCHAR(30) DEFAULT 'booked',
    dispatched TINYINT(1) DEFAULT 0,
    notes TEXT DEFAULT NULL,
    PRIMARY KEY (id),
    KEY idx_phone (customer_phone),
    KEY idx_created (created_at),
    KEY idx_dispatched (dispatched)
) ENGINE=InnoDB DEFAULT CHARSET=utf8;
