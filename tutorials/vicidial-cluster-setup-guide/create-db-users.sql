-- ============================================================
-- GRANT STATEMENTS FOR VICIDIAL CLUSTER
-- Replace passwords with strong, unique values!
-- ============================================================

-- User: cron (primary ViciDial operations user)
-- Needs full access to the 'asterisk' database from each server

-- From Web Server 1 (10.0.0.2)
CREATE USER 'cron'@'10.0.0.2' IDENTIFIED BY 'Str0ng_Cr0n_P@ss!';
GRANT ALL PRIVILEGES ON asterisk.* TO 'cron'@'10.0.0.2';

-- From Dialer 1 (10.0.0.11)
CREATE USER 'cron'@'10.0.0.11' IDENTIFIED BY 'Str0ng_Cr0n_P@ss!';
GRANT ALL PRIVILEGES ON asterisk.* TO 'cron'@'10.0.0.11';

-- From Dialer 2 (10.0.0.12)
CREATE USER 'cron'@'10.0.0.12' IDENTIFIED BY 'Str0ng_Cr0n_P@ss!';
GRANT ALL PRIVILEGES ON asterisk.* TO 'cron'@'10.0.0.12';

-- From Dialer 3 (10.0.0.13)
CREATE USER 'cron'@'10.0.0.13' IDENTIFIED BY 'Str0ng_Cr0n_P@ss!';
GRANT ALL PRIVILEGES ON asterisk.* TO 'cron'@'10.0.0.13';

-- User: custom (for custom API/integration scripts)
CREATE USER 'custom'@'10.0.0.2' IDENTIFIED BY 'Str0ng_Cust0m_P@ss!';
GRANT ALL PRIVILEGES ON asterisk.* TO 'custom'@'10.0.0.2';

CREATE USER 'custom'@'10.0.0.11' IDENTIFIED BY 'Str0ng_Cust0m_P@ss!';
GRANT ALL PRIVILEGES ON asterisk.* TO 'custom'@'10.0.0.11';

CREATE USER 'custom'@'10.0.0.12' IDENTIFIED BY 'Str0ng_Cust0m_P@ss!';
GRANT ALL PRIVILEGES ON asterisk.* TO 'custom'@'10.0.0.12';

CREATE USER 'custom'@'10.0.0.13' IDENTIFIED BY 'Str0ng_Cust0m_P@ss!';
GRANT ALL PRIVILEGES ON asterisk.* TO 'custom'@'10.0.0.13';

-- OPTIONAL: Wildcard grant for entire subnet (less secure, but simpler)
-- Use this if you frequently add/remove servers
-- CREATE USER 'cron'@'10.0.0.%' IDENTIFIED BY 'Str0ng_Cr0n_P@ss!';
-- GRANT ALL PRIVILEGES ON asterisk.* TO 'cron'@'10.0.0.%';

-- Keep the localhost user for the DB server itself
-- (ViciDial scripts on the DB server use localhost)
GRANT ALL PRIVILEGES ON asterisk.* TO 'cron'@'localhost';

-- Apply changes
FLUSH PRIVILEGES;
