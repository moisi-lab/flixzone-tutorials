-- Attribution sanity check. ViciDial's call_log AGI rewrites vicidial_log.uniqueid
-- on ANSWERED calls, so dial-time attribution silently misses them.
-- If answered statuses show ~0% tagged, capture the carrier in a hangup handler
-- with CDR(dstchannel) instead of ${UNIQUEID}.
SELECT vl.status, COUNT(*) total,
       SUM(crl.uniqueid IS NOT NULL) tagged,
       ROUND(100*SUM(crl.uniqueid IS NOT NULL)/COUNT(*),1) tag_pct
FROM vicidial_log vl
LEFT JOIN carrier_route_log crl USING(uniqueid)
WHERE vl.call_date >= NOW() - INTERVAL 1 HOUR
GROUP BY vl.status ORDER BY total DESC;
