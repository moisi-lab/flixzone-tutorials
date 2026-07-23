#!/usr/bin/env python3
"""
ViciPhone Event Receiver
FastAPI service that collects softphone events from deployed agents.
Runs on port 8090.

Events received:
    - /event/registration  -- SIP registration state changes
    - /event/call          -- Call start/end events
    - /event/watchdog      -- Watchdog restart events

Usage:
    pip install fastapi uvicorn
    python3 viciphone_events.py
    # Or with uvicorn directly:
    uvicorn viciphone_events:app --host 0.0.0.0 --port 8090
"""

import json
import sqlite3
import logging
from datetime import datetime, timedelta
from pathlib import Path
from contextlib import contextmanager

from fastapi import FastAPI, Request
from fastapi.responses import HTMLResponse, JSONResponse

# ============================================================
# CONFIGURATION
# ============================================================
DB_PATH = "/opt/viciphone-events/events.db"
LOG_PATH = "/opt/viciphone-events/events.log"
MAX_EVENTS_AGE_DAYS = 30

# ============================================================
# SETUP
# ============================================================
logging.basicConfig(
    filename=LOG_PATH,
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] %(message)s",
)
logger = logging.getLogger("viciphone-events")

app = FastAPI(title="ViciPhone Event Receiver", version="1.0")


def init_db():
    """Create the events database and tables if they don't exist."""
    Path(DB_PATH).parent.mkdir(parents=True, exist_ok=True)
    with sqlite3.connect(DB_PATH) as conn:
        conn.execute("""
            CREATE TABLE IF NOT EXISTS events (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                timestamp TEXT NOT NULL,
                hostname TEXT,
                event_type TEXT NOT NULL,
                process TEXT,
                detail TEXT,
                source_ip TEXT,
                raw_data TEXT
            )
        """)
        conn.execute("""
            CREATE INDEX IF NOT EXISTS idx_events_timestamp
            ON events(timestamp DESC)
        """)
        conn.execute("""
            CREATE INDEX IF NOT EXISTS idx_events_hostname
            ON events(hostname, timestamp DESC)
        """)
    logger.info("Database initialized: %s", DB_PATH)


@contextmanager
def get_db():
    conn = sqlite3.connect(DB_PATH)
    conn.row_factory = sqlite3.Row
    try:
        yield conn
        conn.commit()
    finally:
        conn.close()


# ============================================================
# EVENT ENDPOINTS
# ============================================================

@app.post("/event/registration")
async def event_registration(request: Request):
    """Receive SIP registration state change events."""
    body = await request.json()
    source_ip = request.client.host

    with get_db() as db:
        db.execute(
            "INSERT INTO events (timestamp, hostname, event_type, process, detail, source_ip, raw_data) "
            "VALUES (?, ?, ?, ?, ?, ?, ?)",
            (
                body.get("timestamp", datetime.utcnow().isoformat()),
                body.get("hostname", "unknown"),
                "registration",
                body.get("process", ""),
                body.get("detail", body.get("state", "")),
                source_ip,
                json.dumps(body),
            ),
        )

    logger.info(
        "Registration event from %s (%s): %s",
        body.get("hostname"),
        source_ip,
        body.get("detail", body.get("state", "")),
    )
    return {"status": "ok"}


@app.post("/event/call")
async def event_call(request: Request):
    """Receive call state change events."""
    body = await request.json()
    source_ip = request.client.host

    with get_db() as db:
        db.execute(
            "INSERT INTO events (timestamp, hostname, event_type, process, detail, source_ip, raw_data) "
            "VALUES (?, ?, ?, ?, ?, ?, ?)",
            (
                body.get("timestamp", datetime.utcnow().isoformat()),
                body.get("hostname", "unknown"),
                "call",
                body.get("process", ""),
                body.get("detail", body.get("state", "")),
                source_ip,
                json.dumps(body),
            ),
        )

    logger.info(
        "Call event from %s (%s): %s",
        body.get("hostname"),
        source_ip,
        body.get("detail", body.get("state", "")),
    )
    return {"status": "ok"}


@app.post("/event/watchdog")
async def event_watchdog(request: Request):
    """Receive watchdog events (restart, failure, etc.)."""
    body = await request.json()
    source_ip = request.client.host

    with get_db() as db:
        db.execute(
            "INSERT INTO events (timestamp, hostname, event_type, process, detail, source_ip, raw_data) "
            "VALUES (?, ?, ?, ?, ?, ?, ?)",
            (
                body.get("timestamp", datetime.utcnow().isoformat()),
                body.get("hostname", "unknown"),
                "watchdog",
                body.get("process", ""),
                body.get("detail", body.get("event", "")),
                source_ip,
                json.dumps(body),
            ),
        )

    level = logging.WARNING if "fail" in body.get("event", "").lower() else logging.INFO
    logger.log(
        level,
        "Watchdog event from %s (%s): %s - %s",
        body.get("hostname"),
        source_ip,
        body.get("event"),
        body.get("detail"),
    )
    return {"status": "ok"}


# ============================================================
# MONITORING / STATUS ENDPOINTS
# ============================================================

@app.get("/status")
async def status():
    """Return overall system status."""
    with get_db() as db:
        # Total events in last 24 hours
        cutoff = (datetime.utcnow() - timedelta(hours=24)).isoformat()
        row = db.execute(
            "SELECT COUNT(*) as cnt FROM events WHERE timestamp > ?", (cutoff,)
        ).fetchone()
        events_24h = row["cnt"]

        # Unique hosts seen in last 24 hours
        row = db.execute(
            "SELECT COUNT(DISTINCT hostname) as cnt FROM events WHERE timestamp > ?",
            (cutoff,),
        ).fetchone()
        hosts_24h = row["cnt"]

        # Watchdog restarts in last 24 hours
        row = db.execute(
            "SELECT COUNT(*) as cnt FROM events "
            "WHERE event_type = 'watchdog' AND detail LIKE '%restart%' AND timestamp > ?",
            (cutoff,),
        ).fetchone()
        restarts_24h = row["cnt"]

    return {
        "service": "ViciPhone Event Receiver",
        "status": "healthy",
        "events_last_24h": events_24h,
        "hosts_last_24h": hosts_24h,
        "watchdog_restarts_24h": restarts_24h,
    }


