#!/usr/bin/env python3
"""
file_watcher.py — Watch recording directory for new/updated files.

Uses inotifywait (inotify-tools) to detect when MixMonitor writes
new audio data to recording files. Processes the new audio portion
of each file and sends it for transcription.

This is the simplest approach — no dialplan changes needed.
Trade-off: 5-10 second delay vs true real-time.
"""

import asyncio
import subprocess
import os
import time
import json
import logging
import wave
import struct
from typing import Dict
from dataclasses import dataclass, field

logger = logging.getLogger(__name__)


@dataclass
class WatchedFile:
    """Track the state of a recording file being monitored."""
    filepath: str
    call_id: str
    last_position: int = 0  # Last byte position we read from
    last_modified: float = 0
    chunk_count: int = 0


class RecordingWatcher:
    """
    Watch Asterisk recording directory for new and modified files.

    Uses inotifywait to get instant filesystem notifications when
    MixMonitor writes to recording files.
    """

    def __init__(
        self,
        watch_dir: str = "/var/spool/asterisk/monitor",
        on_audio_chunk=None,
        on_call_start=None,
        on_call_end=None,
        file_pattern: str = "*.wav",
        poll_interval: float = 3.0,
    ):
        self.watch_dir = watch_dir
        self.on_audio_chunk = on_audio_chunk
        self.on_call_start = on_call_start
        self.on_call_end = on_call_end
        self.file_pattern = file_pattern
        self.poll_interval = poll_interval
        self.watched_files: Dict[str, WatchedFile] = {}
        self._stop = False

    async def start(self):
        """Start watching the recording directory."""
        logger.info(f"Watching directory: {self.watch_dir}")

        # Use inotifywait for efficient filesystem monitoring
        cmd = [
            "inotifywait",
            "-m",           # Monitor continuously
            "-r",           # Recursive
            "--format", "%w%f %e",
            "-e", "modify,create,close_write",
            self.watch_dir,
        ]

        process = await asyncio.create_subprocess_exec(
            *cmd,
            stdout=asyncio.subprocess.PIPE,
            stderr=asyncio.subprocess.PIPE,
        )

        try:
            while not self._stop:
                line = await asyncio.wait_for(
                    process.stdout.readline(), timeout=self.poll_interval
                )
                if not line:
                    break

                parts = line.decode().strip().split(" ", 1)
                if len(parts) < 2:
                    continue

                filepath, events = parts[0], parts[1]

                # Only process WAV files
                if not filepath.endswith(".wav"):
                    continue

                await self._process_file_event(filepath, events)

        except asyncio.TimeoutError:
            pass
        except Exception as e:
            logger.error(f"Watcher error: {e}", exc_info=True)
        finally:
            process.terminate()

    async def _process_file_event(self, filepath: str, events: str):
        """Process a filesystem event on a recording file."""
        basename = os.path.basename(filepath)
        call_id = basename.replace(".wav", "").replace("-in", "").replace("-out", "")

        if filepath not in self.watched_files:
            # New file — new call
            self.watched_files[filepath] = WatchedFile(
                filepath=filepath,
                call_id=call_id,
                last_modified=time.time(),
            )
            logger.info(f"New recording detected: {basename} (call: {call_id})")
            if self.on_call_start:
                await self.on_call_start(call_id)

        watched = self.watched_files[filepath]

        if "CLOSE_WRITE" in events:
            # File closed — call probably ended
            await self._read_new_audio(watched)
            if self.on_call_end:
                await self.on_call_end(call_id)
            del self.watched_files[filepath]
            logger.info(f"Recording closed: {basename}")
        elif "MODIFY" in events:
            # File modified — new audio data written
            await self._read_new_audio(watched)

    async def _read_new_audio(self, watched: WatchedFile):
        """Read new audio data from a recording file since last read."""
        try:
            file_size = os.path.getsize(watched.filepath)
            if file_size <= watched.last_position:
                return

            with open(watched.filepath, "rb") as f:
                # Skip WAV header on first read
                if watched.last_position == 0:
                    # Read WAV header to get format info
                    try:
                        with wave.open(watched.filepath, "rb") as wf:
                            header_size = 44  # Standard WAV header
                            watched.last_position = header_size
                    except wave.Error:
                        watched.last_position = 44  # Assume standard header

                f.seek(watched.last_position)
                new_audio = f.read()

                if new_audio and self.on_audio_chunk:
                    watched.chunk_count += 1
                    await self.on_audio_chunk(watched.call_id, new_audio)

                watched.last_position = file_size
                watched.last_modified = time.time()

        except (OSError, IOError) as e:
            logger.error(f"Error reading {watched.filepath}: {e}")

    def stop(self):
        """Stop the watcher."""
        self._stop = True
