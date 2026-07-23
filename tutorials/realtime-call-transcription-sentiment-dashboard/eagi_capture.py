#!/usr/bin/env python3
"""
eagi_capture.py — EAGI script that reads audio from fd 3.

When Asterisk runs this as EAGI, it pipes the call's audio
on file descriptor 3 as signed linear 16-bit 8000 Hz mono.

This script reads audio chunks and sends them to the transcription
service via Redis or direct function call.
"""

import os
import sys
import struct
import time
import json
import redis

# AGI environment variables come on stdin
agi_env = {}
while True:
    line = sys.stdin.readline().strip()
    if line == "":
        break
    if ":" in line:
        key, value = line.split(":", 1)
        agi_env[key.strip()] = value.strip()

call_id = agi_env.get("agi_uniqueid", f"eagi-{int(time.time())}")
channel = agi_env.get("agi_channel", "unknown")

# Open audio file descriptor (fd 3 is EAGI audio)
try:
    audio_fd = os.fdopen(3, "rb", buffering=0)
except OSError as e:
    sys.stderr.write(f"Cannot open fd 3: {e}\n")
    sys.exit(1)

# Connect to Redis
r = redis.Redis(host="127.0.0.1", port=6379, db=0)

# Publish call start event
r.publish(
    "audio:new_call",
    json.dumps({"call_id": call_id, "channel": channel, "start_time": time.time()}),
)

# Configuration
SAMPLE_RATE = 8000
BYTES_PER_SAMPLE = 2
CHUNK_DURATION = 5  # seconds
CHUNK_SIZE = SAMPLE_RATE * BYTES_PER_SAMPLE * CHUNK_DURATION

# Send AGI command to answer the channel
sys.stdout.write("ANSWER\n")
sys.stdout.flush()
sys.stdin.readline()  # Read AGI response

# Read audio in chunks
buffer = bytearray()
try:
    while True:
        data = audio_fd.read(1600)  # 100ms of audio at 8kHz 16-bit
        if not data:
            break
        buffer.extend(data)

        if len(buffer) >= CHUNK_SIZE:
            chunk = bytes(buffer[:CHUNK_SIZE])
            buffer = buffer[CHUNK_SIZE:]

            # Publish raw audio chunk to Redis for transcription service
            r.publish(
                f"audio:chunk:{call_id}",
                chunk,
            )

except (BrokenPipeError, IOError):
    pass
finally:
    # Publish remaining buffer
    if buffer:
        r.publish(f"audio:chunk:{call_id}", bytes(buffer))

    # Publish call end event
    r.publish(
        "audio:call_end",
        json.dumps({"call_id": call_id, "end_time": time.time()}),
    )

    audio_fd.close()
