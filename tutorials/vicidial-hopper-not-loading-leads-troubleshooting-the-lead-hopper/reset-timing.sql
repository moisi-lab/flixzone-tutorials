-- If next_dial_time is in the future, manually reset it:
UPDATE vicidial_dial_groupz
SET next_dial_time = NOW()
WHERE dial_group_id = 'TEST_DG';

-- Reactivate the campaign if it auto-disabled:
UPDATE vicidial_campaigns
SET active = 'Y', last_load_date = NOW()
WHERE campaign_id = 'TEST_CAMP';

-- Verify the dial group is active:
UPDATE vicidial_dial_groupz
SET active = 'Y'
WHERE dial_group_id = 'TEST_DG';
