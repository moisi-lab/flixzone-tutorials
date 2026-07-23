from cartesia import AsyncCartesia

class CartesiaTTS:
    """Streaming TTS via Cartesia Sonic-3 WebSocket with continuation API."""

    def __init__(self):
        self.client = None
        self.connection = None

    async def connect(self):
        """Open persistent WebSocket connection (reused across utterances)."""
        self.client = AsyncCartesia(api_key=CARTESIA_API_KEY)
        self.connection = await self.client.tts.websocket_connect().__aenter__()
        log.info("Cartesia TTS connected (Sonic-3)")

    async def stream_tokens(self, audio_out_queue, cancel_event):
        """
        Token-streaming TTS context. Returns (ctx, receive_task).
        Caller pushes LLM tokens into ctx, audio arrives in queue.
        """
        if not self.connection:
            await self.connect()

        ctx = self.connection.context()
        recv_task = asyncio.create_task(
            self._receive_audio(ctx, audio_out_queue, cancel_event)
        )
        return ctx, recv_task

    async def _receive_audio(self, ctx, audio_out_queue, cancel_event):
        """Background: receive audio from Cartesia, chunk to queue."""
        first_audio = True
        t0 = time.monotonic()

        try:
            async for response in ctx.receive():
                if cancel_event.is_set():
                    break

                if response.type == "chunk" and response.audio:
                    if first_audio:
                        log.info("TTS TTFB: %.0fms",
                                 (time.monotonic() - t0) * 1000)
                        first_audio = False

                    # Audio is already 8kHz PCM -- no conversion needed
                    pcm_bytes = response.audio
                    for i in range(0, len(pcm_bytes), CHUNK_SIZE):
                        if cancel_event.is_set():
                            return
                        chunk = pcm_bytes[i:i + CHUNK_SIZE]
                        if len(chunk) < CHUNK_SIZE:
                            chunk += b'\x00' * (CHUNK_SIZE - len(chunk))
                        await audio_out_queue.put(chunk)
        except asyncio.CancelledError:
            pass

    async def cancel_context(self, ctx):
        """Cancel in-progress TTS (for barge-in)."""
        try:
            if self.connection:
                await self.connection.send({
                    "context_id": ctx._context_id,
                    "cancel": True,
                })
        except Exception:
            pass
