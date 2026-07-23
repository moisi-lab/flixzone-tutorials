#!/usr/bin/env python3
"""
audio_capture.py — AudioSocket receiver for Asterisk real-time audio.

Listens on a TCP port for AudioSocket connections from Asterisk.
Each connection represents one active call. Audio is buffered and
forwarded to the transcription service.

AudioSocket Protocol:
  - 3-byte header: 1 byte type + 2 bytes length (network byte order)
  - Type 0x01: UUID (16 bytes, sent once at connection start)
  - Type 0x10: Audio data (signed linear 16-bit, 8000 Hz mono)
  - Type 0x02: Hangup notification
  - Type 0xFF: Error
"""

import asyncio
import struct
import uuid
import logging
import time
from typing import Dict, Callable, Optional
from dataclasses import dataclass, field

logger = logging.getLogger(__name__)

# AudioSocket message types
MSG_UUID = 0x01
MSG_AUDIO = 0x10
MSG_HANGUP = 0x02
MSG_ERROR = 0xFF


@dataclass
class ActiveCall:
    """Represents an active call being captured."""
    call_id: str
    start_time: float
    audio_buffer: bytearray = field(default_factory=bytearray)
    total_bytes: int = 0
    chunk_count: int = 0


class AudioSocketServer:
    """
    TCP server that receives AudioSocket connections from Asterisk.

    Each Asterisk call that hits the AudioSocket() dialplan app
    opens a TCP connection to this server and streams raw PCM audio.
    """

    def __init__(
        self,
        host: str = "0.0.0.0",
        port: int = 9093,
        sample_rate: int = 8000,
        chunk_duration: float = 5.0,
        on_audio_chunk: Optional[Callable] = None,
        on_call_start: Optional[Callable] = None,
        on_call_end: Optional[Callable] = None,
    ):
        self.host = host
        self.port = port
        self.sample_rate = sample_rate
        self.bytes_per_sample = 2  # 16-bit signed linear
        self.chunk_size = int(sample_rate * chunk_duration * self.bytes_per_sample)
        self.chunk_duration = chunk_duration

        # Callbacks
        self.on_audio_chunk = on_audio_chunk  # Called with (call_id, audio_bytes)
        self.on_call_start = on_call_start    # Called with (call_id)
        self.on_call_end = on_call_end        # Called with (call_id)

        # Active calls tracking
        self.active_calls: Dict[str, ActiveCall] = {}
        self.server = None

    async def start(self):
        """Start the AudioSocket TCP server."""
        self.server = await asyncio.start_server(
            self._handle_connection, self.host, self.port
        )
        addrs = ", ".join(str(s.getsockname()) for s in self.server.sockets)
        logger.info(f"AudioSocket server listening on {addrs}")
        async with self.server:
            await self.server.serve_forever()

    async def _handle_connection(
        self, reader: asyncio.StreamReader, writer: asyncio.StreamWriter
    ):
        """Handle a single AudioSocket connection (one call)."""
        peer = writer.get_extra_info("peername")
        call_id = None

        try:
            logger.info(f"New AudioSocket connection from {peer}")

            while True:
                # Read 3-byte header: type (1 byte) + length (2 bytes)
                header = await reader.readexactly(3)
                msg_type = header[0]
                msg_len = struct.unpack("!H", header[1:3])[0]

                if msg_len > 0:
                    payload = await reader.readexactly(msg_len)
                else:
                    payload = b""

                if msg_type == MSG_UUID:
                    # First message: UUID identifying the session
                    call_uuid = uuid.UUID(bytes=payload[:16])
                    call_id = str(call_uuid)
                    self.active_calls[call_id] = ActiveCall(
                        call_id=call_id,
                        start_time=time.time(),
                    )
                    logger.info(f"Call started: {call_id} from {peer}")
                    if self.on_call_start:
                        await self._safe_callback(self.on_call_start, call_id)

                elif msg_type == MSG_AUDIO and call_id:
                    # Audio data — append to buffer
                    call = self.active_calls.get(call_id)
                    if call:
                        call.audio_buffer.extend(payload)
                        call.total_bytes += len(payload)

                        # When buffer reaches chunk size, emit it
                        if len(call.audio_buffer) >= self.chunk_size:
                            chunk = bytes(call.audio_buffer[: self.chunk_size])
                            call.audio_buffer = call.audio_buffer[self.chunk_size :]
                            call.chunk_count += 1

                            if self.on_audio_chunk:
                                await self._safe_callback(
                                    self.on_audio_chunk, call_id, chunk
                                )

                elif msg_type == MSG_HANGUP:
                    logger.info(f"Call hangup received: {call_id}")
                    break

                elif msg_type == MSG_ERROR:
                    logger.error(
                        f"AudioSocket error for {call_id}: {payload.decode('utf-8', errors='replace')}"
                    )
                    break

        except asyncio.IncompleteReadError:
            logger.info(f"Connection closed (call ended): {call_id}")
        except Exception as e:
            logger.error(f"Error handling AudioSocket connection: {e}", exc_info=True)
        finally:
            # Process any remaining audio in buffer
            if call_id and call_id in self.active_calls:
                call = self.active_calls[call_id]
                if call.audio_buffer and self.on_audio_chunk:
                    await self._safe_callback(
                        self.on_audio_chunk, call_id, bytes(call.audio_buffer)
                    )

                duration = time.time() - call.start_time
                logger.info(
                    f"Call ended: {call_id}, duration={duration:.1f}s, "
                    f"chunks={call.chunk_count}, bytes={call.total_bytes}"
                )

                if self.on_call_end:
                    await self._safe_callback(self.on_call_end, call_id)

                del self.active_calls[call_id]

            writer.close()
            await writer.wait_closed()

    async def _safe_callback(self, callback, *args):
        """Execute callback safely, catching exceptions."""
        try:
            result = callback(*args)
            if asyncio.iscoroutine(result):
                await result
        except Exception as e:
            logger.error(f"Callback error: {e}", exc_info=True)

    def get_active_calls(self) -> Dict[str, dict]:
        """Return information about all active calls."""
        return {
            call_id: {
                "call_id": call_id,
                "start_time": call.start_time,
                "duration": time.time() - call.start_time,
                "chunks_processed": call.chunk_count,
                "bytes_received": call.total_bytes,
            }
            for call_id, call in self.active_calls.items()
        }
