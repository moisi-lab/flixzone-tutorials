async def _audio_reader(self, reader):
    """Read audio, forward to STT. During speech: run barge-in VAD."""
    speech_energy_start = None

    try:
        while not self.hangup_event.is_set():
            frame_type, payload = await read_as_frame(reader)

            if frame_type == AS_TYPE_AUDIO and payload:
                if self.is_speaking.is_set():
                    # While agent speaks, monitor caller energy
                    try:
                        rms = audioop.rms(payload, 2)
                    except audioop.error:
                        rms = 0

                    if rms > BARGEIN_RMS_THRESHOLD:  # 800
                        if speech_energy_start is None:
                            speech_energy_start = time.monotonic()
                        elif (time.monotonic() - speech_energy_start
                              >= BARGEIN_DURATION):  # 0.3s
                            # Caller is interrupting
                            self.barge_in_event.set()
                            speech_energy_start = None

                            # Clear audio queue
                            while not self.audio_out_queue.empty():
                                self.audio_out_queue.get_nowait()

                            # Cancel TTS context
                            if self._current_tts_ctx:
                                await self.tts.cancel_context(
                                    self._current_tts_ctx
                                )

                            # Resume STT
                            self.is_speaking.clear()
                            await self.stt.send_audio(payload)
                    else:
                        speech_energy_start = None
                else:
                    speech_energy_start = None
                    await self.stt.send_audio(payload)
    except asyncio.IncompleteReadError:
        self.hangup_event.set()
