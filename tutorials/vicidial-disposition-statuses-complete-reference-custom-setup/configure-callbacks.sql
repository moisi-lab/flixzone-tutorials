-- Configure scheduled callbacks and lead-status mapping for dispositions

-- Link the custom "WARM" disposition to a lead status
UPDATE vicidial_statuses
SET lead_status_id =
  (SELECT COALESCE(MAX(CAST(lead_status AS UNSIGNED)), 0) + 1 FROM vicidial_list)
WHERE status = 'WARM';

-- Or explicitly:
UPDATE vicidial_statuses
SET lead_status = 'CALLBACK'
WHERE status = 'WARM';

-- Enable scheduling on a disposition
-- Callback types: SAME_AGENT (original agent only), ANY_AGENT, VOICEMAIL
UPDATE vicidial_statuses
SET scheduled_status = 'Y',
    callback_type = 'SAME_AGENT',
    scheduled_callback = 'Y'
WHERE status = 'DISPUTE';

-- Verify pending callback records
SELECT lead_id, phone_number, callback_datetime, callback_type
FROM vicidial_callbacks
WHERE callback_datetime > NOW()
LIMIT 10;
