-- Enable AMD for a specific campaign
UPDATE vicidial_campaigns
SET answering_machine_detect = 'Y',
    amd_machine_action = 'VOICEMAIL',
    amd_human_action = 'AGENT',
    amd_sensitivity = '2'
WHERE campaign_id = 'TESTCAMP';

-- Verify the change
SELECT campaign_id, answering_machine_detect, amd_machine_action,
       amd_human_action, amd_sensitivity
FROM vicidial_campaigns
WHERE campaign_id = 'TESTCAMP';
