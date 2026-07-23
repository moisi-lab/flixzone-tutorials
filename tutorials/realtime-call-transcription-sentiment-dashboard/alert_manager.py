#!/usr/bin/env python3
"""
alert_manager.py — Configurable alert system for call monitoring.

Monitors sentiment data from Redis and triggers alerts through
multiple channels: dashboard, email (Resend), Slack webhook,
and optionally supervisor phone calls via AMI.

Alert Levels:
  - warning:  Keyword detected, mild negative trend
  - urgent:   Profanity, sustained negative sentiment (3+ utterances)
  - critical: Very negative sentiment (< -0.7), 5+ consecutive negatives

Includes cooldown to prevent alert fatigue.
"""

import json
import time
import logging
import asyncio
from typing import Dict, List, Optional
from dataclasses import dataclass, field

import httpx
import redis.asyncio as aioredis

logger = logging.getLogger(__name__)


@dataclass
class AlertRule:
    """Defines when to trigger an alert."""
    name: str
    level: str  # warning, urgent, critical
    description: str
    enabled: bool = True

    # Conditions (any True condition triggers the alert)
    min_sentiment: Optional[float] = None        # Trigger if score below this
    consecutive_negative: Optional[int] = None   # Trigger after N consecutive negatives
    keywords: Optional[List[str]] = None         # Trigger on these keywords
    profanity: bool = False                      # Trigger on any profanity
    rolling_below: Optional[float] = None        # Trigger if rolling avg below this

    # Cooldown
    cooldown_seconds: int = 120  # Minimum seconds between alerts of same type per call


@dataclass
class CallAlertState:
    """Track alert state for a single call."""
    call_id: str
    last_alert_time: Dict[str, float] = field(default_factory=dict)  # rule_name -> timestamp
    alert_count: int = 0
    escalated: bool = False


# Default alert rules
DEFAULT_RULES = [
    AlertRule(
        name="keyword_detected",
        level="warning",
        description="Alert keyword detected in conversation",
        keywords=[
            "cancel", "supervisor", "manager", "complaint",
            "escalate", "refund", "unacceptable",
        ],
        cooldown_seconds=60,
    ),
    AlertRule(
        name="legal_threat",
        level="urgent",
        description="Legal or regulatory threat detected",
        keywords=["legal", "lawyer", "sue", "court", "regulator", "ombudsman", "ofcom"],
        cooldown_seconds=0,  # Always alert immediately
    ),
    AlertRule(
        name="profanity",
        level="urgent",
        description="Profanity detected in conversation",
        profanity=True,
        cooldown_seconds=120,
    ),
    AlertRule(
        name="negative_trend",
        level="warning",
        description="Sustained negative sentiment trend",
        consecutive_negative=3,
        cooldown_seconds=180,
    ),
    AlertRule(
        name="severe_negative_trend",
        level="urgent",
        description="Severe sustained negative sentiment",
        consecutive_negative=5,
        cooldown_seconds=120,
    ),
    AlertRule(
        name="very_negative",
        level="critical",
        description="Very negative sentiment detected",
        min_sentiment=-0.7,
        cooldown_seconds=60,
    ),
    AlertRule(
        name="declining_call",
        level="urgent",
        description="Call sentiment consistently declining",
        rolling_below=-0.4,
        cooldown_seconds=300,
    ),
]


