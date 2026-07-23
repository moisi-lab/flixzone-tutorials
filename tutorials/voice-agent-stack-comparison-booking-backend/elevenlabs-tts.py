class ElevenLabsTTS:
    """Streaming TTS via ElevenLabs WebSocket API."""

    async def synthesize_streaming(self, text, audio_out_queue):
        """Send text to ElevenLabs, stream audio chunks to queue."""
        url = (
            f"wss://api.elevenlabs.io/v1/text-to-speech/"
            f"{ELEVENLABS_VOICE_ID}/stream-input"
            f"?model_id={ELEVENLABS_MODEL}"
            f"&output_format=ulaw_8000"
        )

        t0 = time.monotonic()
        first_audio = True

        try:
            async with ws_connect(url) as ws:
                # BOS -- begin of stream
                await ws.send(json.dumps({
                    "text": " ",
                    "voice_settings": {
                        "stability": 0.4,
                        "similarity_boost": 0.85,
                        "speed": 1.0,
                    },
                    "xi_api_key": ELEVENLABS_API_KEY,
                }))

                # Send text
                await ws.send(json.dumps({
                    "text": text + " ",
                    "try_trigger_generation": True,
                }))

                # EOS -- flush
                await ws.send(json.dumps({"text": ""}))

                # Receive audio chunks
                async for msg in ws:
                    try:
                        data = json.loads(msg)
                    except (json.JSONDecodeError, TypeError):
                        continue

                    if data.get("audio"):
                        if first_audio:
                            log.info("TTS TTFB: %.0fms",
                                     (time.monotonic() - t0) * 1000)
                            first_audio = False

                        audio_ulaw = base64.b64decode(data["audio"])
                        # Convert ulaw (8kHz) to signed linear 16-bit PCM
                        audio_pcm = audioop.ulaw2lin(audio_ulaw, 2)

                        # Split into 320-byte chunks (20ms at 8kHz)
                        for i in range(0, len(audio_pcm), CHUNK_SIZE):
                            chunk = audio_pcm[i:i + CHUNK_SIZE]
                            if len(chunk) < CHUNK_SIZE:
                                chunk += b'\x00' * (CHUNK_SIZE - len(chunk))
                            await audio_out_queue.put(chunk)

                    if data.get("isFinal"):
                        break

        except Exception as e:
            log.error("TTS error: %s", e)
