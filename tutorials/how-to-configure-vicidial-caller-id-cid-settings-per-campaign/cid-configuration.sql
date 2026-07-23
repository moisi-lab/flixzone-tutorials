-- Direct campaign CID update
UPDATE vicidial_campaigns
SET outbound_cid='15551234567', cid_name='Acme Sales'
WHERE campaign_id=1;

-- Verify the change immediately
SELECT campaign_id, campaign_name, outbound_cid, cid_name
FROM vicidial_campaigns WHERE campaign_id=1;

-- Bulk update multiple campaigns (by prefix)
UPDATE vicidial_campaigns
SET outbound_cid='16175550123', cid_name='Boston Office'
WHERE campaign_name LIKE 'Boston_%' AND active='Y';

-- Check how many rows were affected
SELECT COUNT(*) FROM vicidial_campaigns
WHERE campaign_name LIKE 'Boston_%' AND active='Y';

-- Agent-level CID override (only applies if campaign CID isn't strict)
UPDATE vicidial_users
SET outbound_cid='15559876543', cid_name='John Smith'
WHERE user='john.smith' AND user_level >= 1;

-- Verify agent override
SELECT user, user_name, outbound_cid, cid_name
FROM vicidial_users WHERE user='john.smith';

-- Report of all campaign CID settings
SELECT
    campaign_id,
    campaign_name,
    outbound_cid,
    cid_name,
    active,
    campaign_type
FROM vicidial_campaigns
WHERE active='Y'
ORDER BY campaign_name;
