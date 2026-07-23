# AI Voice Agent Prompt Engineering & Conversation Design

Code companion for [the tutorial](https://flixzone.icu/tutorials/voice-agent-prompt-engineering-conversation-design/).

| File | What it does |
|---|---|
| `schema.sql` | Full database schema: `did_company_map` (with sample data), `call_history`, and `ai_agent_bookings` tables |
| `did-context-api.php` | Context API called at call start — resolves the dialled DID to a company identity and detects repeat callers |
| `create-booking-api.php` | Booking API the agent's `createBooking` tool calls to store a confirmed job |
| `tool-get-call-context.json` | OpenAI function-calling schema for the `getCallContext` tool |
| `tool-create-booking.json` | OpenAI function-calling schema for the `createBooking` tool |
| `booking-tool-definition.py` | The booking tool defined as an OpenAI-compatible function for local agent pipelines |
| `system-prompt-cloud.md` | Full annotated production system prompt for a cloud voice platform (ElevenLabs Conversational AI) |
| `system-prompt-local.txt` | Shorter optimised system prompt for a local STT + LLM + TTS agent |
| `prompt-template.md` | Quick-reference fill-in-the-brackets prompt template for any voice agent |
