#!/usr/bin/env python3
"""
transcription_service.py — Real-time transcription using Faster-Whisper
or Deepgram, with chunked audio processing.

This service receives audio chunks from the audio capture layer,
transcribes them, and publishes results to Redis.
"""

import asyncio
import io
import wave
import time
import json
import logging
import struct
from typing import Optional, Dict, List
from dataclasses import dataclass, field

import numpy as np
import redis.asyncio as aioredis

logger = logging.getLogger(__name__)


@dataclass
class TranscriptionSegment:
    """A single transcription segment with metadata."""
    call_id: str
    text: str
    timestamp: float
    start_time: float  # Relative to call start
    end_time: float
    confidence: float
    speaker: str = "unknown"  # "agent" or "caller" if diarized
    language: str = "en"


@dataclass
class CallTranscriptionState:
    """Track transcription state for an active call."""
    call_id: str
    call_start: float
    segments: List[TranscriptionSegment] = field(default_factory=list)
    total_audio_seconds: float = 0.0
    total_chunks: int = 0


class WhisperTranscriber:
    """
    Real-time transcription using Faster-Whisper.

    Processes audio chunks (typically 5 seconds each) and returns
    transcription segments. Uses the CTranslate2 backend for
    efficient CPU inference.
    """

    def __init__(
        self,
        model_size: str = "base",
        device: str = "cpu",
        compute_type: str = "int8",
        language: str = "en",
        sample_rate: int = 8000,
    ):
        self.model_size = model_size
        self.device = device
        self.compute_type = compute_type
        self.language = language
        self.sample_rate = sample_rate
        self.model = None

    def load_model(self):
        """Load the Faster-Whisper model. Call once at startup."""
        from faster_whisper import WhisperModel

        logger.info(
            f"Loading Faster-Whisper model: {self.model_size} "
            f"(device={self.device}, compute={self.compute_type})"
        )
        start = time.time()
        self.model = WhisperModel(
            self.model_size,
            device=self.device,
            compute_type=self.compute_type,
        )
        logger.info(f"Model loaded in {time.time() - start:.1f}s")

    def transcribe_chunk(
        self,
        audio_bytes: bytes,
        call_id: str,
        chunk_offset: float = 0.0,
    ) -> List[TranscriptionSegment]:
        """
        Transcribe a chunk of raw PCM audio.

        Args:
            audio_bytes: Raw signed 16-bit linear PCM audio
            call_id: Unique call identifier
            chunk_offset: Time offset of this chunk from call start (seconds)

        Returns:
            List of TranscriptionSegment objects
        """
        if self.model is None:
            raise RuntimeError("Model not loaded. Call load_model() first.")

        if len(audio_bytes) < 1600:  # Less than 100ms of audio
            return []

        # Convert raw PCM bytes to numpy float32 array
        # Asterisk sends signed 16-bit linear (slin) at 8000 Hz
        samples = np.frombuffer(audio_bytes, dtype=np.int16).astype(np.float32)
        samples /= 32768.0  # Normalize to [-1.0, 1.0]

        # If sample rate is not 16000 Hz, resample for Whisper
        if self.sample_rate != 16000:
            # Simple linear interpolation resampling
            ratio = 16000 / self.sample_rate
            new_length = int(len(samples) * ratio)
            indices = np.linspace(0, len(samples) - 1, new_length)
            samples = np.interp(indices, np.arange(len(samples)), samples).astype(
                np.float32
            )

        # Transcribe
        start = time.time()
        segments_gen, info = self.model.transcribe(
            samples,
            language=self.language,
            beam_size=3,
            best_of=3,
            vad_filter=True,
            vad_parameters=dict(
                min_silence_duration_ms=300,
                speech_pad_ms=200,
            ),
            word_timestamps=False,
            condition_on_previous_text=False,
        )

        # Collect segments
        result = []
        for seg in segments_gen:
            text = seg.text.strip()
            if not text or len(text) < 2:
                continue

            result.append(
                TranscriptionSegment(
                    call_id=call_id,
                    text=text,
                    timestamp=time.time(),
                    start_time=chunk_offset + seg.start,
                    end_time=chunk_offset + seg.end,
                    confidence=seg.avg_logprob,
                    language=info.language,
                )
            )

        elapsed = time.time() - start
        audio_duration = len(audio_bytes) / (self.sample_rate * 2)
        logger.debug(
            f"Transcribed {audio_duration:.1f}s audio in {elapsed:.2f}s "
            f"(RTF={elapsed/audio_duration:.2f}), segments={len(result)}"
        )

        return result


