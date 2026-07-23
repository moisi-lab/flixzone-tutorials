-- Count available leads for the campaign
SELECT COUNT(*) as total_leads,
       SUM(CASE WHEN status = 'NEW' THEN 1 ELSE 0 END) as new_leads,
       SUM(CASE WHEN status = 'CALL' THEN 1 ELSE 0 END) as call_leads,
       SUM(CASE WHEN status = 'CALLBK' THEN 1 ELSE 0 END) as callback_leads
FROM vicidial_list
WHERE campaign_id = 'TEST_CAMP';

-- Check the status distribution
SELECT status, COUNT(*) as count
FROM vicidial_list
WHERE campaign_id = 'TEST_CAMP'
GROUP BY status
ORDER BY count DESC;

-- Simulate a hopper load manually (eligible leads)
SELECT lead_id, phone_number, status, called_count
FROM vicidial_list
WHERE campaign_id = 'TEST_CAMP'
AND status IN ('NEW', 'CALL', 'CALLBK')
AND (called_count < 3 OR called_count IS NULL)
ORDER BY RAND()
LIMIT 5;
