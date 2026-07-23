-- Query to find calls suitable for training data
-- Run on your ViciDial database (or replica)

-- HUMAN calls: agent talked to a live person
SELECT
    vl.uniqueid,
    vl.phone_number,
    vl.call_date,
    vl.status,
    vl.length_in_sec,
    vl.user AS agent,
    vr.recording_id,
    vr.filename,
    vr.location AS recording_path
FROM vicidial_log vl
JOIN recording_log vr ON vr.vicidial_id = vl.uniqueid
WHERE vl.call_date >= '2026-01-01'
  AND vl.status IN ('SALE','CALLBK','NI','XFER','A','B','CB')  -- Statuses indicating human contact
  AND vl.length_in_sec >= 10                                     -- Long enough to have a real conversation
  AND vr.filename IS NOT NULL
  AND vr.length_in_sec > 3                                       -- Recording exists and has audio
ORDER BY RAND()
LIMIT 1000;

-- MACHINE calls: agent confirmed voicemail/answering machine
SELECT
    vl.uniqueid,
    vl.phone_number,
    vl.call_date,
    vl.status,
    vl.length_in_sec,
    vl.user AS agent,
    vr.recording_id,
    vr.filename,
    vr.location AS recording_path
FROM vicidial_log vl
JOIN recording_log vr ON vr.vicidial_id = vl.uniqueid
WHERE vl.call_date >= '2026-01-01'
  AND vl.status IN ('AA','AM','AL','ADC','AMVM')  -- Answering machine statuses
  AND vl.length_in_sec >= 5
  AND vr.filename IS NOT NULL
  AND vr.length_in_sec > 3
ORDER BY RAND()
LIMIT 1000;
