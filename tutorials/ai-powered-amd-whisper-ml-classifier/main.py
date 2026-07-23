#!/usr/bin/env python3
"""
AI-Powered Answering Machine Detection Service

Receives audio files via HTTP POST, transcribes with Whisper,
classifies using a trained ML model, and returns HUMAN/MACHINE/NOTSURE.

Usage:
    uvicorn main:app --host 0.0.0.0 --port 8090
    # or
    python main.py
"""

import io
import os
import sys
import time
import wave
import logging
import tempfile
import asyncio
import pickle
from pathlib import Path
from typing import Optional
from concurrent.futures import ThreadPoolExecutor
from contextlib import asynccontextmanager

import numpy as np
import uvicorn
from fastapi import FastAPI, File, UploadFile, HTTPException, Query
from fastapi.responses import JSONResponse
from pydantic import BaseModel

from config import config

# ---------------------------------------------------------------------------
# Logging setup
# ---------------------------------------------------------------------------
os.makedirs(os.path.dirname(config.LOG_FILE), exist_ok=True)

logging.basicConfig(
    level=getattr(logging, config.LOG_LEVEL),
    format="%(asctime)s [%(levelname)s] %(name)s: %(message)s",
    handlers=[
        logging.FileHandler(config.LOG_FILE),
        logging.StreamHandler(sys.stdout),
    ],
)
logger = logging.getLogger("amd-service")

# ---------------------------------------------------------------------------
# Prometheus metrics (optional)
# ---------------------------------------------------------------------------
try:
    from prometheus_client import Counter, Histogram, Gauge, generate_latest, CONTENT_TYPE_LATEST

    METRICS_AVAILABLE = True
    REQUEST_COUNT = Counter(
        "amd_requests_total",
        "Total AMD classification requests",
        ["result"],
    )
    REQUEST_LATENCY = Histogram(
        "amd_latency_seconds",
        "AMD classification latency in seconds",
        buckets=[0.1, 0.25, 0.5, 0.75, 1.0, 1.5, 2.0, 2.5, 3.0, 5.0],
    )
    CONFIDENCE_HISTOGRAM = Histogram(
        "amd_confidence",
        "Classification confidence scores",
        buckets=[0.5, 0.6, 0.7, 0.8, 0.85, 0.9, 0.95, 0.99],
    )
    WHISPER_LATENCY = Histogram(
        "amd_whisper_latency_seconds",
        "Whisper transcription latency",
        buckets=[0.1, 0.25, 0.5, 0.75, 1.0, 1.5, 2.0, 3.0],
    )
    MODEL_LOADED = Gauge("amd_model_loaded", "Whether the ML model is loaded")
    ACTIVE_REQUESTS = Gauge("amd_active_requests", "Currently processing requests")
except ImportError:
    METRICS_AVAILABLE = False
    logger.warning("prometheus_client not installed — metrics disabled")


# ---------------------------------------------------------------------------
# Global model holders
# ---------------------------------------------------------------------------
whisper_model = None
classifier_model = None
feature_scaler = None
thread_pool: Optional[ThreadPoolExecutor] = None


def load_whisper_model():
    """Load Whisper model into memory."""
    global whisper_model
    from faster_whisper import WhisperModel

    logger.info(f"Loading Whisper model '{config.WHISPER_MODEL}' on {config.WHISPER_DEVICE}...")
    start = time.time()
    whisper_model = WhisperModel(
        config.WHISPER_MODEL,
        device=config.WHISPER_DEVICE,
        compute_type=config.WHISPER_COMPUTE_TYPE,
    )
    elapsed = time.time() - start
    logger.info(f"Whisper model loaded in {elapsed:.1f}s")


def load_classifier():
    """Load trained ML classifier and feature scaler."""
    global classifier_model, feature_scaler

    model_path = Path(config.MODEL_PATH)
    scaler_path = Path(config.SCALER_PATH)

    if not model_path.exists():
        logger.error(f"Classifier model not found: {model_path}")
        raise FileNotFoundError(f"Classifier model not found: {model_path}")

    with open(model_path, "rb") as f:
        classifier_model = pickle.load(f)
    logger.info(f"Classifier loaded from {model_path}")

    if scaler_path.exists():
        with open(scaler_path, "rb") as f:
            feature_scaler = pickle.load(f)
        logger.info(f"Feature scaler loaded from {scaler_path}")
    else:
        logger.warning("No feature scaler found — using raw features")

    if METRICS_AVAILABLE:
        MODEL_LOADED.set(1)


