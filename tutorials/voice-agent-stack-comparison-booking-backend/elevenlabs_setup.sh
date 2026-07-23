#!/bin/bash
#
# ElevenLabs AI Voice Agent -- Full Setup via API
# Usage: EL_API_KEY="your-key-here" bash elevenlabs_setup.sh
#

set -euo pipefail

EL_API_KEY="${EL_API_KEY:-}"
EL_BASE="https://api.elevenlabs.io/v1/convai"
OUR_HOST="https://YOUR_SERVER_DOMAIN"
OUR_API_KEY="YOUR_API_KEY_HERE"

if [ -z "$EL_API_KEY" ]; then
    echo "ERROR: Set EL_API_KEY first."
    exit 1
fi

echo "=== Step 1: Create getCallContext server tool ==="

GET_CONTEXT_RESP=$(python3 -c "
import json, urllib.request

tool = {
    'tool_config': {
        'type': 'webhook',
        'name': 'getCallContext',
        'description': (
            'Get the company context for this incoming call. '
            'Returns company name, trade type, callout fee, and '
            'whether the caller is a repeat customer. Must be '
            'called at the very start of every call before '
            'greeting the customer.'
        ),
        'response_timeout_secs': 10,
        'force_pre_tool_speech': False,
        'api_schema': {
            'url': '${OUR_HOST}/api/voice-agent/did_context.php',
            'method': 'POST',
            'request_headers': {
                'X-API-Key': '${OUR_API_KEY}'
            },
            'request_body_schema': {
                'type': 'object',
                'description': 'DID and caller ID for context lookup',
                'properties': {
                    'did_number': {
                        'type': 'string',
                        'description': (
                            'The DID phone number the customer dialed, '
                            'digits only e.g. 442039962952'
                        )
                    },
                    'caller_id': {
                        'type': 'string',
                        'description': (
                            'The customer phone number from caller ID, '
                            'digits only e.g. 447963155448'
                        )
                    }
                },
                'required': ['did_number', 'caller_id']
            },
            'content_type': 'application/json'
        },
        'assignments': [
            {'dynamic_variable': 'company_name',
             'value_path': '\$.company_name'},
            {'dynamic_variable': 'trade_type',
             'value_path': '\$.trade_type'},
            {'dynamic_variable': 'trade_label',
             'value_path': '\$.trade_label'},
            {'dynamic_variable': 'callout_fee',
             'value_path': '\$.callout_fee'},
            {'dynamic_variable': 'area',
             'value_path': '\$.area'},
            {'dynamic_variable': 'is_repeat',
             'value_path': '\$.is_repeat'},
            {'dynamic_variable': 'greeting',
             'value_path': '\$.greeting'}
        ],
        'tool_error_handling_mode': 'summarized',
        'execution_mode': 'immediate'
    }
}

data = json.dumps(tool).encode()
req = urllib.request.Request(
    '${EL_BASE}/tools',
    data=data,
    headers={
        'xi-api-key': '${EL_API_KEY}',
        'Content-Type': 'application/json'
    }
)
try:
    resp = urllib.request.urlopen(req)
    print(resp.read().decode())
except urllib.error.HTTPError as e:
    print(e.read().decode())
    raise
")

GET_CONTEXT_TOOL_ID=$(echo "$GET_CONTEXT_RESP" | \
    python3 -c "import sys,json; print(json.load(sys.stdin).get('id',''))" \
    2>/dev/null || echo "")

if [ -z "$GET_CONTEXT_TOOL_ID" ]; then
    echo "ERROR creating getCallContext tool:"
    echo "$GET_CONTEXT_RESP" | python3 -m json.tool 2>/dev/null \
        || echo "$GET_CONTEXT_RESP"
    exit 1
fi
echo "  Tool ID: $GET_CONTEXT_TOOL_ID"


echo "=== Step 2: Create createBooking server tool ==="

CREATE_BOOKING_RESP=$(python3 -c "
import json, urllib.request

tool = {
    'tool_config': {
        'type': 'webhook',
        'name': 'createBooking',
        'description': (
            'Create a new job booking after collecting all customer '
            'details including name phone postcode address and problem '
            'description plus context values from getCallContext.'
        ),
        'response_timeout_secs': 15,
        'force_pre_tool_speech': True,
        'api_schema': {
            'url': '${OUR_HOST}/api/voice-agent/create_booking.php',
            'method': 'POST',
            'request_headers': {
                'X-API-Key': '${OUR_API_KEY}'
            },
            'request_body_schema': {
                'type': 'object',
                'description': 'Complete booking details',
                'properties': {
                    'customer_name': {
                        'type': 'string',
                        'description': 'Customer full name in title case'
                    },
                    'customer_phone': {
                        'type': 'string',
                        'description': (
                            'Phone number with country code, no spaces'
                        )
                    },
                    'postcode': {
                        'type': 'string',
                        'description': (
                            'Full UK postcode uppercase with space'
                        )
                    },
                    'address': {
                        'type': 'string',
                        'description': (
                            'Full street address including flat/house number'
                        )
                    },
                    'problem_description': {
                        'type': 'string',
                        'description': 'One line summary of the issue'
                    },
                    'trade_type': {
                        'type': 'string',
                        'description': 'From getCallContext',
                        'enum': [
                            'plumbing', 'electrical',
                            'drainage', 'locksmith'
                        ]
                    },
                    'callout_fee': {
                        'type': 'number',
                        'description': 'Callout fee from getCallContext'
                    },
                    'did_number': {
                        'type': 'string',
                        'description': 'DID number from getCallContext'
                    },
                    'company_name': {
                        'type': 'string',
                        'description': 'Company name from getCallContext'
                    },
                    'is_repeat': {
                        'type': 'boolean',
                        'description': 'Whether repeat caller'
                    },
                    'outcome': {
                        'type': 'string',
                        'description': 'Always set to booked',
                        'enum': ['booked']
                    }
                },
                'required': [
                    'customer_name', 'customer_phone', 'postcode',
                    'address', 'problem_description', 'trade_type'
                ]
            },
            'content_type': 'application/json'
        },
        'tool_call_sound': 'typing',
        'tool_call_sound_behavior': 'auto',
        'tool_error_handling_mode': 'summarized',
        'execution_mode': 'post_tool_speech'
    }
}

data = json.dumps(tool).encode()
req = urllib.request.Request(
    '${EL_BASE}/tools',
    data=data,
    headers={
        'xi-api-key': '${EL_API_KEY}',
        'Content-Type': 'application/json'
    }
)
try:
    resp = urllib.request.urlopen(req)
    print(resp.read().decode())
except urllib.error.HTTPError as e:
    print(e.read().decode())
    raise
")

CREATE_BOOKING_TOOL_ID=$(echo "$CREATE_BOOKING_RESP" | \
    python3 -c "import sys,json; print(json.load(sys.stdin).get('id',''))" \
    2>/dev/null || echo "")

if [ -z "$CREATE_BOOKING_TOOL_ID" ]; then
    echo "ERROR creating createBooking tool:"
    echo "$CREATE_BOOKING_RESP" | python3 -m json.tool 2>/dev/null \
        || echo "$CREATE_BOOKING_RESP"
    exit 1
fi
echo "  Tool ID: $CREATE_BOOKING_TOOL_ID"


echo "=== Step 3: Create the agent ==="

# Write your agent prompt to a file first, or inline it here.
# This example assumes /root/agent_prompt.md exists.

AGENT_RESP=$(python3 -c "
import json, urllib.request

prompt = '''You work at {{company_name}}, a UK {{trade_type}} company.
You answer the phone. Casual British English. Short replies, 1 sentence max.

# Workflow
Step 1: Greet. \"Hello, {{company_name}}, good [morning/afternoon/evening].\"
Step 2: Listen to the problem. One follow-up max.
Step 3: Quote. \"There is a {{callout_fee}} pound callout, the {{trade_label}}
        will quote on-site before starting.\"
Step 4: Postcode. Step 5: Address. Step 6: Name.
Step 7: Book using createBooking tool.
Step 8: \"That is booked. The {{trade_label}} will be with you within the hour.\"
'''

tool1_id = '${GET_CONTEXT_TOOL_ID}'
tool2_id = '${CREATE_BOOKING_TOOL_ID}'

agent = {
    'name': 'Home Services Voice Agent',
    'tags': ['production', 'inbound', 'uk-trades'],
    'conversation_config': {
        'asr': {
            'quality': 'high',
            'provider': 'elevenlabs',
            'user_input_audio_format': 'ulaw_8000',
            'keywords': [
                'postcode', 'plumber', 'electrician',
                'drainage', 'locksmith', 'callout',
                'leaking', 'tripped', 'blocked',
            ]
        },
        'turn': {
            'turn_timeout': 10,
            'silence_end_call_timeout': 15,
            'turn_eagerness': 'patient',
            'spelling_patience': 'auto'
        },
        'tts': {
            'model_id': 'eleven_v3_conversational',
            'voice_id': 'YOUR_VOICE_ID_HERE',
            'agent_output_audio_format': 'ulaw_8000',
            'stability': 0.55,
            'speed': 1.0,
            'similarity_boost': 0.75
        },
        'conversation': {
            'max_duration_seconds': 300
        },
        'agent': {
            'first_message': '',
            'language': 'en',
            'prompt': {
                'prompt': prompt,
                'llm': 'gpt-4o',
                'temperature': 0.4,
                'max_tokens': -1,
                'tool_ids': [tool1_id, tool2_id],
                'ignore_default_personality': True
            }
        }
    },
    'platform_settings': {
        'call_limits': {
            'agent_concurrency_limit': 5,
            'daily_limit': 500
        }
    }
}

data = json.dumps(agent).encode()
req = urllib.request.Request(
    '${EL_BASE}/agents/create',
    data=data,
    headers={
        'xi-api-key': '${EL_API_KEY}',
        'Content-Type': 'application/json'
    }
)
try:
    resp = urllib.request.urlopen(req)
    print(resp.read().decode())
except urllib.error.HTTPError as e:
    print(e.read().decode())
    raise
")

AGENT_ID=$(echo "$AGENT_RESP" | \
    python3 -c "import sys,json; print(json.load(sys.stdin).get('agent_id',''))" \
    2>/dev/null || echo "")

if [ -z "$AGENT_ID" ]; then
    echo "ERROR creating agent:"
    echo "$AGENT_RESP" | python3 -m json.tool 2>/dev/null \
        || echo "$AGENT_RESP"
    exit 1
fi
echo "  Agent ID: $AGENT_ID"


echo ""
echo "=========================================="
echo "  SETUP COMPLETE"
echo "=========================================="
echo ""
echo "Agent ID:              $AGENT_ID"
echo "getCallContext tool:   $GET_CONTEXT_TOOL_ID"
echo "createBooking tool:    $CREATE_BOOKING_TOOL_ID"
echo ""
echo "Voice: British male, conversational"
echo "Model: GPT-4o"
echo "Audio: G711 ulaw 8kHz (SIP compatible)"
echo ""

# Save IDs for later reference
cat > /root/elevenlabs_ids.env <<EOF
# ElevenLabs Agent IDs -- $(date)
EL_API_KEY="${EL_API_KEY}"
EL_AGENT_ID="${AGENT_ID}"
EL_TOOL_GET_CONTEXT="${GET_CONTEXT_TOOL_ID}"
EL_TOOL_CREATE_BOOKING="${CREATE_BOOKING_TOOL_ID}"
EL_SIP_ENDPOINT="sip.rtc.elevenlabs.io"
EL_SIP_PORT="5060"
OUR_API_HOST="${OUR_HOST}"
EOF
chmod 600 /root/elevenlabs_ids.env
echo "IDs saved to /root/elevenlabs_ids.env"
