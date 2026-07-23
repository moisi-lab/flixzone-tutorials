#!/usr/bin/env python3
"""
redis_broker.py — Redis pub/sub wrapper for the call monitoring system.

Provides a clean interface for publishing and subscribing to
call monitoring events. Uses both pub/sub (real-time) and
Streams (persistent history).
"""

import json
import time
import logging
import asyncio
from typing import Optional, Dict, List, Callable, Any

import redis.asyncio as aioredis

logger = logging.getLogger(__name__)


class RedisBroker:
    """
    Redis message broker for call monitoring.

    Handles pub/sub subscriptions, message publishing,
    active call tracking, and history storage.
    """

    def __init__(
        self,
        host: str = "127.0.0.1",
        port: int = 6379,
        db: int = 0,
        password: str = "",
    ):
        url = f"redis://{host}:{port}/{db}"
        if password:
            url = f"redis://:{password}@{host}:{port}/{db}"

        self.redis_url = url
        self.redis: Optional[aioredis.Redis] = None
        self._pubsub: Optional[aioredis.client.PubSub] = None
        self._subscriptions: Dict[str, List[Callable]] = {}
        self._running = False

    async def connect(self):
        """Establish Redis connection."""
        self.redis = aioredis.from_url(
            self.redis_url,
            decode_responses=False,
            max_connections=20,
        )
        # Test connection
        await self.redis.ping()
        logger.info(f"Connected to Redis: {self.redis_url}")

    async def disconnect(self):
        """Close Redis connection."""
        self._running = False
        if self._pubsub:
            await self._pubsub.unsubscribe()
            await self._pubsub.close()
        if self.redis:
            await self.redis.close()

    # --- Publishing ---

    async def publish(self, channel: str, data: dict):
        """Publish a message to a channel."""
        await self.redis.publish(channel, json.dumps(data))

    async def publish_transcript(self, call_id: str, segment: dict):
        """Publish a transcription segment."""
        await self.publish(f"calls:transcript:{call_id}", segment)
        await self.publish("calls:transcript:all", segment)

    async def publish_sentiment(self, call_id: str, result: dict):
        """Publish a sentiment analysis result."""
        await self.publish(f"calls:sentiment:{call_id}", result)
        await self.publish("calls:sentiment:all", result)

        # Also store in stream for history
        await self.redis.xadd(
            f"calls:history:{call_id}",
            {k: str(v) if not isinstance(v, str) else v for k, v in result.items()},
            maxlen=1000,
        )

    async def publish_alert(self, alert: dict):
        """Publish an alert."""
        await self.publish("calls:alerts", alert)

        # Store alerts separately for dashboard retrieval
        await self.redis.lpush(
            "calls:recent_alerts",
            json.dumps(alert),
        )
        await self.redis.ltrim("calls:recent_alerts", 0, 99)  # Keep last 100

    async def publish_call_event(self, event: str, call_id: str, **extra):
        """Publish a call lifecycle event."""
        data = {
            "event": event,
            "call_id": call_id,
            "timestamp": time.time(),
            **extra,
        }
        await self.publish("calls:events", data)

    # --- Active Call Tracking ---

    async def register_active_call(self, call_id: str, metadata: dict):
        """Register a call as active."""
        await self.redis.hset(
            "calls:active",
            call_id,
            json.dumps({
                "call_id": call_id,
                "start_time": time.time(),
                **metadata,
            }),
        )

    async def remove_active_call(self, call_id: str):
        """Remove a call from active tracking."""
        await self.redis.hdel("calls:active", call_id)

    async def get_active_calls(self) -> List[dict]:
        """Get all currently active calls."""
        calls = await self.redis.hgetall("calls:active")
        result = []
        for call_id, data in calls.items():
            try:
                call_data = json.loads(data)
                call_data["duration"] = time.time() - call_data.get("start_time", time.time())
                result.append(call_data)
            except json.JSONDecodeError:
                continue
        return result

    # --- History ---

    async def get_call_history(
        self,
        call_id: str,
        count: int = 100,
    ) -> List[dict]:
        """Get transcript/sentiment history for a call."""
        entries = await self.redis.xrange(
            f"calls:history:{call_id}",
            count=count,
        )
        result = []
        for entry_id, fields in entries:
            data = {}
            for k, v in fields.items():
                key = k.decode() if isinstance(k, bytes) else k
                val = v.decode() if isinstance(v, bytes) else v
                # Try to parse JSON values
                try:
                    val = json.loads(val)
                except (json.JSONDecodeError, TypeError):
                    pass
                data[key] = val
            result.append(data)
        return result

    async def get_recent_alerts(self, count: int = 20) -> List[dict]:
        """Get recent alerts."""
        raw = await self.redis.lrange("calls:recent_alerts", 0, count - 1)
        alerts = []
        for item in raw:
            try:
                alerts.append(json.loads(item))
            except json.JSONDecodeError:
                continue
        return alerts

    # --- Subscribing ---

    async def subscribe(
        self,
        channels: List[str],
        callback: Callable,
    ):
        """
        Subscribe to channels and call callback for each message.

        Args:
            channels: List of channel names or patterns
            callback: Async function(channel, data_dict)
        """
        self._pubsub = self.redis.pubsub()

        # Separate pattern subscriptions from regular ones
        patterns = [c for c in channels if "*" in c]
        regular = [c for c in channels if "*" not in c]

        if regular:
            await self._pubsub.subscribe(*regular)
        if patterns:
            await self._pubsub.psubscribe(*patterns)

        self._running = True
        logger.info(f"Subscribed to channels: {channels}")

        async for message in self._pubsub.listen():
            if not self._running:
                break

            msg_type = message.get("type", "")
            if msg_type not in ("message", "pmessage"):
                continue

            channel = message.get("channel", b"")
            if isinstance(channel, bytes):
                channel = channel.decode()

            try:
                data = json.loads(message["data"])
                await callback(channel, data)
            except json.JSONDecodeError:
                continue
            except Exception as e:
                logger.error(f"Subscriber callback error: {e}", exc_info=True)

    # --- Cleanup ---

    async def cleanup_stale_calls(self, max_age: int = 7200):
        """Remove calls that have been active for too long (likely stale)."""
        calls = await self.redis.hgetall("calls:active")
        now = time.time()
        removed = 0

        for call_id, data in calls.items():
            try:
                call_data = json.loads(data)
                age = now - call_data.get("start_time", now)
                if age > max_age:
                    await self.redis.hdel("calls:active", call_id)
                    removed += 1
            except json.JSONDecodeError:
                await self.redis.hdel("calls:active", call_id)
                removed += 1

        if removed:
            logger.info(f"Cleaned up {removed} stale call entries")
