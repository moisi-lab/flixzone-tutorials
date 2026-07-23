-- Voicemail analytics & reporting queries

-- Voicemail message count per agent
SELECT
    vl.user_id,
    vu.user_name,
    vu.extension,
    COUNT(*) as vm_count,
    AVG(vl.message_length) as avg_duration,
    MAX(vl.call_date) as last_voicemail
FROM vicidial_log vl
JOIN vicidial_users vu ON vl.user_id = vu.user_id
WHERE vl.disposition = 'VOICEMAIL'
GROUP BY vl.user_id
ORDER BY vm_count DESC;

-- Voicemail response time (how long until agent retrieves)
SELECT
    mailbox,
    COUNT(*) as total_voicemails,
    AVG(TIMESTAMPDIFF(HOUR, created, accessed)) as avg_retrieval_hours
FROM voicemail_msgs
WHERE accessed IS NOT NULL
GROUP BY mailbox;
