-- Per-carrier FAS triage card, last 6 hours.
-- FASR > 0.30 = alert; > 1.0 = near-certain FAS.
SELECT
  crl.carrier,
  COUNT(*) dialed,
  ROUND(100*SUM(vl.status NOT IN ('NA','AB','ADC','DC'))/COUNT(*),1) AS asr_pct,
  ROUND(AVG(IF(vl.status NOT IN ('NA','AB','ADC','DC'),
      vl.length_in_sec, NULL)),1) AS acd_sec,
  SUM(vl.length_in_sec BETWEEN 1 AND 15) AS short_calls,
  ROUND(SUM(vl.length_in_sec BETWEEN 1 AND 15) /
      NULLIF(SUM(vl.status IN ('NA','AB')),0), 3) AS fasr
FROM carrier_route_log crl
JOIN vicidial_log vl USING(uniqueid)
WHERE vl.call_date >= NOW() - INTERVAL 6 HOUR
GROUP BY crl.carrier;
