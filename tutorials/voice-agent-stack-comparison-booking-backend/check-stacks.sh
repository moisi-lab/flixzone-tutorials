#!/bin/bash
# Health check for both voice agent stacks (local + ElevenLabs cloud)
# Check local agent
curl -s --connect-timeout 2 http://127.0.0.1:9099 >/dev/null 2>&1 \
    && echo "Local: UP" || echo "Local: DOWN"

# Check ElevenLabs
curl -s --connect-timeout 5 \
    -H "xi-api-key: YOUR_API_KEY" \
    "https://api.elevenlabs.io/v1/convai/agents/YOUR_AGENT_ID" \
    | python3 -c "import sys,json; d=json.load(sys.stdin); \
    print('Cloud: UP' if d.get('agent_id') else 'Cloud: ERROR')"
