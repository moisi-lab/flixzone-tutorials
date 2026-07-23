-- Optimize all main tables after archival
-- Note: OPTIMIZE TABLE locks the table briefly. Schedule during maintenance
-- windows or use OPTIMIZE TABLE ... LOCK=NONE (MySQL 8.0+).
OPTIMIZE TABLE vicidial_log;
OPTIMIZE TABLE vicidial_closer_log;
OPTIMIZE TABLE vicidial_carrier_log;
OPTIMIZE TABLE vicidial_campaign_log;
OPTIMIZE TABLE vicidial_list_log;
OPTIMIZE TABLE vicidial_statistic_log;

-- Check table integrity
CHECK TABLE vicidial_log;
CHECK TABLE vicidial_closer_log;

-- Rebuild indexes after major deletes (recreate for faster queries post-cleanup)
ALTER TABLE vicidial_log ENGINE=InnoDB;
ALTER TABLE vicidial_closer_log ENGINE=InnoDB;
ALTER TABLE vicidial_carrier_log ENGINE=InnoDB;

-- Check how much space you reclaimed
SELECT
  TABLE_NAME,
  ROUND(((DATA_LENGTH + INDEX_LENGTH) / 1024 / 1024 / 1024), 2) as size_gb
FROM information_schema.TABLES
WHERE TABLE_SCHEMA = 'asterisk'
  AND TABLE_NAME IN ('vicidial_log', 'vicidial_closer_log', 'vicidial_carrier_log')
ORDER BY (DATA_LENGTH + INDEX_LENGTH) DESC;
