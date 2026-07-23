-- Conference monitor logging table + useful queries

CREATE TABLE IF NOT EXISTS conference_monitor_log (
    id              BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    conf_exten      VARCHAR(20)   NOT NULL,
    agent_user      VARCHAR(50)   NOT NULL,
    member_count    INT           NOT NULL DEFAULT 0,
    members_json    TEXT,
    action_taken    VARCHAR(50)   NOT NULL DEFAULT 'log',
    created_at      DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,

    INDEX idx_conf_exten (conf_exten),
    INDEX idx_agent_user (agent_user),
    INDEX idx_created_at (created_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Recent issues (last 24 hours)
SELECT conf_exten, agent_user, member_count, action_taken, created_at
FROM conference_monitor_log
WHERE created_at >= NOW() - INTERVAL 24 HOUR
ORDER BY created_at DESC;

-- Agents with most conference issues
SELECT agent_user, COUNT(*) AS issue_count
FROM conference_monitor_log
WHERE created_at >= NOW() - INTERVAL 7 DAY
GROUP BY agent_user
ORDER BY issue_count DESC
LIMIT 10;

-- Hourly issue distribution (find peak times)
SELECT HOUR(created_at) AS hour, COUNT(*) AS issues
FROM conference_monitor_log
WHERE created_at >= NOW() - INTERVAL 30 DAY
GROUP BY HOUR(created_at)
ORDER BY hour;

-- Cleanup old entries (keep 90 days)
DELETE FROM conference_monitor_log
WHERE created_at < NOW() - INTERVAL 90 DAY;