# ---------------------------------------------------------------------------
# Audio processing helpers
# ---------------------------------------------------------------------------
def read_audio_file(file_bytes: bytes) -> np.ndarray:
    """
    Read audio bytes into a numpy array.
    Supports WAV (native) and other formats via ffmpeg fallback.
    Returns mono float32 audio at the configured sample rate.
    """
    try:
        # Try WAV first (most common from Asterisk)
        with wave.open(io.BytesIO(file_bytes), "rb") as wf:
            n_channels = wf.getnchannels()
            sample_width = wf.getsampwidth()
            framerate = wf.getframerate()
            n_frames = wf.getnframes()
            raw = wf.readframes(n_frames)

        # Convert to numpy
        if sample_width == 2:
            audio = np.frombuffer(raw, dtype=np.int16).astype(np.float32) / 32768.0
        elif sample_width == 1:
            audio = (np.frombuffer(raw, dtype=np.uint8).astype(np.float32) - 128) / 128.0
        else:
            raise ValueError(f"Unsupported sample width: {sample_width}")

        # Convert stereo to mono
        if n_channels == 2:
            audio = audio.reshape(-1, 2).mean(axis=1)

        # Resample if needed (simple decimation for 16kHz -> 8kHz etc.)
        if framerate != config.SAMPLE_RATE:
            import librosa
            audio = librosa.resample(audio, orig_sr=framerate, target_sr=config.SAMPLE_RATE)

        return audio

    except wave.Error:
        # Fallback: write to temp file, convert with ffmpeg
        with tempfile.NamedTemporaryFile(suffix=".audio", delete=False) as tmp_in:
            tmp_in.write(file_bytes)
            tmp_in_path = tmp_in.name

        tmp_out_path = tmp_in_path + ".wav"
        try:
            import subprocess
            subprocess.run(
                [
                    "ffmpeg", "-y", "-i", tmp_in_path,
                    "-ar", str(config.SAMPLE_RATE),
                    "-ac", "1", "-f", "wav",
                    tmp_out_path,
                ],
                capture_output=True,
                timeout=10,
            )
            with wave.open(tmp_out_path, "rb") as wf:
                raw = wf.readframes(wf.getnframes())
                audio = np.frombuffer(raw, dtype=np.int16).astype(np.float32) / 32768.0
            return audio
        finally:
            for p in (tmp_in_path, tmp_out_path):
                if os.path.exists(p):
                    os.unlink(p)


def extract_features(audio: np.ndarray, transcript: str) -> np.ndarray:
    """
    Extract features from audio and transcript for classification.
    Must match the feature set used during training (Section 6-7).
    """
    sr = config.SAMPLE_RATE
    duration = len(audio) / sr

    # --- Audio features ---
    # Energy
    rms = np.sqrt(np.mean(audio ** 2))

    # Zero crossing rate
    zcr = np.sum(np.abs(np.diff(np.sign(audio)))) / (2 * len(audio))

    # Silence ratio (frames below threshold)
    silence_threshold = 0.01
    silence_ratio = np.sum(np.abs(audio) < silence_threshold) / len(audio)

    # Peak amplitude
    peak = np.max(np.abs(audio))

    # Spectral centroid (simple FFT-based)
    fft_vals = np.abs(np.fft.rfft(audio))
    freqs = np.fft.rfftfreq(len(audio), d=1.0 / sr)
    spectral_centroid = np.sum(freqs * fft_vals) / (np.sum(fft_vals) + 1e-10)

    # --- Transcript features ---
    transcript_lower = transcript.lower().strip()
    word_count = len(transcript_lower.split()) if transcript_lower else 0
    char_count = len(transcript_lower)

    # Machine indicator phrases
    machine_phrases = [
        "leave a message", "after the tone", "after the beep",
        "not available", "cannot take your call", "voicemail",
        "press", "please hold", "office hours", "mailbox",
        "record your message", "at the tone", "currently unavailable",
        "reached the voicemail", "sorry we missed", "get back to you",
    ]
    machine_phrase_count = sum(1 for phrase in machine_phrases if phrase in transcript_lower)
    has_machine_phrase = 1.0 if machine_phrase_count > 0 else 0.0

    # Human indicator patterns
    human_patterns = ["hello", "hi", "hey", "yeah", "yes", "what", "who"]
    has_human_pattern = 1.0 if any(
        transcript_lower.startswith(p) or transcript_lower == p
        for p in human_patterns
    ) else 0.0

    # Greeting length (machines tend to be longer)
    is_short_greeting = 1.0 if word_count <= 3 else 0.0

    # Words per second (machines speak at consistent pace)
    words_per_second = word_count / max(duration, 0.1)

    features = np.array([
        duration,
        rms,
        zcr,
        silence_ratio,
        peak,
        spectral_centroid,
        word_count,
        char_count,
        machine_phrase_count,
        has_machine_phrase,
        has_human_pattern,
        is_short_greeting,
        words_per_second,
    ])

    return features


