-- View CDRs
SELECT id, method, from_tag, to_tag, callid, sip_code, sip_reason,
       src_user, dst_user, src_ip, time
FROM acc
ORDER BY time DESC
LIMIT 20;

-- CDR table (if cdr_enable=1)
SELECT id, start_time, end_time, duration,
       src_user, dst_user, src_ip, callid,
       sip_code, sip_reason
FROM cdrs
ORDER BY start_time DESC
LIMIT 20;