class DeepgramTranscriber:
    """
    Real-time transcription using Deepgram's live WebSocket API.

    Provides true streaming transcription with ~300ms latency.
    Requires a Deepgram API key (free tier: 45,000 min/year).
    """

    def __init__(
        self,
        api_key: str,
        model: str = "nova-2",
        language: str = "en-GB",
        sample_rate: int = 8000,
    ):
        self.api_key = api_key
        self.model = model
        self.language = language
        self.sample_rate = sample_rate
        self._connections: Dict[str, any] = {}

    async def start_stream(self, call_id: str, on_transcript=None):
        """
        Start a streaming transcription session for a call.

        Args:
            call_id: Unique call identifier
            on_transcript: Async callback(TranscriptionSegment) for results
        """
        from deepgram import (
            DeepgramClient,
            LiveTranscriptionEvents,
            LiveOptions,
        )

        deepgram = DeepgramClient(self.api_key)
        connection = deepgram.listen.asynclive.v("1")

        call_start = time.time()

        async def on_message(self_conn, result, **kwargs):
            """Handle transcription results from Deepgram."""
            transcript = result.channel.alternatives[0].transcript
            if not transcript.strip():
                return

            confidence = result.channel.alternatives[0].confidence
            start_offset = result.start
            duration = result.duration

            segment = TranscriptionSegment(
                call_id=call_id,
                text=transcript.strip(),
                timestamp=time.time(),
                start_time=start_offset,
                end_time=start_offset + duration,
                confidence=confidence,
                language=self.language,
            )

            if on_transcript:
                await on_transcript(segment)

        async def on_error(self_conn, error, **kwargs):
            logger.error(f"Deepgram error for {call_id}: {error}")

        connection.on(LiveTranscriptionEvents.Transcript, on_message)
        connection.on(LiveTranscriptionEvents.Error, on_error)

        options = LiveOptions(
            model=self.model,
            language=self.language,
            encoding="linear16",
            sample_rate=self.sample_rate,
            channels=1,
            smart_format=True,
            interim_results=False,
            utterance_end_ms=1000,
            vad_events=True,
            endpointing=300,
        )

        if await connection.start(options):
            self._connections[call_id] = connection
            logger.info(f"Deepgram stream started for {call_id}")
        else:
            logger.error(f"Failed to start Deepgram stream for {call_id}")

    async def send_audio(self, call_id: str, audio_bytes: bytes):
        """Send audio data to an active Deepgram stream."""
        conn = self._connections.get(call_id)
        if conn:
            await conn.send(audio_bytes)

    async def stop_stream(self, call_id: str):
        """Stop a streaming transcription session."""
        conn = self._connections.pop(call_id, None)
        if conn:
            await conn.finish()
            logger.info(f"Deepgram stream stopped for {call_id}")