def classify_audio(file_bytes: bytes) -> dict:
    """
    Full AMD pipeline: read audio -> transcribe -> extract features -> classify.
    Runs synchronously (called from thread pool).
    """
    start_time = time.time()

    # 1. Read and preprocess audio
    audio = read_audio_file(file_bytes)

    # Truncate to max duration
    max_samples = int(config.MAX_AUDIO_DURATION * config.SAMPLE_RATE)
    if len(audio) > max_samples:
        audio = audio[:max_samples]

    duration = len(audio) / config.SAMPLE_RATE

    # 2. Transcribe with Whisper
    whisper_start = time.time()

    # Whisper expects float32 audio at 16kHz
    if config.SAMPLE_RATE != 16000:
        import librosa
        audio_16k = librosa.resample(audio, orig_sr=config.SAMPLE_RATE, target_sr=16000)
    else:
        audio_16k = audio

    segments, info = whisper_model.transcribe(
        audio_16k,
        language=config.WHISPER_LANGUAGE,
        beam_size=1,          # Greedy decoding for speed
        best_of=1,
        vad_filter=False,     # Short audio, no need for VAD
        without_timestamps=True,
    )
    transcript = " ".join(seg.text.strip() for seg in segments).strip()
    whisper_elapsed = time.time() - whisper_start

    if METRICS_AVAILABLE:
        WHISPER_LATENCY.observe(whisper_elapsed)

    logger.debug(f"Whisper transcription ({whisper_elapsed:.3f}s): '{transcript}'")

    # 3. Extract features
    features = extract_features(audio, transcript)

    # 4. Scale features if scaler is available
    if feature_scaler is not None:
        features_scaled = feature_scaler.transform(features.reshape(1, -1))
    else:
        features_scaled = features.reshape(1, -1)

    # 5. Classify
    probabilities = classifier_model.predict_proba(features_scaled)[0]
    # Assuming class order: [HUMAN, MACHINE]
    human_prob = probabilities[0]
    machine_prob = probabilities[1]

    if machine_prob >= config.MACHINE_THRESHOLD:
        result = "MACHINE"
        confidence = float(machine_prob)
    elif human_prob >= config.HUMAN_THRESHOLD:
        result = "HUMAN"
        confidence = float(human_prob)
    else:
        result = "NOTSURE"
        confidence = float(max(human_prob, machine_prob))

    processing_time_ms = int((time.time() - start_time) * 1000)

    if METRICS_AVAILABLE:
        REQUEST_COUNT.labels(result=result).inc()
        REQUEST_LATENCY.observe(processing_time_ms / 1000)
        CONFIDENCE_HISTOGRAM.observe(confidence)

    response = {
        "result": result,
        "confidence": round(confidence, 4),
        "transcript": transcript,
        "processing_time_ms": processing_time_ms,
        "audio_duration_s": round(duration, 2),
        "whisper_time_ms": int(whisper_elapsed * 1000),
        "probabilities": {
            "human": round(float(human_prob), 4),
            "machine": round(float(machine_prob), 4),
        },
    }

    logger.info(
        f"AMD result={result} confidence={confidence:.3f} "
        f"transcript='{transcript[:80]}' time={processing_time_ms}ms"
    )

    return response


