#!/usr/bin/env python3
"""
main_sentiment.py — Entry point for sentiment analysis + alert manager.

Runs both services concurrently.
"""

import asyncio
import logging
import os

from sentiment_service import SentimentService
from alert_manager import AlertManager, AlertNotifier

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] %(name)s: %(message)s",
)
logger = logging.getLogger(__name__)


async def main():
    redis_url = os.getenv("REDIS_URL", "redis://127.0.0.1:6379/0")

    # Start sentiment service
    sentiment = SentimentService(
        engine=os.getenv("SENTIMENT_ENGINE", "vader"),
        redis_url=redis_url,
    )

    # Start alert manager
    notifier = AlertNotifier(
        enable_dashboard=True,
        enable_email=bool(os.getenv("RESEND_API_KEY")),
        enable_slack=bool(os.getenv("SLACK_WEBHOOK_URL")),
        resend_api_key=os.getenv("RESEND_API_KEY", ""),
        email_from=os.getenv("ALERT_EMAIL_FROM", "alerts@yourdomain.com"),
        email_to=os.getenv("ALERT_EMAIL_TO", "supervisor@yourdomain.com"),
        slack_webhook_url=os.getenv("SLACK_WEBHOOK_URL", ""),
    )
    alert_mgr = AlertManager(redis_url=redis_url, notifier=notifier)

    logger.info("Starting sentiment analysis and alert manager")

    # Run both concurrently
    await asyncio.gather(
        sentiment.start(),
        alert_mgr.start(),
    )


if __name__ == "__main__":
    asyncio.run(main())
