-- Analyze tables for query optimization
ANALYZE TABLE vicidial_users;
ANALYZE TABLE vicidial_log;
ANALYZE TABLE vicidial_campaign;

-- Check and repair if needed
CHECK TABLE vicidial_users;
REPAIR TABLE vicidial_users;

-- View index statistics
SHOW INDEX FROM vicidial_users;
