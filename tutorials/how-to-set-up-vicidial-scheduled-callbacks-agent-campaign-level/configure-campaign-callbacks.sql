-- Enable campaign-level callbacks
UPDATE vicidial_campaigns
SET
  use_callbacks = 'Y',
  callback_attempts = 3,
  callback_interval = 300,
  callback_leadstatus = 'CBHOLD'
WHERE campaign_id = 'YOUR_CAMPAIGN_ID';

-- Verify the update
SELECT campaign_id, use_callbacks, callback_attempts, callback_interval, callback_leadstatus
FROM vicidial_campaigns
WHERE campaign_id = 'YOUR_CAMPAIGN_ID';
