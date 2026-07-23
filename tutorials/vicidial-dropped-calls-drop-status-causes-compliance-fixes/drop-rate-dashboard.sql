-- Run in phpMyAdmin or MySQL client to see real-time DROP metrics
SELECT
    DATE_FORMAT(call_date, '%Y-%m-%d %H:00') as hour,
    COUNT(*) as total_calls,
    SUM(IF(status='DROP', 1, 0)) as drops,
    ROUND(100.0 * SUM(IF(status='DROP', 1, 0)) / COUNT(*), 2) as drop_rate,
    SUM(IF(status='ANSWER', 1, 0)) as answered,
    SUM(IF(status='NO ANS', 1, 0)) as no_answer
FROM vicidial_log
WHERE call_date >= DATE_SUB(NOW(), INTERVAL 24 HOUR)
GROUP BY DATE_FORMAT(call_date, '%Y-%m-%d %H:00')
ORDER BY call_date DESC;