# ---------------------------------------------------------------------------
# FastAPI app
# ---------------------------------------------------------------------------
@asynccontextmanager
async def lifespan(app: FastAPI):
    """Load models at startup, clean up at shutdown."""
    global thread_pool
    logger.info("Starting AMD Service...")
    load_whisper_model()
    load_classifier()
    thread_pool = ThreadPoolExecutor(max_workers=config.MAX_CONCURRENT)
    logger.info(f"AMD Service ready — thread pool size: {config.MAX_CONCURRENT}")
    yield
    logger.info("Shutting down AMD Service...")
    thread_pool.shutdown(wait=True)


app = FastAPI(
    title="AI AMD Service",
    description="AI-Powered Answering Machine Detection",
    version="1.0.0",
    lifespan=lifespan,
)


class AMDResponse(BaseModel):
    result: str
    confidence: float
    transcript: str
    processing_time_ms: int
    audio_duration_s: float
    whisper_time_ms: int
    probabilities: dict


@app.post("/amd", response_model=AMDResponse)
async def amd_classify(
    file: UploadFile = File(..., description="Audio file (WAV, 8kHz mono preferred)"),
    call_id: Optional[str] = Query(None, description="Call ID for logging"),
):
    """
    Classify an audio file as HUMAN, MACHINE, or NOTSURE.

    Upload a WAV file containing the first 3-5 seconds of answered audio.
    The service will transcribe with Whisper and classify using the trained model.
    """
    if METRICS_AVAILABLE:
        ACTIVE_REQUESTS.inc()

    try:
        file_bytes = await file.read()

        if len(file_bytes) == 0:
            raise HTTPException(status_code=400, detail="Empty audio file")

        if len(file_bytes) > 5 * 1024 * 1024:  # 5 MB limit
            raise HTTPException(status_code=400, detail="Audio file too large (max 5 MB)")

        # Run classification in thread pool (Whisper is CPU-bound)
        loop = asyncio.get_event_loop()
        response = await loop.run_in_executor(thread_pool, classify_audio, file_bytes)

        if call_id:
            response["call_id"] = call_id
            logger.info(f"Call {call_id}: {response['result']} ({response['confidence']:.3f})")

        return JSONResponse(content=response)

    except HTTPException:
        raise
    except Exception as e:
        logger.exception(f"AMD classification failed: {e}")
        raise HTTPException(status_code=500, detail=f"Classification failed: {str(e)}")
    finally:
        if METRICS_AVAILABLE:
            ACTIVE_REQUESTS.dec()


@app.get("/health")
async def health_check():
    """Health check endpoint for load balancers and monitoring."""
    status = {
        "status": "healthy",
        "whisper_model": config.WHISPER_MODEL,
        "whisper_loaded": whisper_model is not None,
        "classifier_loaded": classifier_model is not None,
        "scaler_loaded": feature_scaler is not None,
        "max_concurrent": config.MAX_CONCURRENT,
    }
    if not whisper_model or not classifier_model:
        status["status"] = "degraded"
        return JSONResponse(content=status, status_code=503)
    return status


@app.post("/reload")
async def reload_model():
    """Reload the ML classifier model without restarting the service."""
    try:
        load_classifier()
        return {"status": "reloaded", "model_path": config.MODEL_PATH}
    except Exception as e:
        logger.exception(f"Model reload failed: {e}")
        raise HTTPException(status_code=500, detail=f"Reload failed: {str(e)}")


@app.get("/metrics")
async def metrics():
    """Prometheus metrics endpoint."""
    if not METRICS_AVAILABLE or not config.METRICS_ENABLED:
        raise HTTPException(status_code=404, detail="Metrics not available")
    from starlette.responses import Response
    return Response(content=generate_latest(), media_type=CONTENT_TYPE_LATEST)


if __name__ == "__main__":
    uvicorn.run(
        "main:app",
        host=config.HOST,
        port=config.PORT,
        workers=config.WORKERS,
        log_level=config.LOG_LEVEL.lower(),
    )
