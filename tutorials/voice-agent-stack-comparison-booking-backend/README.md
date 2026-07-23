# Voice Agent Tech Stack Comparison: Local vs Cloud with Shared Booking Backend

Code companion for [the tutorial](https://flixzone.icu/tutorials/voice-agent-stack-comparison-booking-backend/).

| File | What it does |
|---|---|
| `elevenlabs-tts.py` | v1 streaming TTS class using the ElevenLabs WebSocket API (per-sentence connections, ulaw-to-PCM conversion) |
| `cartesia-tts.py` | v2 streaming TTS class using Cartesia Sonic-3 with the continuation API and native 8kHz PCM |
| `v1-think-and-speak.py` | v1 pipeline method: stream LLM tokens, split at sentence boundaries, speak each sentence |
| `v1-audio-reader.py` | v1 AudioSocket reader forwarding caller audio to STT (no barge-in) |
| `v2-barge-in.py` | v2 audio reader with VAD-based barge-in detection that cancels agent speech |
| `did_context.php` | Shared backend: DID-to-company context API used by both local and cloud agents |
| `create_booking.php` | Shared backend: booking creation API called by both agents' createBooking tool |
| `schema.sql` | Backend tables: `did_company_map` (with sample data), `ai_agent_bookings`, `doppia_calls` |
| `elevenlabs_setup.sh` | Full ElevenLabs Conversational AI agent provisioning via API: agent, tools, webhooks, voice settings |
| `cloud-agent-prompt.txt` | Cloud agent system prompt with dynamic variables injected from getCallContext |
| `asterisk-routing.conf` | SIP peer for ElevenLabs cloud plus dialplan variants: local-primary with cloud overflow, cloud-only, local-only, dual-stack split |
| `check-stacks.sh` | Quick health check for the local agent and the ElevenLabs cloud agent |
