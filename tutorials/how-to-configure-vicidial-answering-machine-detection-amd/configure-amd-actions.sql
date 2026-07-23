-- Machine detection actions (pick one)

-- Option 1: VOICEMAIL (drop message)
UPDATE vicidial_campaigns
SET amd_machine_action = 'VOICEMAIL'
WHERE campaign_id = 'TESTCAMP';

-- Option 2: HANGUP (disconnect call)
-- UPDATE vicidial_campaigns
-- SET amd_machine_action = 'HANGUP'
-- WHERE campaign_id = 'TESTCAMP';

-- Option 3: CALLBACK (queue for callback)
-- UPDATE vicidial_campaigns
-- SET amd_machine_action = 'CALLBACK'
-- WHERE campaign_id = 'TESTCAMP';

-- Human detection actions (pick one)

-- Route to agent
UPDATE vicidial_campaigns
SET amd_human_action = 'AGENT'
WHERE campaign_id = 'TESTCAMP';

-- Or send to voicemail if agent unavailable
-- UPDATE vicidial_campaigns
-- SET amd_human_action = 'VOICEMAIL'
-- WHERE campaign_id = 'TESTCAMP';

-- Adjust sensitivity (1 = most aggressive/human, 5 = most conservative/machine)
UPDATE vicidial_campaigns
SET amd_sensitivity = '2'
WHERE campaign_id = 'TESTCAMP';
