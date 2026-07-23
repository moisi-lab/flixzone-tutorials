#!/usr/bin/env python3
"""
test_broker.py — Quick test to verify Redis pub/sub is working.

Run this in one terminal, then run a publisher in another.
"""

import asyncio
import json
from redis_broker import RedisBroker


async def test_subscriber():
    broker = RedisBroker()
    await broker.connect()

    async def on_message(channel, data):
        print(f"[{channel}] {json.dumps(data, indent=2)}")

    await broker.subscribe(
        ["calls:sentiment:all", "calls:alerts", "calls:events"],
        on_message,
    )


async def test_publisher():
    broker = RedisBroker()
    await broker.connect()

    # Simulate a call start
    await broker.publish_call_event("call_start", "test-call-001")
    await broker.register_active_call("test-call-001", {
        "agent": "John Smith",
        "caller": "+44123456789",
        "campaign": "UK_Sales",
    })

    # Simulate sentiment results
    for i, (text, score) in enumerate([
        ("Hello, thank you for calling", 0.6),
        ("I need help with my account", 0.0),
        ("This is really frustrating", -0.5),
        ("I want to cancel my subscription", -0.7),
        ("I understand, let me help you", 0.4),
    ]):
        await broker.publish_sentiment("test-call-001", {
            "type": "sentiment",
            "call_id": "test-call-001",
            "text": text,
            "timestamp": 1700000000 + i * 15,
            "start_time": i * 15.0,
            "end_time": (i + 1) * 15.0,
            "speaker": "caller" if i % 2 else "agent",
            "sentiment_score": score,
            "sentiment_label": "positive" if score > 0.1 else ("negative" if score < -0.1 else "neutral"),
            "keywords_detected": ["cancel"] if "cancel" in text.lower() else [],
            "profanity_detected": [],
            "rolling_sentiment": score,
        })
        await asyncio.sleep(0.5)

    # Simulate alert
    await broker.publish_alert({
        "type": "alert",
        "alert_level": "urgent",
        "call_id": "test-call-001",
        "timestamp": 1700000060,
        "reasons": ["Keyword: cancel", "Negative sentiment trend"],
        "text": "I want to cancel my subscription",
        "speaker": "caller",
        "sentiment_score": -0.7,
    })

    # End call
    await broker.publish_call_event("call_end", "test-call-001", duration=75.0)
    await broker.remove_active_call("test-call-001")

    print("Test messages published.")
    await broker.disconnect()


if __name__ == "__main__":
    import sys
    if len(sys.argv) > 1 and sys.argv[1] == "pub":
        asyncio.run(test_publisher())
    else:
        asyncio.run(test_subscriber())
