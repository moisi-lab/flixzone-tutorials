-- Clearing temporary & log tables
-- Delete old queue logs (safe to clear, not critical)
DELETE FROM vicidial_api_log WHERE call_date < DATE_SUB(NOW(), INTERVAL 30 DAY);

-- Optimize tables after large deletions
OPTIMIZE TABLE vicidial_log;
OPTIMIZE TABLE vicidial_closer_log;
OPTIMIZE TABLE vicidial_carrier_log;

-- Removing orphaned records
-- Find vicidial_log entries without matching campaigns (read-only check first)
SELECT COUNT(*) FROM vicidial_log vl
WHERE NOT EXISTS (
  SELECT 1 FROM vicidial_campaigns vc
  WHERE vc.campaign_id = vl.campaign_id
) AND vl.call_date < DATE_SUB(NOW(), INTERVAL 180 DAY);

-- If count is acceptable, delete (with caution!)
DELETE FROM vicidial_log WHERE NOT EXISTS (
  SELECT 1 FROM vicidial_campaigns vc
  WHERE vc.campaign_id = vicidial_log.campaign_id
) AND vicidial_log.call_date < DATE_SUB(NOW(), INTERVAL 180 DAY);

-- Removing test records
-- Remove test campaigns and their logs
DELETE vl FROM vicidial_log vl
INNER JOIN vicidial_campaigns vc ON vl.campaign_id = vc.campaign_id
WHERE vc.campaign_name LIKE 'TEST_%'
  AND vl.call_date < DATE_SUB(NOW(), INTERVAL 30 DAY);

DELETE vcl FROM vicidial_closer_log vcl
INNER JOIN vicidial_campaigns vc ON vcl.campaign_id = vc.campaign_id
WHERE vc.campaign_name LIKE 'TEST_%'
  AND vcl.call_date < DATE_SUB(NOW(), INTERVAL 30 DAY);

-- Delete orphaned test campaigns
DELETE FROM vicidial_campaigns WHERE campaign_name LIKE 'TEST_%';
