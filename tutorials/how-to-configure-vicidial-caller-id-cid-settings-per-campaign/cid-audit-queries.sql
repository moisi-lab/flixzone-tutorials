-- Verify logged CID for a campaign (last 24 hours)
SELECT
    call_id,
    campaign_id,
    callerid_number,
    callerid_name,
    call_date,
    status
FROM vicidial_log
WHERE campaign_id=1 AND call_date >= DATE_SUB(NOW(), INTERVAL 24 HOUR)
ORDER BY call_date DESC
LIMIT 10;

-- Audit CID configuration changes over time (if archive table exists)
SELECT
    campaign_id,
    campaign_name,
    outbound_cid,
    cid_name,
    modification_date
FROM vicidial_campaigns_archive
WHERE campaign_id=1
ORDER BY modification_date DESC;

-- Daily CID verification report (last 7 days)
SELECT
    DATE(call_date) as call_date,
    campaign_id,
    COUNT(*) as call_count,
    COUNT(DISTINCT callerid_number) as unique_cids
FROM vicidial_log
WHERE call_date >= DATE_SUB(NOW(), INTERVAL 7 DAY)
GROUP BY DATE(call_date), campaign_id
ORDER BY call_date DESC;
