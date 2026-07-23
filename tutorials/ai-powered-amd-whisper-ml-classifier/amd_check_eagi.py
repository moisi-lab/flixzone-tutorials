#!/usr/bin/env python3
"""
EAGI script for real-time AI AMD.

Reads audio directly from Asterisk via fd3 (signed linear 16-bit, 8kHz mono),
accumulates enough samples, sends to AMD service, returns result.

This avoids the overhead of Record() — saves ~500ms vs standard AGI approach.

Usage in dialplan:
    exten => s,n,EAGI(amd_check_eagi.py)
"""

import sys
import os
import io
import struct
import time
import json
import wave
import urllib.request
import tempfile

AMD_SERVICE_URL = os.getenv("AMD_SERVICE_URL", "http://127.0.0.1:8090/amd")
CAPTURE_SECONDS = 4
SAMPLE_RATE = 8000
SAMPLE_WIDTH = 2  # 16-bit signed linear
TIMEOUT_SECONDS = 8


class EAGI:
    """EAGI interface — reads audio from fd3."""

    def __init__(self):
        self.env = {}
        self.audio_fd = os.fdopen(3, "rb")  # Audio stream from Asterisk
        self._read_env()

    def _read_env(self):
        while True:
            line = sys.stdin.readline().strip()
            if not line:
                break
            if ":" in line:
                key, _, value = line.partition(":")
                self.env[key.strip()] = value.strip()

    def execute(self, command):
        sys.stdout.write(f"{command}\n")
        sys.stdout.flush()
        return sys.stdin.readline().strip()

    def verbose(self, msg, level=1):
        self.execute(f'VERBOSE "{msg}" {level}')

    def set_variable(self, name, value):
        self.execute(f'SET VARIABLE {name} "{value}"')

    def get_variable(self, name):
        result = self.execute(f"GET VARIABLE {name}")
        if "(" in result and ")" in result:
            return result.split("(")[1].split(")")[0]
        return ""

    def read_audio(self, duration_seconds):
        """Read raw audio samples from fd3."""
        total_bytes = int(SAMPLE_RATE * SAMPLE_WIDTH * duration_seconds)
        audio_data = b""

        while len(audio_data) < total_bytes:
            try:
                chunk = self.audio_fd.read(min(4096, total_bytes - len(audio_data)))
                if not chunk:
                    break
                audio_data += chunk
            except (IOError, OSError):
                break

        return audio_data


def raw_to_wav(raw_data: bytes) -> bytes:
    """Convert raw signed-linear 16-bit 8kHz mono to WAV format."""
    buf = io.BytesIO()
    with wave.open(buf, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(SAMPLE_WIDTH)
        wf.setframerate(SAMPLE_RATE)
        wf.writeframes(raw_data)
    return buf.getvalue()


def main():
    eagi = EAGI()
    call_id = eagi.get_variable("UNIQUEID") or "unknown"
    eagi.verbose(f"AI AMD (EAGI): Starting for call {call_id}")

    start_time = time.time()
    result = "NOTSURE"
    confidence = 0.0
    transcript = ""

    try:
        # Read audio directly from Asterisk audio stream
        eagi.verbose(f"AI AMD (EAGI): Capturing {CAPTURE_SECONDS}s from audio stream...")
        raw_audio = eagi.read_audio(CAPTURE_SECONDS)

        if len(raw_audio) < SAMPLE_RATE * SAMPLE_WIDTH:  # Less than 1 second
            eagi.verbose("AI AMD (EAGI): Insufficient audio captured")
            raise ValueError("Insufficient audio")

        # Convert to WAV
        wav_data = raw_to_wav(raw_audio)

        # Write to temp file for upload
        with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as tmp:
            tmp.write(wav_data)
            tmp_path = tmp.name

        # Send to AMD service
        eagi.verbose("AI AMD (EAGI): Sending to classification service...")
        boundary = f"----AMDBoundary{int(time.time() * 1000)}"
        body_parts = [
            f"--{boundary}".encode(),
            b'Content-Disposition: form-data; name="file"; filename="audio.wav"',
            b"Content-Type: audio/wav",
            b"",
            wav_data,
            f"--{boundary}--".encode(),
            b"",
        ]
        body = b"\r\n".join(body_parts)

        url = f"{AMD_SERVICE_URL}?call_id={call_id}"
        req = urllib.request.Request(
            url,
            data=body,
            headers={"Content-Type": f"multipart/form-data; boundary={boundary}"},
            method="POST",
        )
        resp = urllib.request.urlopen(req, timeout=TIMEOUT_SECONDS)
        amd_result = json.loads(resp.read().decode())

        result = amd_result.get("result", "NOTSURE")
        confidence = amd_result.get("confidence", 0.0)
        transcript = amd_result.get("transcript", "")

        os.unlink(tmp_path)

    except Exception as e:
        eagi.verbose(f"AI AMD (EAGI): Error — {e} — defaulting to NOTSURE")

    elapsed_ms = int((time.time() - start_time) * 1000)

    eagi.set_variable("AMDRESULT", result)
    eagi.set_variable("AMDCONFIDENCE", str(round(confidence, 4)))
    eagi.set_variable("AMDTRANSCRIPT", transcript[:200])
    eagi.set_variable("AMDTIME", str(elapsed_ms))

    eagi.verbose(
        f"AI AMD (EAGI): result={result} confidence={confidence:.3f} "
        f"time={elapsed_ms}ms"
    )


if __name__ == "__main__":
    main()
