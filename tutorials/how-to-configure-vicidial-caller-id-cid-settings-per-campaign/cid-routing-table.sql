-- Area code-based CID routing lookup table
CREATE TABLE IF NOT EXISTS vicidial_cid_routing (
    cid_route_id INT AUTO_INCREMENT PRIMARY KEY,
    campaign_id INT,
    area_code VARCHAR(3),
    outbound_cid VARCHAR(20),
    active CHAR(1) DEFAULT 'Y'
);

-- Populate with examples
INSERT INTO vicidial_cid_routing (campaign_id, area_code, outbound_cid, active)
VALUES
    (1, '617', '16175551234', 'Y'),
    (1, '212', '12125559876', 'Y'),
    (1, '310', '13105554321', 'Y');
