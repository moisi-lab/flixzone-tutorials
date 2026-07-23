#!/usr/bin/env python3
"""
main_transcription.py — Entry point for the transcription service.

Starts the AudioSocket server and routes audio to the transcription engine.
"""

import asyncio
import logging
import os

from audio_capture import AudioSocketServer
from transcription_service import TranscriptionManager

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] %(name)s: %(message)s",
)
logger = logging.getLogger(__name__)


async def main():
    engine = os.getenv("TRANSCRIPTION_ENGINE", "whisper")
    redis_url = os.getenv("REDIS_URL", "redis://127.0.0.1:6379/0")

    # Build engine kwargs based on engine type
    if engine == "whisper":
        engine_kwargs = {
            "model_size": os.getenv("WHISPER_MODEL", "base"),
            "device": os.getenv("WHISPER_DEVICE", "cpu"),
            "compute_type": os.getenv("WHISPER_COMPUTE_TYPE", "int8"),
            "language": os.getenv("WHISPER_LANGUAGE", "en"),
            "sample_rate": int(os.getenv("SAMPLE_RATE", "8000")),
        }
    elif engine == "deepgram":
        engine_kwargs = {
            "api_key": os.getenv("DEEPGRAM_API_KEY", ""),
            "model": os.getenv("DEEPGRAM_MODEL", "nova-2"),
            "language": os.getenv("DEEPGRAM_LANGUAGE", "en-GB"),
            "sample_rate": int(os.getenv("SAMPLE_RATE", "8000")),
        }
    else:
        raise ValueError(f"Unknown engine: {engine}")

    # Initialize transcription manager
    tx_manager = TranscriptionManager(
        engine=engine,
        redis_url=redis_url,
        **engine_kwargs,
    )
    await tx_manager.initialize()

    # Start AudioSocket server with callbacks
    audio_server = AudioSocketServer(
        host="0.0.0.0",
        port=int(os.getenv("AUDIOSOCKET_PORT", "9093")),
        sample_rate=int(os.getenv("SAMPLE_RATE", "8000")),
        chunk_duration=float(os.getenv("CHUNK_DURATION", "5.0")),
        on_audio_chunk=tx_manager.on_audio_chunk,
        on_call_start=tx_manager.on_call_start,
        on_call_end=tx_manager.on_call_end,
    )

    logger.info(f"Starting transcription service (engine={engine})")
    await audio_server.start()


if __name__ == "__main__":
    asyncio.run(main())
