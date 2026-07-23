-- Callback success rate report (last 7 days)
SELECT
    DATE(callback_time) as callback_date,
    campaign_id,
    COUNT(*) as total_callbacks,
    SUM(CASE WHEN status = 'ANSWERED' THEN 1 ELSE 0 END) as answered,
    SUM(CASE WHEN status = 'FAILED' THEN 1 ELSE 0 END) as failed,
    SUM(CASE WHEN status = 'PENDING' THEN 1 ELSE 0 END) as pending,
    ROUND(SUM(CASE WHEN status = 'ANSWERED' THEN 1 ELSE 0 END) / COUNT(*) * 100, 2) as success_rate_pct
FROM vicidial_callbacks
WHERE callback_time >= DATE_SUB(NOW(), INTERVAL 7 DAY)
GROUP BY DATE(callback_time), campaign_id
ORDER BY callback_date DESC, campaign_id;

-- Agent callback scheduling activity (last day)
SELECT
    user_id,
    campaign_id,
    COUNT(*) as callbacks_scheduled,
    AVG(TIMESTAMPDIFF(MINUTE, callback_time, NOW())) as avg_lead_time_minutes
FROM vicidial_callbacks
WHERE callback_type = 'AGENT'
AND created_date >= DATE_SUB(NOW(), INTERVAL 1 DAY)
GROUP BY user_id, campaign_id
ORDER BY callbacks_scheduled DESC;
