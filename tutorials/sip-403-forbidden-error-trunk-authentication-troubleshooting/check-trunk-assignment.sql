-- Carrier-level configuration
SELECT carrier_id, carrier_name, auth_type, carrier_user, carrier_pass, ip_address
FROM vicidial_carrier_log ORDER BY date_added DESC LIMIT 10;

-- Verify test-call outcome in the call log
SELECT call_id, caller_id_number, dialed_number, call_status,
       length_in_sec, call_date FROM vicidial_log
WHERE dialed_number = '5551234567'
ORDER BY call_date DESC LIMIT 5;

-- Verify campaign uses the correct trunk
SELECT campaign_id, campaign_name, vtiger_id FROM vicidial_campaigns
WHERE campaign_id = 'TESTCAMP';

SELECT trunk_id, carrier_id FROM vicidial_campaign_carriers
WHERE campaign_id = 'TESTCAMP';

-- Check if leads are filtered to specific trunks
SELECT list_id, carrier_id, count(*) FROM vicidial_list
WHERE carrier_id IS NOT NULL
GROUP BY list_id, carrier_id;
