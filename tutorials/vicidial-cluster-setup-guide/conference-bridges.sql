-- Insert conference entries for Dialer 1
-- Standard conferences (conferences table)
INSERT INTO conferences (conf_exten, server_ip, extension)
SELECT seq, '10.0.0.11', ''
FROM (
    SELECT 8600001 + seq.n AS seq
    FROM (
        SELECT a.N + b.N * 10 AS n
        FROM (SELECT 0 AS N UNION SELECT 1 UNION SELECT 2 UNION SELECT 3 UNION SELECT 4
              UNION SELECT 5 UNION SELECT 6 UNION SELECT 7 UNION SELECT 8 UNION SELECT 9) a,
             (SELECT 0 AS N UNION SELECT 1 UNION SELECT 2 UNION SELECT 3) b
    ) seq
    WHERE 8600001 + seq.n <= 8600039
) t;

-- ViciDial conferences (vicidial_conferences table)
INSERT INTO vicidial_conferences (conf_exten, server_ip, extension, leave_3way)
SELECT seq, '10.0.0.11', '', 'ENABLED'
FROM (
    SELECT 8600051 + seq.n AS seq
    FROM (
        SELECT a.N + b.N * 10 + c.N * 100 AS n
        FROM (SELECT 0 AS N UNION SELECT 1 UNION SELECT 2 UNION SELECT 3 UNION SELECT 4
              UNION SELECT 5 UNION SELECT 6 UNION SELECT 7 UNION SELECT 8 UNION SELECT 9) a,
             (SELECT 0 AS N UNION SELECT 1 UNION SELECT 2 UNION SELECT 3 UNION SELECT 4
              UNION SELECT 5 UNION SELECT 6 UNION SELECT 7 UNION SELECT 8 UNION SELECT 9) b,
             (SELECT 0 AS N UNION SELECT 1) c
        ) seq
    WHERE 8600051 + seq.n <= 8600250
) t;

-- Repeat for Dialer 2 (10.0.0.12) with ranges 8600040-8600078 and 8600251-8600450
-- Repeat for Dialer 3 (10.0.0.13) with ranges 8600079-8600117 and 8600451-8600650
