"""
AMD Service Configuration
All settings via environment variables with sensible defaults.
"""

import os
from dataclasses import dataclass


@dataclass
class Config:
    """Service configuration loaded from environment variables."""

    # Server settings
    HOST: str = os.getenv("AMD_HOST", "0.0.0.0")
    PORT: int = int(os.getenv("AMD_PORT", "8090"))
    WORKERS: int = int(os.getenv("AMD_WORKERS", "1"))

    # Whisper settings
    WHISPER_MODEL: str = os.getenv("AMD_WHISPER_MODEL", "tiny")
    WHISPER_DEVICE: str = os.getenv("AMD_WHISPER_DEVICE", "cpu")
    WHISPER_COMPUTE_TYPE: str = os.getenv("AMD_WHISPER_COMPUTE_TYPE", "int8")
    WHISPER_LANGUAGE: str = os.getenv("AMD_WHISPER_LANGUAGE", "en")

    # Classifier settings
    MODEL_PATH: str = os.getenv("AMD_MODEL_PATH", "/opt/amd-service/models/amd_classifier.pkl")
    SCALER_PATH: str = os.getenv("AMD_SCALER_PATH", "/opt/amd-service/models/feature_scaler.pkl")

    # Classification thresholds
    MACHINE_THRESHOLD: float = float(os.getenv("AMD_MACHINE_THRESHOLD", "0.80"))
    HUMAN_THRESHOLD: float = float(os.getenv("AMD_HUMAN_THRESHOLD", "0.80"))

    # Audio processing
    MAX_AUDIO_DURATION: float = float(os.getenv("AMD_MAX_AUDIO_DURATION", "5.0"))
    SAMPLE_RATE: int = int(os.getenv("AMD_SAMPLE_RATE", "8000"))

    # Thread pool for Whisper inference
    MAX_CONCURRENT: int = int(os.getenv("AMD_MAX_CONCURRENT", "4"))

    # Logging
    LOG_LEVEL: str = os.getenv("AMD_LOG_LEVEL", "INFO")
    LOG_FILE: str = os.getenv("AMD_LOG_FILE", "/opt/amd-service/logs/amd.log")

    # Prometheus metrics
    METRICS_ENABLED: bool = os.getenv("AMD_METRICS_ENABLED", "true").lower() == "true"


config = Config()
