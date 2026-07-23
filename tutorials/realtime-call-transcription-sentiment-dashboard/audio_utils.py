#!/usr/bin/env python3
"""
audio_utils.py — Audio format conversion utilities.

Handles conversion between Asterisk's native formats and
what transcription engines expect.
"""

import io
import wave
import struct
import numpy as np
from typing import Tuple


def pcm_to_wav_bytes(
    pcm_data: bytes,
    sample_rate: int = 8000,
    sample_width: int = 2,
    channels: int = 1,
) -> bytes:
    """
    Wrap raw PCM data in a WAV container.

    Args:
        pcm_data: Raw signed 16-bit linear PCM bytes
        sample_rate: Sample rate in Hz
        sample_width: Bytes per sample (2 for 16-bit)
        channels: Number of audio channels

    Returns:
        WAV file contents as bytes
    """
    buffer = io.BytesIO()
    with wave.open(buffer, "wb") as wf:
        wf.setnchannels(channels)
        wf.setsampwidth(sample_width)
        wf.setframerate(sample_rate)
        wf.writeframes(pcm_data)
    return buffer.getvalue()


def wav_to_pcm(wav_data: bytes) -> Tuple[bytes, int, int]:
    """
    Extract raw PCM from a WAV file.

    Returns:
        Tuple of (pcm_bytes, sample_rate, channels)
    """
    buffer = io.BytesIO(wav_data)
    with wave.open(buffer, "rb") as wf:
        pcm = wf.readframes(wf.getnframes())
        return pcm, wf.getframerate(), wf.getnchannels()


def resample_pcm(
    pcm_data: bytes,
    from_rate: int,
    to_rate: int,
) -> bytes:
    """
    Resample PCM audio from one sample rate to another.

    Uses linear interpolation (good enough for speech).
    """
    samples = np.frombuffer(pcm_data, dtype=np.int16).astype(np.float32)
    ratio = to_rate / from_rate
    new_length = int(len(samples) * ratio)
    indices = np.linspace(0, len(samples) - 1, new_length)
    resampled = np.interp(indices, np.arange(len(samples)), samples)
    return resampled.astype(np.int16).tobytes()


def split_stereo(pcm_data: bytes) -> Tuple[bytes, bytes]:
    """
    Split stereo PCM into two mono channels.

    Useful when MixMonitor records with separate legs
    (agent on left, caller on right).

    Returns:
        Tuple of (left_channel_bytes, right_channel_bytes)
    """
    samples = np.frombuffer(pcm_data, dtype=np.int16)
    left = samples[0::2]   # Even samples = left channel
    right = samples[1::2]  # Odd samples = right channel
    return left.tobytes(), right.tobytes()


def detect_silence(
    pcm_data: bytes,
    threshold: float = 0.01,
    sample_rate: int = 8000,
) -> bool:
    """
    Detect if an audio chunk is mostly silence.

    Returns True if RMS energy is below threshold.
    """
    samples = np.frombuffer(pcm_data, dtype=np.int16).astype(np.float32) / 32768.0
    rms = np.sqrt(np.mean(samples**2))
    return rms < threshold


def normalize_audio(pcm_data: bytes, target_rms: float = 0.1) -> bytes:
    """Normalize audio volume to target RMS level."""
    samples = np.frombuffer(pcm_data, dtype=np.int16).astype(np.float32) / 32768.0
    current_rms = np.sqrt(np.mean(samples**2))

    if current_rms < 0.001:  # Near-silence, don't amplify noise
        return pcm_data

    gain = target_rms / current_rms
    gain = min(gain, 10.0)  # Cap maximum gain at 20dB

    samples = samples * gain
    samples = np.clip(samples, -1.0, 1.0)  # Prevent clipping
    return (samples * 32768).astype(np.int16).tobytes()

def identify_speaker_from_stereo(
    left_pcm: bytes,
    right_pcm: bytes,
    threshold: float = 0.02,
) -> str:
    """
    Identify active speaker from stereo recording legs.

    Convention: Left channel = agent, Right channel = caller.
    Compares RMS energy to determine who is speaking.

    Args:
        left_pcm: Agent audio (left channel)
        right_pcm: Caller audio (right channel)
        threshold: Minimum energy to count as speech

    Returns:
        "agent", "caller", or "both"
    """
    left_samples = np.frombuffer(left_pcm, dtype=np.int16).astype(np.float32) / 32768.0
    right_samples = np.frombuffer(right_pcm, dtype=np.int16).astype(np.float32) / 32768.0

    left_rms = np.sqrt(np.mean(left_samples**2))
    right_rms = np.sqrt(np.mean(right_samples**2))

    left_speaking = left_rms > threshold
    right_speaking = right_rms > threshold

    if left_speaking and right_speaking:
        return "both"
    elif left_speaking:
        return "agent"
    elif right_speaking:
        return "caller"
    else:
        return "silence"
