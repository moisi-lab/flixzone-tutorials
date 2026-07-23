async def _audio_reader(self, reader):
    """Read audio from AudioSocket, forward to STT."""
    try:
        while not self.hangup_event.is_set():
            frame_type, payload = await read_as_frame(reader)

            if frame_type == AS_TYPE_HANGUP:
                self.hangup_event.set()
                return

            if frame_type == AS_TYPE_AUDIO and payload:
                # Only forward to STT when agent is NOT speaking
                if not self.is_speaking.is_set():
                    await self.stt.send_audio(payload)
    except asyncio.IncompleteReadError:
        self.hangup_event.set()