class AlertNotifier:
    """
    Sends alert notifications through configured channels.
    """

    def __init__(
        self,
        enable_dashboard: bool = True,
        enable_email: bool = False,
        enable_slack: bool = False,
        resend_api_key: str = "",
        email_from: str = "alerts@yourdomain.com",
        email_to: str = "supervisor@yourdomain.com",
        slack_webhook_url: str = "",
    ):
        self.enable_dashboard = enable_dashboard
        self.enable_email = enable_email
        self.enable_slack = enable_slack
        self.resend_api_key = resend_api_key
        self.email_from = email_from
        self.email_to = email_to
        self.slack_webhook_url = slack_webhook_url

    async def send(self, alert: dict, redis_client: aioredis.Redis):
        """Send alert through all enabled channels."""
        tasks = []

        if self.enable_dashboard:
            tasks.append(self._send_dashboard(alert, redis_client))

        if self.enable_email and self.resend_api_key:
            tasks.append(self._send_email(alert))

        if self.enable_slack and self.slack_webhook_url:
            tasks.append(self._send_slack(alert))

        if tasks:
            await asyncio.gather(*tasks, return_exceptions=True)

    async def _send_dashboard(self, alert: dict, redis_client: aioredis.Redis):
        """Publish alert to dashboard via Redis."""
        await redis_client.publish("calls:alerts", json.dumps(alert))
        await redis_client.lpush("calls:recent_alerts", json.dumps(alert))
        await redis_client.ltrim("calls:recent_alerts", 0, 99)

    async def _send_email(self, alert: dict):
        """Send alert via Resend email API."""
        level = alert.get("alert_level", "warning").upper()
        call_id = alert.get("call_id", "unknown")
        reasons = ", ".join(alert.get("reasons", []))
        text = alert.get("text", "")

        subject = f"[{level}] Call Alert: {call_id[:16]}"
        html_body = f"""
        <div style="font-family: Arial, sans-serif; max-width: 600px;">
            <div style="background: {'#e74c3c' if level == 'CRITICAL' else '#e67e22' if level == 'URGENT' else '#f39c12'};
                        color: white; padding: 12px 20px; border-radius: 8px 8px 0 0;">
                <h2 style="margin: 0;">{level} Alert</h2>
            </div>
            <div style="background: #f8f9fa; padding: 20px; border-radius: 0 0 8px 8px;">
                <p><strong>Call ID:</strong> {call_id}</p>
                <p><strong>Reasons:</strong> {reasons}</p>
                <p><strong>Sentiment:</strong> {alert.get('sentiment_score', 'N/A')}</p>
                <p><strong>Text:</strong> "{text[:200]}"</p>
                <p><strong>Time:</strong> {time.strftime('%Y-%m-%d %H:%M:%S')}</p>
                <hr>
                <p style="color: #666; font-size: 12px;">
                    Open the <a href="http://YOUR_SERVER_IP:8095/?token=YOUR_TOKEN">Call Monitor Dashboard</a> to view live details.
                </p>
            </div>
        </div>
        """

        try:
            async with httpx.AsyncClient() as client:
                resp = await client.post(
                    "https://api.resend.com/emails",
                    headers={
                        "Authorization": f"Bearer {self.resend_api_key}",
                        "Content-Type": "application/json",
                    },
                    json={
                        "from": self.email_from,
                        "to": [self.email_to],
                        "subject": subject,
                        "html": html_body,
                    },
                    timeout=10,
                )
                if resp.status_code == 200:
                    logger.info(f"Email alert sent: {subject}")
                else:
                    logger.error(f"Email send failed: {resp.status_code} {resp.text}")
        except Exception as e:
            logger.error(f"Email alert error: {e}")

    async def _send_slack(self, alert: dict):
        """Send alert via Slack webhook."""
        level = alert.get("alert_level", "warning")
        call_id = alert.get("call_id", "unknown")
        reasons = ", ".join(alert.get("reasons", []))
        text = alert.get("text", "")

        emoji = {"warning": ":warning:", "urgent": ":rotating_light:", "critical": ":fire:"}.get(level, ":bell:")
        color = {"warning": "#f39c12", "urgent": "#e67e22", "critical": "#e74c3c"}.get(level, "#95a5a6")

        payload = {
            "attachments": [{
                "color": color,
                "blocks": [
                    {
                        "type": "header",
                        "text": {
                            "type": "plain_text",
                            "text": f"{emoji} {level.upper()} Alert",
                        }
                    },
                    {
                        "type": "section",
                        "fields": [
                            {"type": "mrkdwn", "text": f"*Call:*\n{call_id[:20]}"},
                            {"type": "mrkdwn", "text": f"*Reasons:*\n{reasons}"},
                            {"type": "mrkdwn", "text": f"*Sentiment:*\n{alert.get('sentiment_score', 'N/A')}"},
                            {"type": "mrkdwn", "text": f"*Text:*\n_{text[:100]}_"},
                        ]
                    }
                ]
            }]
        }

        try:
            async with httpx.AsyncClient() as client:
                resp = await client.post(
                    self.slack_webhook_url,
                    json=payload,
                    timeout=10,
                )
                if resp.status_code == 200:
                    logger.info(f"Slack alert sent: {level} for {call_id}")
                else:
                    logger.error(f"Slack send failed: {resp.status_code}")
        except Exception as e:
            logger.error(f"Slack alert error: {e}")


