-- =============================================================================
-- Asterisk Database Schema
-- Executed automatically on first MariaDB container start
-- =============================================================================

USE asterisk;

-- ---- CDR Table ----
CREATE TABLE IF NOT EXISTS cdr (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    calldate DATETIME NOT NULL DEFAULT '1970-01-01 00:00:00',
    clid VARCHAR(80) NOT NULL DEFAULT '',
    src VARCHAR(80) NOT NULL DEFAULT '',
    dst VARCHAR(80) NOT NULL DEFAULT '',
    dcontext VARCHAR(80) NOT NULL DEFAULT '',
    channel VARCHAR(80) NOT NULL DEFAULT '',
    dstchannel VARCHAR(80) NOT NULL DEFAULT '',
    lastapp VARCHAR(80) NOT NULL DEFAULT '',
    lastdata VARCHAR(80) NOT NULL DEFAULT '',
    duration INT NOT NULL DEFAULT 0,
    billsec INT NOT NULL DEFAULT 0,
    disposition VARCHAR(45) NOT NULL DEFAULT '',
    amaflags INT NOT NULL DEFAULT 0,
    accountcode VARCHAR(20) NOT NULL DEFAULT '',
    uniqueid VARCHAR(150) NOT NULL DEFAULT '',
    userfield VARCHAR(255) NOT NULL DEFAULT '',
    peeraccount VARCHAR(20) NOT NULL DEFAULT '',
    linkedid VARCHAR(150) NOT NULL DEFAULT '',
    sequence INT NOT NULL DEFAULT 0,
    PRIMARY KEY (id),
    INDEX idx_calldate (calldate),
    INDEX idx_dst (dst),
    INDEX idx_src (src),
    INDEX idx_uniqueid (uniqueid),
    INDEX idx_disposition (disposition),
    INDEX idx_accountcode (accountcode),
    INDEX idx_clid (clid(20))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ---- PJSIP Realtime Tables ----
-- These allow you to manage SIP endpoints via database instead of config files

-- Endpoints
CREATE TABLE IF NOT EXISTS ps_endpoints (
    id VARCHAR(40) NOT NULL,
    transport VARCHAR(40) DEFAULT NULL,
    aors VARCHAR(200) DEFAULT NULL,
    auth VARCHAR(40) DEFAULT NULL,
    context VARCHAR(40) DEFAULT 'from-internal',
    disallow VARCHAR(200) DEFAULT 'all',
    allow VARCHAR(200) DEFAULT 'opus,g722,ulaw,alaw',
    direct_media ENUM('yes','no') DEFAULT 'no',
    connected_line_method VARCHAR(40) DEFAULT NULL,
    direct_media_method VARCHAR(40) DEFAULT NULL,
    direct_media_glare_mitigation VARCHAR(40) DEFAULT NULL,
    disable_direct_media_on_nat ENUM('yes','no') DEFAULT NULL,
    dtmf_mode VARCHAR(40) DEFAULT 'rfc4733',
    external_media_address VARCHAR(40) DEFAULT NULL,
    force_rport ENUM('yes','no') DEFAULT 'yes',
    ice_support ENUM('yes','no') DEFAULT 'no',
    identify_by VARCHAR(80) DEFAULT NULL,
    mailboxes VARCHAR(40) DEFAULT NULL,
    media_address VARCHAR(40) DEFAULT NULL,
    media_encryption VARCHAR(40) DEFAULT 'no',
    media_use_received_transport ENUM('yes','no') DEFAULT NULL,
    100rel VARCHAR(40) DEFAULT NULL,
    outbound_auth VARCHAR(40) DEFAULT NULL,
    outbound_proxy VARCHAR(256) DEFAULT NULL,
    rewrite_contact ENUM('yes','no') DEFAULT 'yes',
    rtp_ipv6 ENUM('yes','no') DEFAULT NULL,
    rtp_symmetric ENUM('yes','no') DEFAULT 'yes',
    send_diversion ENUM('yes','no') DEFAULT NULL,
    send_pai ENUM('yes','no') DEFAULT 'yes',
    send_rpid ENUM('yes','no') DEFAULT 'yes',
    timers_min_se INT DEFAULT NULL,
    timers VARCHAR(40) DEFAULT NULL,
    timers_sess_expires INT DEFAULT NULL,
    callerid VARCHAR(40) DEFAULT NULL,
    callerid_privacy VARCHAR(40) DEFAULT NULL,
    callerid_tag VARCHAR(40) DEFAULT NULL,
    trust_id_inbound ENUM('yes','no') DEFAULT 'yes',
    trust_id_outbound ENUM('yes','no') DEFAULT NULL,
    use_ptime ENUM('yes','no') DEFAULT NULL,
    use_avpf ENUM('yes','no') DEFAULT NULL,
    force_avp ENUM('yes','no') DEFAULT NULL,
    media_encryption_optimistic ENUM('yes','no') DEFAULT NULL,
    inband_progress ENUM('yes','no') DEFAULT NULL,
    call_group VARCHAR(40) DEFAULT NULL,
    pickup_group VARCHAR(40) DEFAULT NULL,
    named_call_group VARCHAR(40) DEFAULT NULL,
    named_pickup_group VARCHAR(40) DEFAULT NULL,
    device_state_busy_at INT DEFAULT NULL,
    t38_udptl ENUM('yes','no') DEFAULT NULL,
    t38_udptl_ec VARCHAR(40) DEFAULT NULL,
    t38_udptl_maxdatagram INT DEFAULT NULL,
    fax_detect ENUM('yes','no') DEFAULT NULL,
    t38_udptl_nat ENUM('yes','no') DEFAULT NULL,
    t38_udptl_ipv6 ENUM('yes','no') DEFAULT NULL,
    tone_zone VARCHAR(40) DEFAULT NULL,
    language VARCHAR(40) DEFAULT NULL,
    one_touch_recording ENUM('yes','no') DEFAULT NULL,
    record_on_feature VARCHAR(40) DEFAULT NULL,
    record_off_feature VARCHAR(40) DEFAULT NULL,
    rtp_engine VARCHAR(40) DEFAULT NULL,
    allow_transfer ENUM('yes','no') DEFAULT NULL,
    allow_subscribe ENUM('yes','no') DEFAULT NULL,
    sdp_owner VARCHAR(40) DEFAULT NULL,
    sdp_session VARCHAR(40) DEFAULT NULL,
    tos_audio VARCHAR(10) DEFAULT NULL,
    tos_video VARCHAR(10) DEFAULT NULL,
    sub_min_expiry INT DEFAULT NULL,
    from_domain VARCHAR(40) DEFAULT NULL,
    from_user VARCHAR(40) DEFAULT NULL,
    mwi_from_user VARCHAR(40) DEFAULT NULL,
    dtls_verify VARCHAR(40) DEFAULT NULL,
    dtls_rekey VARCHAR(40) DEFAULT NULL,
    dtls_cert_file VARCHAR(200) DEFAULT NULL,
    dtls_private_key VARCHAR(200) DEFAULT NULL,
    dtls_cipher VARCHAR(200) DEFAULT NULL,
    dtls_ca_file VARCHAR(200) DEFAULT NULL,
    dtls_ca_path VARCHAR(200) DEFAULT NULL,
    dtls_setup VARCHAR(40) DEFAULT NULL,
    srtp_tag_32 ENUM('yes','no') DEFAULT NULL,
    webrtc ENUM('yes','no') DEFAULT 'no',
    PRIMARY KEY (id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Authentication
CREATE TABLE IF NOT EXISTS ps_auths (
    id VARCHAR(40) NOT NULL,
    auth_type VARCHAR(40) DEFAULT 'userpass',
    nonce_lifetime INT DEFAULT NULL,
    md5_cred VARCHAR(40) DEFAULT NULL,
    password VARCHAR(80) DEFAULT NULL,
    realm VARCHAR(40) DEFAULT NULL,
    username VARCHAR(40) DEFAULT NULL,
    PRIMARY KEY (id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- AORs (Address of Record)
CREATE TABLE IF NOT EXISTS ps_aors (
    id VARCHAR(40) NOT NULL,
    contact VARCHAR(255) DEFAULT NULL,
    default_expiration INT DEFAULT 300,
    mailboxes VARCHAR(80) DEFAULT NULL,
    max_contacts INT DEFAULT 3,
    minimum_expiration INT DEFAULT 60,
    remove_existing ENUM('yes','no') DEFAULT 'yes',
    qualify_frequency INT DEFAULT 60,
    qualify_timeout FLOAT DEFAULT 3.0,
    authenticate_qualify ENUM('yes','no') DEFAULT NULL,
    outbound_proxy VARCHAR(256) DEFAULT NULL,
    support_path ENUM('yes','no') DEFAULT NULL,
    PRIMARY KEY (id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Contacts (registered devices)
CREATE TABLE IF NOT EXISTS ps_contacts (
    id VARCHAR(255) NOT NULL,
    uri VARCHAR(255) DEFAULT NULL,
    expiration_time BIGINT DEFAULT NULL,
    qualify_frequency INT DEFAULT NULL,
    outbound_proxy VARCHAR(256) DEFAULT NULL,
    path TEXT DEFAULT NULL,
    user_agent VARCHAR(255) DEFAULT NULL,
    qualify_timeout FLOAT DEFAULT NULL,
    reg_server VARCHAR(20) DEFAULT NULL,
    authenticate_qualify ENUM('yes','no') DEFAULT NULL,
    via_addr VARCHAR(40) DEFAULT NULL,
    via_port INT DEFAULT NULL,
    call_id VARCHAR(255) DEFAULT NULL,
    endpoint VARCHAR(40) DEFAULT NULL,
    prune_on_boot ENUM('yes','no') DEFAULT 'yes',
    PRIMARY KEY (id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Endpoint Identification by IP
CREATE TABLE IF NOT EXISTS ps_endpoint_id_ips (
    id VARCHAR(40) NOT NULL,
    endpoint VARCHAR(40) DEFAULT NULL,
    match VARCHAR(80) DEFAULT NULL,
    srv_lookups ENUM('yes','no') DEFAULT NULL,
    match_header VARCHAR(255) DEFAULT NULL,
    PRIMARY KEY (id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Domain Aliases
CREATE TABLE IF NOT EXISTS ps_domain_aliases (
    id VARCHAR(40) NOT NULL,
    domain VARCHAR(80) DEFAULT NULL,
    PRIMARY KEY (id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Registrations (outbound registration to SIP trunks)
CREATE TABLE IF NOT EXISTS ps_registrations (
    id VARCHAR(40) NOT NULL,
    auth_rejection_permanent ENUM('yes','no') DEFAULT NULL,
    client_uri VARCHAR(255) DEFAULT NULL,
    contact_user VARCHAR(40) DEFAULT NULL,
    expiration INT DEFAULT NULL,
    max_retries INT DEFAULT NULL,
    outbound_auth VARCHAR(40) DEFAULT NULL,
    outbound_proxy VARCHAR(256) DEFAULT NULL,
    retry_interval INT DEFAULT NULL,
    forbidden_retry_interval INT DEFAULT NULL,
    server_uri VARCHAR(255) DEFAULT NULL,
    transport VARCHAR(40) DEFAULT NULL,
    support_path ENUM('yes','no') DEFAULT NULL,
    line ENUM('yes','no') DEFAULT NULL,
    endpoint VARCHAR(40) DEFAULT NULL,
    PRIMARY KEY (id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ---- Voicemail Users Table ----
CREATE TABLE IF NOT EXISTS voicemail_users (
    uniqueid INT UNSIGNED NOT NULL AUTO_INCREMENT,
    context VARCHAR(50) NOT NULL DEFAULT 'default',
    mailbox VARCHAR(20) NOT NULL,
    password VARCHAR(20) NOT NULL DEFAULT '1234',
    fullname VARCHAR(150) DEFAULT NULL,
    email VARCHAR(250) DEFAULT NULL,
    pager VARCHAR(250) DEFAULT NULL,
    tz VARCHAR(80) DEFAULT 'central',
    attach ENUM('yes','no') DEFAULT 'yes',
    saycid ENUM('yes','no') DEFAULT 'yes',
    dialout VARCHAR(10) DEFAULT NULL,
    callback VARCHAR(10) DEFAULT NULL,
    review ENUM('yes','no') DEFAULT 'no',
    operator ENUM('yes','no') DEFAULT 'no',
    envelope ENUM('yes','no') DEFAULT 'no',
    sayduration ENUM('yes','no') DEFAULT 'yes',
    saydurationm INT DEFAULT 1,
    sendvoicemail ENUM('yes','no') DEFAULT 'no',
    delete_vm ENUM('yes','no') DEFAULT 'no',
    nextaftercmd ENUM('yes','no') DEFAULT 'yes',
    forcename ENUM('yes','no') DEFAULT 'no',
    forcegreetings ENUM('yes','no') DEFAULT 'no',
    hidefromdir ENUM('yes','no') DEFAULT 'yes',
    stamp DATETIME DEFAULT NULL,
    PRIMARY KEY (uniqueid),
    INDEX idx_context_mailbox (context, mailbox)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ---- Queue Tables (for call queues) ----
CREATE TABLE IF NOT EXISTS queue_members (
    uniqueid INT UNSIGNED NOT NULL AUTO_INCREMENT,
    membername VARCHAR(40) DEFAULT NULL,
    queue_name VARCHAR(128) DEFAULT NULL,
    interface VARCHAR(128) DEFAULT NULL,
    penalty INT DEFAULT NULL,
    paused INT DEFAULT NULL,
    state_interface VARCHAR(128) DEFAULT NULL,
    PRIMARY KEY (uniqueid),
    UNIQUE INDEX idx_queue_interface (queue_name, interface)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS queue_rules (
    rule_name VARCHAR(80) NOT NULL DEFAULT '',
    time VARCHAR(32) NOT NULL DEFAULT '0',
    min_penalty VARCHAR(32) NOT NULL DEFAULT '0',
    max_penalty VARCHAR(32) NOT NULL DEFAULT '0',
    INDEX idx_rule_name (rule_name)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ---- Seed sample data ----
-- Insert sample endpoints into realtime tables
INSERT IGNORE INTO ps_endpoints (id, transport, aors, auth, context, disallow, allow, direct_media, dtmf_mode, force_rport, rtp_symmetric, rewrite_contact, callerid, mailboxes, call_group, pickup_group)
VALUES
    ('1001', 'transport-udp', '1001', '1001', 'from-internal', 'all', 'opus,g722,ulaw,alaw', 'no', 'rfc4733', 'yes', 'yes', 'yes', '"Reception" <1001>', '1001@default', '1', '1'),
    ('1002', 'transport-udp', '1002', '1002', 'from-internal', 'all', 'opus,g722,ulaw,alaw', 'no', 'rfc4733', 'yes', 'yes', 'yes', '"Sales" <1002>', '1002@default', '1', '1');

INSERT IGNORE INTO ps_auths (id, auth_type, username, password, realm)
VALUES
    ('1001', 'userpass', '1001', 'changeme', 'YOUR_DOMAIN'),
    ('1002', 'userpass', '1002', 'changeme', 'YOUR_DOMAIN');

INSERT IGNORE INTO ps_aors (id, max_contacts, remove_existing, qualify_frequency, qualify_timeout, default_expiration)
VALUES
    ('1001', 3, 'yes', 60, 5.0, 300),
    ('1002', 3, 'yes', 60, 5.0, 300);

-- Insert sample voicemail users
INSERT IGNORE INTO voicemail_users (context, mailbox, password, fullname, email)
VALUES
    ('default', '1001', '1234', 'Reception', 'reception@example.com'),
    ('default', '1002', '1234', 'Sales', 'sales@example.com');
