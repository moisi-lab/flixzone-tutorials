-- Ensure drop calls aren't auto-retried without proper hooks
SELECT COUNT(*) FROM vicidial_log
WHERE status = 'DROP'
  AND retry_flag = 1
  AND call_date >= DATE_SUB(NOW(), INTERVAL 24 HOUR);

-- Verify DNC compliance
SELECT COUNT(*) FROM vicidial_log vl
WHERE vl.status = 'DROP'
  AND EXISTS (
    SELECT 1 FROM vicidial_dnc_phone_number dpn
    WHERE dpn.phone_number = vl.phone_number
  )
  AND vl.call_date >= DATE_SUB(NOW(), INTERVAL 24 HOUR);