class AlertManager:
    """
    Manages alert rules, evaluates conditions, and dispatches notifications.

    Subscribes to sentiment results from Redis and checks each one
    against configured alert rules.
    """

    def __init__(
        self,
        redis_url: str = "redis://127.0.0.1:6379/0",
        rules: Optional[List[AlertRule]] = None,
        notifier: Optional[AlertNotifier] = None,
    ):
        self.redis_url = redis_url
        self.rules = rules or DEFAULT_RULES
        self.notifier = notifier or AlertNotifier()
        self.redis: Optional[aioredis.Redis] = None
        self.call_states: Dict[str, CallAlertState] = {}

    async def start(self):
        """Start the alert manager."""
        self.redis = aioredis.from_url(self.redis_url)
        pubsub = self.redis.pubsub()
        await pubsub.subscribe("calls:sentiment:all", "calls:events")

        logger.info(
            f"AlertManager started with {len(self.rules)} rules "
            f"({sum(1 for r in self.rules if r.enabled)} enabled)"
        )

        async for message in pubsub.listen():
            if message["type"] != "message":
                continue

            channel = message["channel"]
            if isinstance(channel, bytes):
                channel = channel.decode()

            try:
                data = json.loads(message["data"])
            except (json.JSONDecodeError, TypeError):
                continue

            if channel == "calls:events":
                event = data.get("event")
                call_id = data.get("call_id")
                if event == "call_start":
                    self.call_states[call_id] = CallAlertState(call_id=call_id)
                elif event == "call_end":
                    self.call_states.pop(call_id, None)

            elif channel == "calls:sentiment:all":
                await self._evaluate_rules(data)

    async def _evaluate_rules(self, sentiment_data: dict):
        """Evaluate all alert rules against a sentiment result."""
        call_id = sentiment_data.get("call_id", "")
        if not call_id:
            return

        # Ensure call state exists
        if call_id not in self.call_states:
            self.call_states[call_id] = CallAlertState(call_id=call_id)

        call_state = self.call_states[call_id]
        now = time.time()
        triggered_rules = []

        for rule in self.rules:
            if not rule.enabled:
                continue

            # Check cooldown
            last_fired = call_state.last_alert_time.get(rule.name, 0)
            if now - last_fired < rule.cooldown_seconds:
                continue

            # Evaluate conditions
            triggered = False
            reasons = []

            # Check minimum sentiment threshold
            if rule.min_sentiment is not None:
                score = sentiment_data.get("sentiment_score", 0)
                if score < rule.min_sentiment:
                    triggered = True
                    reasons.append(f"Sentiment {score:.2f} below {rule.min_sentiment}")

            # Check consecutive negative count
            if rule.consecutive_negative is not None:
                # We need to count from the sentiment service's state
                # This is passed through the rolling_sentiment or we track it here
                label = sentiment_data.get("sentiment_label", "neutral")
                if label == "negative":
                    call_state.alert_count += 1
                else:
                    call_state.alert_count = 0

                if call_state.alert_count >= rule.consecutive_negative:
                    triggered = True
                    reasons.append(
                        f"{call_state.alert_count} consecutive negative utterances"
                    )

            # Check keywords
            if rule.keywords:
                detected = sentiment_data.get("keywords_detected", [])
                matches = [k for k in detected if k.lower() in [rk.lower() for rk in rule.keywords]]
                if matches:
                    triggered = True
                    reasons.append(f"Keywords: {', '.join(matches)}")

            # Check profanity
            if rule.profanity:
                profanity = sentiment_data.get("profanity_detected", [])
                if profanity:
                    triggered = True
                    reasons.append(f"Profanity: {', '.join(profanity)}")

            # Check rolling average
            if rule.rolling_below is not None:
                rolling = sentiment_data.get("rolling_sentiment", 0)
                if rolling < rule.rolling_below:
                    triggered = True
                    reasons.append(f"Rolling sentiment {rolling:.2f} below {rule.rolling_below}")

            if triggered:
                triggered_rules.append((rule, reasons))
                call_state.last_alert_time[rule.name] = now

        # If any rules triggered, send alert with highest severity
        if triggered_rules:
            # Sort by severity (critical > urgent > warning)
            severity_order = {"critical": 3, "urgent": 2, "warning": 1}
            triggered_rules.sort(
                key=lambda x: severity_order.get(x[0].level, 0), reverse=True
            )

            highest_rule, all_reasons_flat = triggered_rules[0]

            # Collect all reasons from all triggered rules
            all_reasons = []
            for rule, reasons in triggered_rules:
                all_reasons.extend(reasons)

            alert = {
                "type": "alert",
                "alert_level": highest_rule.level,
                "call_id": call_id,
                "timestamp": now,
                "reasons": all_reasons,
                "text": sentiment_data.get("text", ""),
                "speaker": sentiment_data.get("speaker", "unknown"),
                "sentiment_score": sentiment_data.get("sentiment_score", 0),
                "rolling_sentiment": sentiment_data.get("rolling_sentiment", 0),
                "rules_triggered": [r.name for r, _ in triggered_rules],
            }

            await self.notifier.send(alert, self.redis)
            logger.warning(
                f"Alert [{highest_rule.level}] for call {call_id}: "
                f"{all_reasons}"
            )


# Standalone entry point
async def main():
    logging.basicConfig(
        level=logging.INFO,
        format="%(asctime)s [%(levelname)s] %(name)s: %(message)s",
    )

    import os

    notifier = AlertNotifier(
        enable_dashboard=True,
        enable_email=bool(os.getenv("RESEND_API_KEY")),
        enable_slack=bool(os.getenv("SLACK_WEBHOOK_URL")),
        resend_api_key=os.getenv("RESEND_API_KEY", ""),
        email_from=os.getenv("ALERT_EMAIL_FROM", "alerts@yourdomain.com"),
        email_to=os.getenv("ALERT_EMAIL_TO", "supervisor@yourdomain.com"),
        slack_webhook_url=os.getenv("SLACK_WEBHOOK_URL", ""),
    )

    manager = AlertManager(notifier=notifier)
    await manager.start()


if __name__ == "__main__":
    asyncio.run(main())
