# schema.py -- Database initialization

import sqlite3
import os

DB_PATH = "/opt/job-scraper/data/jobs.db"

SCHEMA = """
CREATE TABLE IF NOT EXISTS jobs (
    id              INTEGER PRIMARY KEY AUTOINCREMENT,
    source          TEXT NOT NULL,           -- 'remoteok', 'wwr', 'linkedin', 'jobicy', 'himalayas'
    external_id     TEXT NOT NULL,           -- source-specific unique ID
    title           TEXT NOT NULL,
    company         TEXT,
    location        TEXT,
    url             TEXT NOT NULL,
    description     TEXT,                    -- full job description text
    tags            TEXT,                    -- comma-separated skill tags
    salary_min      INTEGER,
    salary_max      INTEGER,
    salary_currency TEXT DEFAULT 'USD',
    posted_date     TEXT,                    -- ISO 8601 date from the source
    scraped_at      TEXT NOT NULL DEFAULT (datetime('now')),
    ai_score        REAL,                    -- 0.0 to 10.0, NULL until scored
    ai_reasoning    TEXT,                    -- Claude's explanation
    scored_at       TEXT,
    emailed         INTEGER DEFAULT 0,       -- 1 once included in a digest
    emailed_at      TEXT,

    UNIQUE(source, external_id)              -- deduplication constraint
);

CREATE INDEX IF NOT EXISTS idx_jobs_source ON jobs(source);
CREATE INDEX IF NOT EXISTS idx_jobs_scraped ON jobs(scraped_at);
CREATE INDEX IF NOT EXISTS idx_jobs_score ON jobs(ai_score);
CREATE INDEX IF NOT EXISTS idx_jobs_emailed ON jobs(emailed);

CREATE TABLE IF NOT EXISTS scrape_runs (
    id              INTEGER PRIMARY KEY AUTOINCREMENT,
    started_at      TEXT NOT NULL DEFAULT (datetime('now')),
    finished_at     TEXT,
    source          TEXT NOT NULL,
    jobs_found      INTEGER DEFAULT 0,
    jobs_new        INTEGER DEFAULT 0,
    jobs_duplicate  INTEGER DEFAULT 0,
    error           TEXT,
    duration_secs   REAL
);

CREATE TABLE IF NOT EXISTS email_sends (
    id              INTEGER PRIMARY KEY AUTOINCREMENT,
    sent_at         TEXT NOT NULL DEFAULT (datetime('now')),
    recipient       TEXT NOT NULL,
    jobs_included   INTEGER DEFAULT 0,
    resend_id       TEXT,                    -- Resend API message ID
    status          TEXT DEFAULT 'sent'      -- 'sent', 'failed', 'bounced'
);
"""

def init_db():
    os.makedirs(os.path.dirname(DB_PATH), exist_ok=True)
    conn = sqlite3.connect(DB_PATH)
    conn.executescript(SCHEMA)
    conn.commit()
    conn.close()
    print(f"Database initialized at {DB_PATH}")

if __name__ == "__main__":
    init_db()
