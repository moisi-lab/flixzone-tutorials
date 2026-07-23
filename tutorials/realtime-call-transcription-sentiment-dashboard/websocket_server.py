#!/usr/bin/env python3
"""
websocket_server.py — FastAPI WebSocket server for the call monitoring dashboard.

Provides:
  - WebSocket endpoint for real-time call data streaming
  - REST endpoints for active calls, history, and alerts
  - Token-based authentication
  - Graceful client connect/disconnect handling
  - Static file serving for the dashboard HTML
"""

import os
import json
import time
import asyncio
import logging
from typing import Dict, Set, Optional, List
from contextlib import asynccontextmanager

import redis.asyncio as aioredis
from fastapi import FastAPI, WebSocket, WebSocketDisconnect, Query, HTTPException
from fastapi.responses import HTMLResponse, FileResponse
from fastapi.staticfiles import StaticFiles
from fastapi.middleware.cors import CORSMiddleware
import uvicorn

logger = logging.getLogger(__name__)

# Configuration
AUTH_TOKEN = os.getenv("AUTH_TOKEN", "your-secret-token-change-me")
REDIS_URL = os.getenv("REDIS_URL", "redis://127.0.0.1:6379/0")
SERVER_HOST = os.getenv("SERVER_HOST", "0.0.0.0")
SERVER_PORT = int(os.getenv("SERVER_PORT", "8095"))
STATIC_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "static")


class ConnectionManager:
    """
    Manages WebSocket connections and message routing.

    Clients can subscribe to:
      - All calls ("all")
      - A specific call ID
      - Alerts only ("alerts")
    """

    def __init__(self):
        # Map of subscription_key -> set of WebSocket connections
        self.subscriptions: Dict[str, Set[WebSocket]] = {}
        # Map of WebSocket -> set of subscribed keys
        self.client_subs: Dict[WebSocket, Set[str]] = {}
        # Connection metadata
        self.client_info: Dict[WebSocket, dict] = {}

    async def connect(self, websocket: WebSocket, subscribe_to: str = "all"):
        """Accept a WebSocket connection and register subscription."""
        await websocket.accept()

        if subscribe_to not in self.subscriptions:
            self.subscriptions[subscribe_to] = set()

        self.subscriptions[subscribe_to].add(websocket)

        if websocket not in self.client_subs:
            self.client_subs[websocket] = set()
        self.client_subs[websocket].add(subscribe_to)

        self.client_info[websocket] = {
            "connected_at": time.time(),
            "subscribe_to": subscribe_to,
            "messages_sent": 0,
        }

        logger.info(
            f"Client connected (sub={subscribe_to}), "
            f"total clients: {self.total_clients}"
        )

    async def disconnect(self, websocket: WebSocket):
        """Remove a WebSocket connection from all subscriptions."""
        subs = self.client_subs.pop(websocket, set())
        for sub_key in subs:
            if sub_key in self.subscriptions:
                self.subscriptions[sub_key].discard(websocket)
                if not self.subscriptions[sub_key]:
                    del self.subscriptions[sub_key]

        self.client_info.pop(websocket, None)
        logger.info(f"Client disconnected, total clients: {self.total_clients}")

    async def broadcast(self, subscription_key: str, message: dict):
        """Send a message to all clients subscribed to a key."""
        clients = self.subscriptions.get(subscription_key, set()).copy()
        if not clients:
            return

        data = json.dumps(message)
        disconnected = []

        for websocket in clients:
            try:
                await websocket.send_text(data)
                info = self.client_info.get(websocket, {})
                info["messages_sent"] = info.get("messages_sent", 0) + 1
            except Exception:
                disconnected.append(websocket)

        # Clean up disconnected clients
        for ws in disconnected:
            await self.disconnect(ws)

    async def broadcast_to_all(self, message: dict):
        """Send a message to ALL connected clients regardless of subscription."""
        all_clients = set()
        for clients in self.subscriptions.values():
            all_clients.update(clients)

        data = json.dumps(message)
        disconnected = []

        for websocket in all_clients:
            try:
                await websocket.send_text(data)
            except Exception:
                disconnected.append(websocket)

        for ws in disconnected:
            await self.disconnect(ws)

    @property
    def total_clients(self) -> int:
        """Total number of connected clients."""
        return len(self.client_info)

    def get_stats(self) -> dict:
        """Get connection statistics."""
        return {
            "total_clients": self.total_clients,
            "subscriptions": {
                k: len(v) for k, v in self.subscriptions.items()
            },
        }


