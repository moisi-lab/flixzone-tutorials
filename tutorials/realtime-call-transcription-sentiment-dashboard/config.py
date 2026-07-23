#!/usr/bin/env python3
"""
config.py — Central configuration for the call monitoring system.
"""

import os
from dataclasses import dataclass, field
from typing import List


@dataclass
class TranscriptionConfig:
    """Transcription engine configuration."""
    # Engine: "whisper" or "deepgram"
    engine: str = os.getenv("TRANSCRIPTION_ENGINE", "whisper")

    # Faster-Whisper settings
    whisper_model: str = os.getenv("WHISPER_MODEL", "base")
    whisper_device: str = os.getenv("WHISPER_DEVICE", "cpu")
    whisper_compute_type: str = os.getenv("WHISPER_COMPUTE_TYPE", "int8")
    whisper_language: str = os.getenv("WHISPER_LANGUAGE", "en")

    # Deepgram settings
    deepgram_api_key: str = os.getenv("DEEPGRAM_API_KEY", "")
    deepgram_model: str = os.getenv("DEEPGRAM_MODEL", "nova-2")
    deepgram_language: str = os.getenv("DEEPGRAM_LANGUAGE", "en-GB")

    # Audio settings
    sample_rate: int = int(os.getenv("SAMPLE_RATE", "8000"))
    chunk_duration: float = float(os.getenv("CHUNK_DURATION", "5.0"))


@dataclass
class SentimentConfig:
    """Sentiment analysis configuration."""
    # Engine: "vader", "textblob", or "transformer"
    engine: str = os.getenv("SENTIMENT_ENGINE", "vader")

    # Transformer model (if engine == "transformer")
    transformer_model: str = "distilbert-base-uncased-finetuned-sst-2-english"

    # Rolling average window (number of utterances)
    rolling_window: int = int(os.getenv("SENTIMENT_WINDOW", "5"))

    # Alert keywords (comma-separated)
    alert_keywords: List[str] = field(default_factory=lambda: [
        "cancel", "supervisor", "manager", "complaint", "legal",
        "lawyer", "sue", "report", "escalate", "unacceptable",
        "disgusting", "terrible", "worst", "refund", "fraud",
        "scam", "lie", "liar", "incompetent", "idiot", "stupid",
    ])

    # Profanity words to flag
    profanity_words: List[str] = field(default_factory=lambda: [
        "fuck", "shit", "damn", "hell", "ass", "bitch", "bastard",
        "crap", "piss", "dick", "bloody",
    ])

    # Sentiment thresholds
    positive_threshold: float = 0.3
    negative_threshold: float = -0.3
    alert_threshold: float = -0.5
    critical_threshold: float = -0.7


@dataclass
class AlertConfig:
    """Alert system configuration."""
    # Number of consecutive negative utterances to trigger alert
    consecutive_negative: int = 3

    # Enable alert channels
    enable_dashboard_alerts: bool = True
    enable_email_alerts: bool = False
    enable_slack_alerts: bool = False

    # Email settings (Resend API)
    resend_api_key: str = os.getenv("RESEND_API_KEY", "")
    alert_email_from: str = os.getenv("ALERT_EMAIL_FROM", "alerts@yourdomain.com")
    alert_email_to: str = os.getenv("ALERT_EMAIL_TO", "supervisor@yourdomain.com")

    # Slack webhook
    slack_webhook_url: str = os.getenv("SLACK_WEBHOOK_URL", "")


@dataclass
class RedisConfig:
    """Redis configuration."""
    host: str = os.getenv("REDIS_HOST", "127.0.0.1")
    port: int = int(os.getenv("REDIS_PORT", "6379"))
    db: int = int(os.getenv("REDIS_DB", "0"))
    password: str = os.getenv("REDIS_PASSWORD", "")


@dataclass
class ServerConfig:
    """WebSocket/API server configuration."""
    host: str = os.getenv("SERVER_HOST", "0.0.0.0")
    port: int = int(os.getenv("SERVER_PORT", "8095"))
    auth_token: str = os.getenv("AUTH_TOKEN", "your-secret-token-change-me")
    cors_origins: List[str] = field(default_factory=lambda: ["*"])


@dataclass
class AppConfig:
    """Top-level application configuration."""
    transcription: TranscriptionConfig = field(default_factory=TranscriptionConfig)
    sentiment: SentimentConfig = field(default_factory=SentimentConfig)
    alerts: AlertConfig = field(default_factory=AlertConfig)
    redis: RedisConfig = field(default_factory=RedisConfig)
    server: ServerConfig = field(default_factory=ServerConfig)


# Global config instance
config = AppConfig()
