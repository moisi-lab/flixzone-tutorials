-- Custom screen layout presets for different agent types

-- Create layout preference table
CREATE TABLE IF NOT EXISTS agent_screen_layouts (
    layout_id INT AUTO_INCREMENT PRIMARY KEY,
    layout_name VARCHAR(100) NOT NULL,
    layout_description TEXT,
    campaign_id INT,
    user_group VARCHAR(50),
    field_configuration JSON,
    active TINYINT DEFAULT 1,
    date_created DATETIME DEFAULT CURRENT_TIMESTAMP,
    date_modified DATETIME ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Insert preset layouts
INSERT INTO agent_screen_layouts
(layout_name, campaign_id, user_group, field_configuration, active)
VALUES
(
    'Sales Agent Layout',
    101,
    'SALES',
    '[{"field":"customer_tier","position":1,"visible":true},{"field":"previous_purchase_amount","position":2,"visible":true}]',
    1
);

INSERT INTO agent_screen_layouts
(layout_name, campaign_id, user_group, field_configuration, active)
VALUES
(
    'Support Agent Layout',
    102,
    'SUPPORT',
    '[{"field":"issue_type","position":1,"visible":true},{"field":"priority","position":2,"visible":true}]',
    1
);