# Global connection manager
manager = ConnectionManager()


async def redis_listener():
    """
    Background task that subscribes to Redis channels and
    forwards messages to WebSocket clients.
    """
    redis = aioredis.from_url(REDIS_URL)
    pubsub = redis.pubsub()

    await pubsub.psubscribe(
        "calls:sentiment:*",
        "calls:events",
        "calls:alerts",
    )

    logger.info("Redis listener started")

    async for message in pubsub.listen():
        msg_type = message.get("type", "")
        if msg_type not in ("message", "pmessage"):
            continue

        channel = message.get("channel", b"")
        if isinstance(channel, bytes):
            channel = channel.decode()

        try:
            data = json.loads(message["data"])
        except (json.JSONDecodeError, TypeError):
            continue

        # Route message to appropriate WebSocket clients
        if channel == "calls:events":
            # Call events go to all subscribers
            await manager.broadcast_to_all(data)

        elif channel == "calls:alerts":
            # Alerts go to "all" and "alerts" subscribers
            await manager.broadcast("all", data)
            await manager.broadcast("alerts", data)

        elif channel.startswith("calls:sentiment:"):
            call_id = channel.split(":")[-1]
            if call_id == "all":
                # Global sentiment feed goes to "all" subscribers
                await manager.broadcast("all", data)
            else:
                # Call-specific sentiment goes to call subscribers
                await manager.broadcast(call_id, data)
                # Also send to "all" subscribers
                await manager.broadcast("all", data)


@asynccontextmanager
async def lifespan(app: FastAPI):
    """Start background tasks on app startup."""
    task = asyncio.create_task(redis_listener())
    logger.info("WebSocket server started")
    yield
    task.cancel()
    try:
        await task
    except asyncio.CancelledError:
        pass


# Create FastAPI app
app = FastAPI(
    title="Call Monitor Dashboard",
    version="1.0.0",
    lifespan=lifespan,
)

# CORS middleware
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)


def verify_token(token: str) -> bool:
    """Verify authentication token."""
    return token == AUTH_TOKEN


# --- WebSocket Endpoints ---

@app.websocket("/ws/calls")
async def ws_all_calls(
    websocket: WebSocket,
    token: str = Query(default=""),
):
    """
    WebSocket endpoint for all calls.

    Connect: ws://host:port/ws/calls?token=YOUR_TOKEN
    Receives: All sentiment results and call events
    """
    if not verify_token(token):
        await websocket.close(code=4001, reason="Invalid token")
        return

    await manager.connect(websocket, subscribe_to="all")
    try:
        while True:
            # Keep connection alive, handle client messages
            data = await websocket.receive_text()
            try:
                msg = json.loads(data)
                # Handle client commands (e.g., subscribe to specific call)
                if msg.get("action") == "subscribe":
                    call_id = msg.get("call_id")
                    if call_id:
                        if "all" not in manager.subscriptions:
                            manager.subscriptions["all"] = set()
                        if call_id not in manager.subscriptions:
                            manager.subscriptions[call_id] = set()
                        manager.subscriptions[call_id].add(websocket)
                        manager.client_subs[websocket].add(call_id)
                elif msg.get("action") == "ping":
                    await websocket.send_text(json.dumps({"type": "pong"}))
            except json.JSONDecodeError:
                pass
    except WebSocketDisconnect:
        await manager.disconnect(websocket)


@app.websocket("/ws/calls/{call_id}")
async def ws_single_call(
    websocket: WebSocket,
    call_id: str,
    token: str = Query(default=""),
):
    """
    WebSocket endpoint for a specific call.

    Connect: ws://host:port/ws/calls/CALL_ID?token=YOUR_TOKEN
    Receives: Sentiment results for the specified call only
    """
    if not verify_token(token):
        await websocket.close(code=4001, reason="Invalid token")
        return

    await manager.connect(websocket, subscribe_to=call_id)
    try:
        while True:
            data = await websocket.receive_text()
            if data == "ping":
                await websocket.send_text(json.dumps({"type": "pong"}))
    except WebSocketDisconnect:
        await manager.disconnect(websocket)


