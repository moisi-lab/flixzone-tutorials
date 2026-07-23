-- Run as PostgreSQL superuser
CREATE DATABASE freeswitch_cdr;
CREATE USER freeswitch WITH PASSWORD 'YOUR_DB_PASSWORD';
GRANT ALL PRIVILEGES ON DATABASE freeswitch_cdr TO freeswitch;

\c freeswitch_cdr

CREATE TABLE cdr (
    id              SERIAL PRIMARY KEY,
    caller_id_name  VARCHAR(128),
    caller_id_number VARCHAR(64),
    destination_number VARCHAR(64),
    context         VARCHAR(64),
    start_stamp     TIMESTAMP,
    answer_stamp    TIMESTAMP,
    end_stamp       TIMESTAMP,
    duration        INTEGER,
    billsec         INTEGER,
    hangup_cause    VARCHAR(64),
    uuid            VARCHAR(64) UNIQUE,
    accountcode     VARCHAR(32),
    read_codec      VARCHAR(32),
    write_codec     VARCHAR(32),
    sip_hangup_disposition VARCHAR(32),
    network_addr    VARCHAR(64),
    created_at      TIMESTAMP DEFAULT NOW()
);

-- Index for common queries
CREATE INDEX idx_cdr_start_stamp ON cdr (start_stamp);
CREATE INDEX idx_cdr_caller ON cdr (caller_id_number);
CREATE INDEX idx_cdr_destination ON cdr (destination_number);
CREATE INDEX idx_cdr_accountcode ON cdr (accountcode);

GRANT ALL ON cdr TO freeswitch;
GRANT USAGE, SELECT ON SEQUENCE cdr_id_seq TO freeswitch;
