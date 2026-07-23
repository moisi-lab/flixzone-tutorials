-- Compare A/B test results
SELECT
    CASE WHEN amd_group = 'AI' THEN 'AI AMD' ELSE 'Traditional' END AS method,
    COUNT(*) AS total_calls,
    SUM(CASE WHEN amd_result = 'HUMAN' AND actual = 'HUMAN' THEN 1 ELSE 0 END) AS true_human,
    SUM(CASE WHEN amd_result = 'MACHINE' AND actual = 'MACHINE' THEN 1 ELSE 0 END) AS true_machine,
    SUM(CASE WHEN amd_result = 'MACHINE' AND actual = 'HUMAN' THEN 1 ELSE 0 END) AS false_positive,
    ROUND(AVG(processing_time_ms), 0) AS avg_latency_ms
FROM amd_ab_test_log
WHERE test_date >= DATE_SUB(NOW(), INTERVAL 7 DAY)
GROUP BY amd_group;
