-- Query to compare AI AMD predictions with agent dispositions
-- Run this daily to calculate real-world accuracy

SELECT
    a.amd_result,
    a.confidence,
    -- Agent disposition from ViciDial
    CASE
        WHEN v.status IN ('A','SALE','CALLBK','NI','NP','DEC')
            THEN 'WAS_HUMAN'
        WHEN v.status IN ('AA','AM','AL','ADC','AFAX')
            THEN 'WAS_MACHINE'
        ELSE 'UNKNOWN'
    END AS actual_type,
    COUNT(*) AS count
FROM ai_amd_log a
LEFT JOIN vicidial_log v ON a.uniqueid = v.uniqueid
WHERE a.call_date >= DATE_SUB(NOW(), INTERVAL 1 DAY)
GROUP BY a.amd_result, actual_type
ORDER BY a.amd_result, actual_type;

-- Results look like:
-- +-----------+--------+-------------+-------+
-- | amd_result| conf   | actual_type | count |
-- +-----------+--------+-------------+-------+
-- | HUMAN     | 0.92   | WAS_HUMAN   | 850   |  <-- True Positive
-- | HUMAN     | 0.85   | WAS_MACHINE | 12    |  <-- False Negative
-- | MACHINE   | 0.94   | WAS_MACHINE | 420   |  <-- True Positive
-- | MACHINE   | 0.88   | WAS_HUMAN   | 8     |  <-- FALSE POSITIVE (bad!)
-- | NOTSURE   | 0.62   | WAS_HUMAN   | 45    |  <-- Correctly cautious
-- | NOTSURE   | 0.58   | WAS_MACHINE | 30    |  <-- Correctly cautious
-- +-----------+--------+-------------+-------+

-- Calculate accuracy metrics
SELECT
    COUNT(*) AS total_calls,
    SUM(CASE WHEN
        (a.amd_result = 'HUMAN' AND v.status IN ('A','SALE','CALLBK','NI','NP','DEC'))
        OR
        (a.amd_result = 'MACHINE' AND v.status IN ('AA','AM','AL','ADC','AFAX'))
        THEN 1 ELSE 0 END) AS correct_predictions,
    ROUND(
        SUM(CASE WHEN
            (a.amd_result = 'HUMAN' AND v.status IN ('A','SALE','CALLBK','NI','NP','DEC'))
            OR
            (a.amd_result = 'MACHINE' AND v.status IN ('AA','AM','AL','ADC','AFAX'))
            THEN 1 ELSE 0 END) * 100.0 / COUNT(*),
        1
    ) AS accuracy_pct,
    -- The dangerous metric: humans we hung up on
    SUM(CASE WHEN a.amd_result = 'MACHINE'
        AND v.status IN ('A','SALE','CALLBK','NI','NP','DEC')
        THEN 1 ELSE 0 END) AS false_positives,
    ROUND(
        SUM(CASE WHEN a.amd_result = 'MACHINE'
            AND v.status IN ('A','SALE','CALLBK','NI','NP','DEC')
            THEN 1 ELSE 0 END) * 100.0 / NULLIF(
            SUM(CASE WHEN a.amd_result = 'MACHINE' THEN 1 ELSE 0 END), 0),
        1
    ) AS false_positive_rate
FROM ai_amd_log a
JOIN vicidial_log v ON a.uniqueid = v.uniqueid
WHERE a.call_date >= DATE_SUB(NOW(), INTERVAL 1 DAY);