@app.websocket("/ws/alerts")
async def ws_alerts(
    websocket: WebSocket,
    token: str = Query(default=""),
):
    """
    WebSocket endpoint for alerts only.

    Connect: ws://host:port/ws/alerts?token=YOUR_TOKEN
    Receives: Only alert notifications
    """
    if not verify_token(token):
        await websocket.close(code=4001, reason="Invalid token")
        return

    await manager.connect(websocket, subscribe_to="alerts")
    try:
        while True:
            await websocket.receive_text()
    except WebSocketDisconnect:
        await manager.disconnect(websocket)


# --- REST Endpoints ---

@app.get("/api/calls")
async def get_active_calls(token: str = Query(default="")):
    """Get list of active calls with metadata."""
    if not verify_token(token):
        raise HTTPException(status_code=401, detail="Invalid token")

    redis = aioredis.from_url(REDIS_URL)
    calls_raw = await redis.hgetall("calls:active")
    await redis.close()

    calls = []
    for call_id, data in calls_raw.items():
        try:
            call_data = json.loads(data)
            call_data["duration"] = time.time() - call_data.get("start_time", time.time())
            calls.append(call_data)
        except json.JSONDecodeError:
            continue

    return {"calls": calls, "count": len(calls)}


@app.get("/api/calls/{call_id}/history")
async def get_call_history(
    call_id: str,
    count: int = Query(default=100, le=500),
    token: str = Query(default=""),
):
    """Get transcript/sentiment history for a call."""
    if not verify_token(token):
        raise HTTPException(status_code=401, detail="Invalid token")

    redis = aioredis.from_url(REDIS_URL)
    entries = await redis.xrange(f"calls:history:{call_id}", count=count)
    await redis.close()

    history = []
    for entry_id, fields in entries:
        record = {}
        for k, v in fields.items():
            key = k.decode() if isinstance(k, bytes) else k
            val = v.decode() if isinstance(v, bytes) else v
            try:
                val = json.loads(val)
            except (json.JSONDecodeError, TypeError):
                pass
            record[key] = val
        history.append(record)

    return {"call_id": call_id, "history": history, "count": len(history)}


@app.get("/api/alerts")
async def get_recent_alerts(
    count: int = Query(default=20, le=100),
    token: str = Query(default=""),
):
    """Get recent alerts."""
    if not verify_token(token):
        raise HTTPException(status_code=401, detail="Invalid token")

    redis = aioredis.from_url(REDIS_URL)
    raw = await redis.lrange("calls:recent_alerts", 0, count - 1)
    await redis.close()

    alerts = []
    for item in raw:
        try:
            alerts.append(json.loads(item))
        except json.JSONDecodeError:
            continue

    return {"alerts": alerts, "count": len(alerts)}


@app.get("/api/stats")
async def get_stats(token: str = Query(default="")):
    """Get server statistics."""
    if not verify_token(token):
        raise HTTPException(status_code=401, detail="Invalid token")

    return {
        "websocket": manager.get_stats(),
        "uptime": time.time(),
    }


# --- Dashboard ---

@app.get("/")
async def serve_dashboard():
    """Serve the dashboard HTML page."""
    dashboard_path = os.path.join(STATIC_DIR, "dashboard.html")
    if os.path.exists(dashboard_path):
        return FileResponse(dashboard_path, media_type="text/html")
    return HTMLResponse("<h1>Dashboard not found. Place dashboard.html in static/</h1>")


# Mount static files
if os.path.isdir(STATIC_DIR):
    app.mount("/static", StaticFiles(directory=STATIC_DIR), name="static")


if __name__ == "__main__":
    logging.basicConfig(
        level=logging.INFO,
        format="%(asctime)s [%(levelname)s] %(name)s: %(message)s",
    )
    uvicorn.run(
        "websocket_server:app",
        host=SERVER_HOST,
        port=SERVER_PORT,
        reload=False,
        log_level="info",
    )