class TranscriptionManager:
    """
    Manages transcription for all active calls.

    Routes audio to the appropriate transcription engine,
    tracks per-call state, and publishes results to Redis.
    """

    def __init__(
        self,
        engine: str = "whisper",
        redis_url: str = "redis://127.0.0.1:6379/0",
        **engine_kwargs,
    ):
        self.engine_type = engine
        self.redis_url = redis_url
        self.engine_kwargs = engine_kwargs
        self.call_states: Dict[str, CallTranscriptionState] = {}
        self.redis: Optional[aioredis.Redis] = None

        # Initialize transcription engine
        if engine == "whisper":
            self.transcriber = WhisperTranscriber(**engine_kwargs)
        elif engine == "deepgram":
            self.transcriber = DeepgramTranscriber(**engine_kwargs)
        else:
            raise ValueError(f"Unknown engine: {engine}")

    async def initialize(self):
        """Initialize connections and models."""
        self.redis = aioredis.from_url(self.redis_url)

        if isinstance(self.transcriber, WhisperTranscriber):
            # Load model (blocking, do in thread)
            loop = asyncio.get_event_loop()
            await loop.run_in_executor(None, self.transcriber.load_model)

        logger.info("TranscriptionManager initialized")

    async def on_call_start(self, call_id: str):
        """Handle a new call starting."""
        self.call_states[call_id] = CallTranscriptionState(
            call_id=call_id,
            call_start=time.time(),
        )

        # Publish call start event
        await self.redis.publish(
            "calls:events",
            json.dumps({
                "event": "call_start",
                "call_id": call_id,
                "timestamp": time.time(),
            }),
        )

        # If using Deepgram, start a streaming session
        if isinstance(self.transcriber, DeepgramTranscriber):
            await self.transcriber.start_stream(
                call_id,
                on_transcript=lambda seg: self._publish_segment(seg),
            )

        logger.info(f"Call tracking started: {call_id}")

    async def on_audio_chunk(self, call_id: str, audio_bytes: bytes):
        """
        Process an audio chunk from an active call.

        For Whisper: accumulates and processes chunks synchronously.
        For Deepgram: forwards raw audio to the streaming connection.
        """
        state = self.call_states.get(call_id)
        if not state:
            logger.warning(f"Audio for unknown call: {call_id}")
            return

        state.total_chunks += 1
        chunk_duration = len(audio_bytes) / (8000 * 2)  # 8kHz 16-bit
        state.total_audio_seconds += chunk_duration

        if isinstance(self.transcriber, WhisperTranscriber):
            # Process chunk with Faster-Whisper (in thread pool)
            loop = asyncio.get_event_loop()
            segments = await loop.run_in_executor(
                None,
                self.transcriber.transcribe_chunk,
                audio_bytes,
                call_id,
                state.total_audio_seconds - chunk_duration,
            )

            for segment in segments:
                state.segments.append(segment)
                await self._publish_segment(segment)

        elif isinstance(self.transcriber, DeepgramTranscriber):
            # Forward audio to Deepgram stream
            await self.transcriber.send_audio(call_id, audio_bytes)

    async def on_call_end(self, call_id: str):
        """Handle a call ending."""
        state = self.call_states.pop(call_id, None)
        if not state:
            return

        # Stop Deepgram stream if active
        if isinstance(self.transcriber, DeepgramTranscriber):
            await self.transcriber.stop_stream(call_id)

        duration = time.time() - state.call_start

        # Publish call end event
        await self.redis.publish(
            "calls:events",
            json.dumps({
                "event": "call_end",
                "call_id": call_id,
                "timestamp": time.time(),
                "duration": duration,
                "segments": len(state.segments),
                "audio_seconds": state.total_audio_seconds,
            }),
        )

        logger.info(
            f"Call ended: {call_id}, duration={duration:.1f}s, "
            f"segments={len(state.segments)}"
        )

    async def _publish_segment(self, segment: TranscriptionSegment):
        """Publish a transcription segment to Redis."""
        message = {
            "type": "transcript",
            "call_id": segment.call_id,
            "text": segment.text,
            "timestamp": segment.timestamp,
            "start_time": segment.start_time,
            "end_time": segment.end_time,
            "confidence": segment.confidence,
            "speaker": segment.speaker,
            "language": segment.language,
        }

        # Publish to call-specific channel and global channel
        await self.redis.publish(
            f"calls:transcript:{segment.call_id}",
            json.dumps(message),
        )
        await self.redis.publish(
            "calls:transcript:all",
            json.dumps(message),
        )

    def get_active_calls(self) -> List[dict]:
        """Return list of calls currently being transcribed."""
        now = time.time()
        return [
            {
                "call_id": state.call_id,
                "duration": now - state.call_start,
                "segments": len(state.segments),
                "audio_seconds": state.total_audio_seconds,
                "last_text": state.segments[-1].text if state.segments else "",
            }
            for state in self.call_states.values()
        ]