@app.get("/events/recent")
async def recent_events(limit: int = 50, event_type: str = None):
    """Return recent events, optionally filtered by type."""
    with get_db() as db:
        if event_type:
            rows = db.execute(
                "SELECT * FROM events WHERE event_type = ? ORDER BY timestamp DESC LIMIT ?",
                (event_type, limit),
            ).fetchall()
        else:
            rows = db.execute(
                "SELECT * FROM events ORDER BY timestamp DESC LIMIT ?", (limit,)
            ).fetchall()

    return [dict(row) for row in rows]


@app.get("/events/host/{hostname}")
async def host_events(hostname: str, limit: int = 50):
    """Return recent events for a specific host."""
    with get_db() as db:
        rows = db.execute(
            "SELECT * FROM events WHERE hostname = ? ORDER BY timestamp DESC LIMIT ?",
            (hostname, limit),
        ).fetchall()

    return [dict(row) for row in rows]


@app.get("/hosts")
async def list_hosts():
    """Return all known hosts with their last event."""
    with get_db() as db:
        rows = db.execute("""
            SELECT hostname, event_type, detail, timestamp, source_ip
            FROM events
            WHERE id IN (
                SELECT MAX(id) FROM events GROUP BY hostname
            )
            ORDER BY hostname
        """).fetchall()

    return [dict(row) for row in rows]


@app.get("/dashboard", response_class=HTMLResponse)
async def dashboard():
    """Simple HTML dashboard showing softphone fleet status."""
    with get_db() as db:
        cutoff = (datetime.utcnow() - timedelta(hours=1)).isoformat()

        # Get latest status per host
        hosts = db.execute("""
            SELECT hostname, event_type, detail, timestamp, source_ip
            FROM events
            WHERE id IN (
                SELECT MAX(id) FROM events GROUP BY hostname
            )
            ORDER BY hostname
        """).fetchall()

        # Get watchdog alerts
        alerts = db.execute(
            "SELECT * FROM events WHERE event_type = 'watchdog' "
            "AND timestamp > ? ORDER BY timestamp DESC LIMIT 20",
            (cutoff,),
        ).fetchall()

    host_rows = ""
    for h in hosts:
        status_color = "green" if "registered" in (h["detail"] or "").lower() else "orange"
        if "fail" in (h["detail"] or "").lower() or "error" in (h["detail"] or "").lower():
            status_color = "red"

        host_rows += f"""
        <tr>
            <td>{h['hostname']}</td>
            <td>{h['source_ip']}</td>
            <td>{h['event_type']}</td>
            <td style="color: {status_color}; font-weight: bold;">{h['detail']}</td>
            <td>{h['timestamp']}</td>
        </tr>"""

    alert_rows = ""
    for a in alerts:
        alert_rows += f"""
        <tr>
            <td>{a['hostname']}</td>
            <td>{a['detail']}</td>
            <td>{a['timestamp']}</td>
        </tr>"""

    return f"""
    <!DOCTYPE html>
    <html>
    <head>
        <title>ViciPhone Fleet Status</title>
        <meta http-equiv="refresh" content="30">
        <style>
            body {{ font-family: -apple-system, sans-serif; margin: 20px; background: #1a1a2e; color: #eee; }}
            h1, h2 {{ color: #e94560; }}
            table {{ border-collapse: collapse; width: 100%; margin: 10px 0; }}
            th, td {{ border: 1px solid #333; padding: 8px 12px; text-align: left; }}
            th {{ background: #16213e; color: #e94560; }}
            tr:nth-child(even) {{ background: #16213e; }}
            tr:hover {{ background: #0f3460; }}
        </style>
    </head>
    <body>
        <h1>ViciPhone Fleet Status</h1>
        <p>Auto-refreshes every 30 seconds.</p>

        <h2>Hosts ({len(hosts)})</h2>
        <table>
            <tr><th>Hostname</th><th>IP</th><th>Last Event</th><th>Status</th><th>Timestamp</th></tr>
            {host_rows}
        </table>

        <h2>Recent Watchdog Alerts</h2>
        <table>
            <tr><th>Hostname</th><th>Detail</th><th>Timestamp</th></tr>
            {alert_rows if alert_rows else '<tr><td colspan="3">No alerts in the last hour</td></tr>'}
        </table>
    </body>
    </html>
    """


# ============================================================
# MAINTENANCE
# ============================================================

@app.on_event("startup")
async def startup():
    init_db()
    logger.info("ViciPhone Event Receiver started on port 8090")


@app.post("/maintenance/purge")
async def purge_old_events(days: int = 30):
    """Remove events older than N days."""
    cutoff = (datetime.utcnow() - timedelta(days=days)).isoformat()
    with get_db() as db:
        result = db.execute("DELETE FROM events WHERE timestamp < ?", (cutoff,))
        deleted = result.rowcount
    logger.info("Purged %d events older than %d days", deleted, days)
    return {"deleted": deleted, "cutoff": cutoff}


# ============================================================
# ENTRYPOINT
# ============================================================
if __name__ == "__main__":
    import uvicorn
    uvicorn.run(app, host="0.0.0.0", port=8090)
