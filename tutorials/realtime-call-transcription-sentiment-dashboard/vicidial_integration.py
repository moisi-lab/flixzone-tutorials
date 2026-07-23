#!/usr/bin/env python3
"""
vicidial_integration.py — Enrich call transcripts with ViciDial metadata.

Queries ViciDial's MySQL database to get agent names, campaigns,
inbound groups, and phone numbers for active calls.

Also provides historical storage for completed transcripts.
"""

import time
import json
import logging
import asyncio
from typing import Optional, Dict
from dataclasses import dataclass

import aiomysql

logger = logging.getLogger(__name__)


@dataclass
class ViciDialConfig:
    """ViciDial database connection settings."""
    host: str = "127.0.0.1"
    port: int = 3306
    user: str = "cron"
    password: str = "YOUR_DB_PASSWORD"
    database: str = "asterisk"
    # Use a read replica if available (like report_cron on Replica)
    read_replica_host: str = ""
    read_replica_port: int = 3306


class ViciDialIntegration:
    """
    Query ViciDial database to enrich call transcripts.

    Provides agent names, campaign info, call metadata,
    and recording file paths.
    """

    def __init__(self, config: ViciDialConfig):
        self.config = config
        self.pool: Optional[aiomysql.Pool] = None
        self._cache: Dict[str, dict] = {}  # uniqueid -> metadata
        self._cache_ttl = 300  # 5 minutes

    async def connect(self):
        """Create connection pool."""
        self.pool = await aiomysql.create_pool(
            host=self.config.read_replica_host or self.config.host,
            port=self.config.read_replica_port or self.config.port,
            user=self.config.user,
            password=self.config.password,
            db=self.config.database,
            maxsize=5,
            minsize=1,
            autocommit=True,
            connect_timeout=5,
        )
        logger.info(f"Connected to ViciDial database at {self.config.host}")

    async def close(self):
        """Close connection pool."""
        if self.pool:
            self.pool.close()
            await self.pool.wait_closed()

    async def get_call_metadata(self, uniqueid: str) -> Optional[dict]:
        """
        Get metadata for a call by its Asterisk uniqueid.

        Checks both inbound (vicidial_closer_log) and outbound
        (vicidial_log) call tables.

        Returns dict with: agent, full_name, campaign, phone_number,
                          ingroup, status, recording_path
        """
        # Check cache first
        cached = self._cache.get(uniqueid)
        if cached and time.time() - cached.get("_cached_at", 0) < self._cache_ttl:
            return cached

        if not self.pool:
            return None

        metadata = None

        async with self.pool.acquire() as conn:
            async with conn.cursor(aiomysql.DictCursor) as cur:
                # Try inbound call log first
                await cur.execute(
                    """
                    SELECT
                        cl.user,
                        cl.phone_number,
                        cl.campaign_id,
                        cl.call_date,
                        cl.status,
                        cl.length_in_sec,
                        cl.queue_seconds,
                        cl.uniqueid,
                        cl.closecallid,
                        cl.group_id AS ingroup,
                        cl.term_reason,
                        vu.full_name
                    FROM vicidial_closer_log cl
                    LEFT JOIN vicidial_users vu ON cl.user = vu.user
                    WHERE cl.uniqueid = %s
                    ORDER BY cl.closecallid DESC
                    LIMIT 1
                    """,
                    (uniqueid,),
                )
                row = await cur.fetchone()

                if row:
                    metadata = {
                        "source": "inbound",
                        "agent": row["user"] or "unknown",
                        "full_name": row["full_name"] or row["user"] or "Unknown Agent",
                        "phone_number": row["phone_number"] or "",
                        "campaign": row["campaign_id"] or "",
                        "ingroup": row["ingroup"] or "",
                        "call_date": str(row["call_date"]) if row["call_date"] else "",
                        "status": row["status"] or "",
                        "duration": row["length_in_sec"] or 0,
                        "queue_seconds": row["queue_seconds"] or 0,
                        "term_reason": row["term_reason"] or "",
                    }
                else:
                    # Try outbound call log
                    await cur.execute(
                        """
                        SELECT
                            vl.user,
                            vl.phone_number,
                            vl.campaign_id,
                            vl.call_date,
                            vl.status,
                            vl.length_in_sec,
                            vl.uniqueid,
                            vl.term_reason,
                            vu.full_name
                        FROM vicidial_log vl
                        LEFT JOIN vicidial_users vu ON vl.user = vu.user
                        WHERE vl.uniqueid = %s
                        ORDER BY vl.call_date DESC
                        LIMIT 1
                        """,
                        (uniqueid,),
                    )
                    row = await cur.fetchone()

                    if row:
                        metadata = {
                            "source": "outbound",
                            "agent": row["user"] or "unknown",
                            "full_name": row["full_name"] or row["user"] or "Unknown Agent",
                            "phone_number": row["phone_number"] or "",
                            "campaign": row["campaign_id"] or "",
                            "ingroup": "",
                            "call_date": str(row["call_date"]) if row["call_date"] else "",
                            "status": row["status"] or "",
                            "duration": row["length_in_sec"] or 0,
                            "term_reason": row["term_reason"] or "",
                        }

        if metadata:
            metadata["_cached_at"] = time.time()
            self._cache[uniqueid] = metadata

        return metadata

    async def get_live_agents(self) -> list:
        """
        Get all currently logged-in agents and their states.

        Returns list of dicts with: user, full_name, status, campaign_id,
                                   calls_today, channel
        """
        if not self.pool:
            return []

        async with self.pool.acquire() as conn:
            async with conn.cursor(aiomysql.DictCursor) as cur:
                await cur.execute(
                    """
                    SELECT
                        la.user,
                        la.status,
                        la.campaign_id,
                        la.calls_today,
                        la.channel,
                        la.uniqueid,
                        la.callerid,
                        vu.full_name
                    FROM vicidial_live_agents la
                    LEFT JOIN vicidial_users vu ON la.user = vu.user
                    WHERE la.status IN ('INCALL', 'QUEUE', 'READY', 'PAUSED')
                    ORDER BY la.status, la.user
                    """
                )
                rows = await cur.fetchall()
                return [dict(row) for row in rows]

    async def get_recording_path(self, uniqueid: str) -> Optional[str]:
        """Get the recording file path for a call."""
        if not self.pool:
            return None

        async with self.pool.acquire() as conn:
            async with conn.cursor(aiomysql.DictCursor) as cur:
                await cur.execute(
                    """
                    SELECT filename, location
                    FROM recording_log
                    WHERE vicidial_id = %s
                    ORDER BY recording_id DESC
                    LIMIT 1
                    """,
                    (uniqueid,),
                )
                row = await cur.fetchone()
                if row:
                    return row.get("location") or row.get("filename")
        return None


