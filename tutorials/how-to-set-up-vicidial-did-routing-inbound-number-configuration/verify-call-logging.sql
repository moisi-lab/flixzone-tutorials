-- Check the call was logged to the carrier log
SELECT call_date, caller_id_number, caller_id_name, called_number,
       duration, agent, dispo FROM vicidial_carrier_log
WHERE called_number = '2015550123'
ORDER BY call_date DESC LIMIT 5;

-- Also check ViciDial logs
SELECT call_date, caller_id_number, user, dispo, talk_time, hold_time
FROM vicidial_log
WHERE inbound_group = 'sales_001'
ORDER BY call_date DESC LIMIT 5;