class TranscriptStorage:
    """
    Store completed call transcripts with sentiment data.

    Uses SQLite for simplicity. Switch to PostgreSQL for production
    with high volume.
    """

    def __init__(self, db_path: str = "/opt/call-monitor/data/transcripts.db"):
        self.db_path = db_path
        self.conn = None

    async def initialize(self):
        """Create database and tables."""
        import aiosqlite

        self.conn = await aiosqlite.connect(self.db_path)
        await self.conn.execute("PRAGMA journal_mode=WAL")
        await self.conn.execute("PRAGMA synchronous=NORMAL")

        await self.conn.executescript("""
            CREATE TABLE IF NOT EXISTS call_transcripts (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                call_id TEXT NOT NULL,
                agent TEXT,
                agent_name TEXT,
                caller TEXT,
                campaign TEXT,
                ingroup TEXT,
                start_time REAL,
                end_time REAL,
                duration REAL,
                avg_sentiment REAL,
                min_sentiment REAL,
                max_sentiment REAL,
                total_segments INTEGER,
                positive_segments INTEGER,
                negative_segments INTEGER,
                neutral_segments INTEGER,
                keywords_detected TEXT,
                alerts_count INTEGER DEFAULT 0,
                created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
            );

            CREATE TABLE IF NOT EXISTS transcript_segments (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                call_id TEXT NOT NULL,
                speaker TEXT,
                text TEXT NOT NULL,
                start_time REAL,
                end_time REAL,
                sentiment_score REAL,
                sentiment_label TEXT,
                keywords TEXT,
                timestamp REAL
            );

            CREATE INDEX IF NOT EXISTS idx_transcripts_call_id
                ON call_transcripts(call_id);
            CREATE INDEX IF NOT EXISTS idx_transcripts_agent
                ON call_transcripts(agent);
            CREATE INDEX IF NOT EXISTS idx_transcripts_start_time
                ON call_transcripts(start_time);
            CREATE INDEX IF NOT EXISTS idx_segments_call_id
                ON transcript_segments(call_id);
        """)
        await self.conn.commit()
        logger.info(f"Transcript storage initialized: {self.db_path}")

    async def save_call(
        self,
        call_id: str,
        segments: list,
        metadata: Optional[dict] = None,
    ):
        """Save a completed call's transcript and sentiment data."""
        if not self.conn:
            return

        meta = metadata or {}
        scores = [s.get("sentiment_score", 0) for s in segments]
        labels = [s.get("sentiment_label", "neutral") for s in segments]
        all_keywords = []
        for s in segments:
            all_keywords.extend(s.get("keywords_detected", []))

        await self.conn.execute(
            """
            INSERT INTO call_transcripts (
                call_id, agent, agent_name, caller, campaign, ingroup,
                start_time, end_time, duration,
                avg_sentiment, min_sentiment, max_sentiment,
                total_segments, positive_segments, negative_segments,
                neutral_segments, keywords_detected
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            """,
            (
                call_id,
                meta.get("agent", ""),
                meta.get("full_name", ""),
                meta.get("phone_number", ""),
                meta.get("campaign", ""),
                meta.get("ingroup", ""),
                segments[0].get("timestamp", 0) if segments else 0,
                segments[-1].get("timestamp", 0) if segments else 0,
                meta.get("duration", 0),
                sum(scores) / len(scores) if scores else 0,
                min(scores) if scores else 0,
                max(scores) if scores else 0,
                len(segments),
                labels.count("positive"),
                labels.count("negative"),
                labels.count("neutral"),
                json.dumps(list(set(all_keywords))),
            ),
        )

        # Save individual segments
        for seg in segments:
            await self.conn.execute(
                """
                INSERT INTO transcript_segments (
                    call_id, speaker, text, start_time, end_time,
                    sentiment_score, sentiment_label, keywords, timestamp
                ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
                """,
                (
                    call_id,
                    seg.get("speaker", "unknown"),
                    seg.get("text", ""),
                    seg.get("start_time", 0),
                    seg.get("end_time", 0),
                    seg.get("sentiment_score", 0),
                    seg.get("sentiment_label", "neutral"),
                    json.dumps(seg.get("keywords_detected", [])),
                    seg.get("timestamp", 0),
                ),
            )

        await self.conn.commit()
        logger.info(f"Saved transcript for call {call_id}: {len(segments)} segments")

    async def get_agent_stats(self, agent: str, days: int = 7) -> dict:
        """Get aggregate stats for an agent over the last N days."""
        if not self.conn:
            return {}

        cutoff = time.time() - (days * 86400)

        async with self.conn.execute(
            """
            SELECT
                COUNT(*) as total_calls,
                AVG(avg_sentiment) as avg_sentiment,
                SUM(alerts_count) as total_alerts,
                AVG(duration) as avg_duration,
                SUM(positive_segments) as total_positive,
                SUM(negative_segments) as total_negative,
                SUM(total_segments) as total_segments
            FROM call_transcripts
            WHERE agent = ? AND start_time > ?
            """,
            (agent, cutoff),
        ) as cursor:
            row = await cursor.fetchone()
            if row:
                return {
                    "agent": agent,
                    "period_days": days,
                    "total_calls": row[0] or 0,
                    "avg_sentiment": round(row[1] or 0, 3),
                    "total_alerts": row[2] or 0,
                    "avg_duration": round(row[3] or 0, 1),
                    "total_positive": row[4] or 0,
                    "total_negative": row[5] or 0,
                    "total_segments": row[6] or 0,
                }
        return {}

    async def close(self):
        if self.conn:
            await self.conn.close()

async def get_recording_url(
    uniqueid: str,
    server_ip: str = "YOUR_SERVER_IP",
    recordings_base: str = "/var/spool/asterisk/monitorDONE",
) -> Optional[str]:
    """
    Build a URL to replay a call recording.

    ViciDial stores recordings in date-based subdirectories:
    /var/spool/asterisk/monitorDONE/YYYYMMDD/filename.wav

    The web server at /recordings/ maps to this path.
    """
    from datetime import datetime

    # Extract date from uniqueid (format: epoch.sequence)
    try:
        epoch = float(uniqueid.split(".")[0])
        date_str = datetime.fromtimestamp(epoch).strftime("%Y%m%d")
    except (ValueError, IndexError):
        date_str = datetime.now().strftime("%Y%m%d")

    # The recording filename typically matches the uniqueid
    # or is stored in ViciDial's recording_log table
    return f"http://{server_ip}/recordings/{date_str}/{uniqueid}.wav"
