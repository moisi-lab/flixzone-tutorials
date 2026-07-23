#!/usr/bin/env python3
"""
Asterisk ARI Auto-Attendant Application
Handles inbound calls via REST API + WebSocket events.

Requires:
  - Asterisk with ARI enabled (http.conf + ari.conf)
  - Dialplan: exten => _X.,1,Stasis(autoattendant,${EXTEN})
  - pip install requests websocket-client redis
"""

import json
import logging
import os
import sys
import threading
import time
from typing import Any

import redis
import requests
import websocket

# =============================================================================
# Configuration
# =============================================================================

ARI_URL = os.getenv("ARI_URL", "http://asterisk:8088")
ARI_USER = os.getenv("ARI_USERNAME", "ari_user")
ARI_PASS = os.getenv("ARI_PASSWORD", "Ar1_S3cur3_2026!")
ARI_APP = os.getenv("ARI_APP", "autoattendant")

REDIS_HOST = os.getenv("REDIS_HOST", "redis")
REDIS_PORT = int(os.getenv("REDIS_PORT", "6379"))
REDIS_PASS = os.getenv("REDIS_PASSWORD", "R3d1s_S3cur3_2026!")

# Logging
logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] %(message)s",
    datefmt="%Y-%m-%d %H:%M:%S",
)
log = logging.getLogger("ari-autoattendant")

# =============================================================================
# Redis Client (for state tracking)
# =============================================================================

redis_client = redis.Redis(
    host=REDIS_HOST,
    port=REDIS_PORT,
    password=REDIS_PASS,
    decode_responses=True,
)


# =============================================================================
# ARI REST Client
# =============================================================================

class ARIClient:
    """Thin wrapper around the ARI REST API."""

    def __init__(self, base_url: str, username: str, password: str):
        self.base_url = base_url.rstrip("/")
        self.auth = (username, password)
        self.session = requests.Session()
        self.session.auth = self.auth

    def get(self, path: str, **kwargs) -> Any:
        resp = self.session.get(f"{self.base_url}/ari{path}", **kwargs)
        resp.raise_for_status()
        return resp.json() if resp.content else None

    def post(self, path: str, **kwargs) -> Any:
        resp = self.session.post(f"{self.base_url}/ari{path}", **kwargs)
        resp.raise_for_status()
        return resp.json() if resp.content else None

    def delete(self, path: str, **kwargs) -> Any:
        resp = self.session.delete(f"{self.base_url}/ari{path}", **kwargs)
        resp.raise_for_status()
        return resp.json() if resp.content else None

    # ---- Channel Operations ----

    def answer(self, channel_id: str):
        """Answer a channel."""
        return self.post(f"/channels/{channel_id}/answer")

    def hangup(self, channel_id: str, reason: str = "normal"):
        """Hang up a channel."""
        return self.delete(f"/channels/{channel_id}", params={"reason": reason})

    def play(self, channel_id: str, media: str, playback_id: str = None):
        """Play media on a channel. Media format: 'sound:filename' or 'tone:dial'."""
        params = {"media": media}
        if playback_id:
            params["playbackId"] = playback_id
        return self.post(f"/channels/{channel_id}/play", params=params)

    def dial(self, channel_id: str, endpoint: str, context: str = None,
             caller_id: str = None, timeout: int = 30):
        """Originate a call and bridge it."""
        params = {
            "endpoint": endpoint,
            "app": ARI_APP,
            "timeout": timeout,
        }
        if caller_id:
            params["callerId"] = caller_id
        return self.post("/channels", params=params)

    # ---- Bridge Operations ----

    def create_bridge(self, bridge_type: str = "mixing", name: str = None):
        """Create a bridge (conference)."""
        params = {"type": bridge_type}
        if name:
            params["name"] = name
        return self.post("/bridges", params=params)

    def add_to_bridge(self, bridge_id: str, channel_id: str):
        """Add a channel to a bridge."""
        return self.post(f"/bridges/{bridge_id}/addChannel",
                         params={"channel": channel_id})

    def remove_from_bridge(self, bridge_id: str, channel_id: str):
        """Remove a channel from a bridge."""
        return self.post(f"/bridges/{bridge_id}/removeChannel",
                         params={"channel": channel_id})

    def destroy_bridge(self, bridge_id: str):
        """Destroy a bridge."""
        return self.delete(f"/bridges/{bridge_id}")


# =============================================================================
# Call Handler
# =============================================================================

class CallHandler:
    """Handles a single call through the IVR flow."""

    # IVR menu options: DTMF digit -> (description, PJSIP endpoint to dial)
    MENU = {
        "1": ("Sales", "PJSIP/1001"),
        "2": ("Support", "PJSIP/1004"),
        "3": ("Directory", None),  # Sub-menu
        "0": ("Operator", "PJSIP/1001"),
    }

    def __init__(self, ari: ARIClient, channel_id: str, caller_info: dict):
        self.ari = ari
        self.channel_id = channel_id
        self.caller_info = caller_info
        self.state = "greeting"
        self.dtmf_buffer = ""
        self.attempts = 0
        self.max_attempts = 3
        self.bridge_id = None

        # Track state in Redis
        redis_client.hset(f"call:{channel_id}", mapping={
            "state": self.state,
            "caller_num": caller_info.get("number", "unknown"),
            "caller_name": caller_info.get("name", "unknown"),
            "start_time": str(int(time.time())),
        })

    def start(self):
        """Begin the IVR flow."""
        log.info(f"Call {self.channel_id}: answering from {self.caller_info}")
        self.ari.answer(self.channel_id)
        time.sleep(0.5)  # Brief pause after answer
        self._play_greeting()

    def _play_greeting(self):
        """Play the main greeting."""
        self.state = "greeting"
        self._update_state()
        # Play greeting - uses built-in Asterisk sounds
        # In production, replace with custom recordings
        self.ari.play(self.channel_id, "sound:custom/welcome",
                      playback_id=f"greeting-{self.channel_id}")

    def handle_dtmf(self, digit: str):
        """Process a DTMF digit."""
        log.info(f"Call {self.channel_id}: DTMF '{digit}' in state '{self.state}'")

        if self.state in ("greeting", "waiting"):
            self._process_menu_selection(digit)
        elif self.state == "directory":
            self._process_directory_input(digit)

    def _process_menu_selection(self, digit: str):
        """Handle main menu DTMF selection."""
        if digit in self.MENU:
            description, endpoint = self.MENU[digit]
            log.info(f"Call {self.channel_id}: selected '{description}'")

            if endpoint:
                self._transfer_to(endpoint, description)
            elif digit == "3":
                self.state = "directory"
                self._update_state()
                self.ari.play(self.channel_id,
                              "sound:dir-pls-enter-person",
                              playback_id=f"directory-{self.channel_id}")
        elif digit == "#":
            # Repeat menu
            self._play_greeting()
        else:
            self.ari.play(self.channel_id, "sound:option-is-invalid",
                          playback_id=f"invalid-{self.channel_id}")
            self.attempts += 1
            if self.attempts >= self.max_attempts:
                log.info(f"Call {self.channel_id}: max attempts, routing to operator")
                self._transfer_to("PJSIP/1001", "Operator (timeout)")

    def _transfer_to(self, endpoint: str, description: str):
        """Transfer the caller to an endpoint via a bridge."""
        self.state = "transferring"
        self._update_state()

        try:
            # Create a bridge
            bridge = self.ari.create_bridge("mixing",
                                            f"transfer-{self.channel_id}")
            self.bridge_id = bridge["id"]

            # Add the caller to the bridge
            self.ari.add_to_bridge(self.bridge_id, self.channel_id)

            # Play ringing tone to caller
            self.ari.play(self.channel_id, "tone:ring",
                          playback_id=f"ring-{self.channel_id}")

            # Originate a call to the target
            target = self.ari.dial(self.channel_id, endpoint,
                                   caller_id=self.caller_info.get("number", ""))

            log.info(f"Call {self.channel_id}: dialing {endpoint} "
                     f"(bridge: {self.bridge_id})")

            # Store transfer info in Redis
            redis_client.hset(f"call:{self.channel_id}", mapping={
                "state": "transferring",
                "transfer_to": description,
                "bridge_id": self.bridge_id,
            })

        except Exception as e:
            log.error(f"Call {self.channel_id}: transfer failed: {e}")
            self.ari.play(self.channel_id, "sound:an-error-has-occurred",
                          playback_id=f"error-{self.channel_id}")

    def _process_directory_input(self, digit: str):
        """Handle directory (spell-by-name) input."""
        if digit == "*":
            # Go back to main menu
            self.state = "greeting"
            self._play_greeting()
            return

        self.dtmf_buffer += digit
        if len(self.dtmf_buffer) >= 3:
            # Look up by extension (simplified - real implementation would
            # search by name using the keypad mapping)
            ext = self.dtmf_buffer[:4]
            self.dtmf_buffer = ""
            log.info(f"Call {self.channel_id}: directory lookup for {ext}")
            self._transfer_to(f"PJSIP/{ext}", f"Directory: {ext}")

    def handle_playback_finished(self, playback_id: str):
        """Handle playback completion."""
        if playback_id.startswith("greeting-"):
            self.state = "waiting"
            self._update_state()
            # Wait for DTMF, replay after timeout handled by dialplan

    def cleanup(self):
        """Clean up when the call ends."""
        log.info(f"Call {self.channel_id}: cleanup")
        if self.bridge_id:
            try:
                self.ari.destroy_bridge(self.bridge_id)
            except Exception:
                pass
        redis_client.delete(f"call:{self.channel_id}")

    def _update_state(self):
        """Update call state in Redis."""
        redis_client.hset(f"call:{self.channel_id}", "state", self.state)


# =============================================================================
# WebSocket Event Handler
# =============================================================================

# Active call handlers
calls: dict[str, CallHandler] = {}
ari = ARIClient(ARI_URL, ARI_USER, ARI_PASS)


def on_message(ws, message):
    """Handle incoming WebSocket events from Asterisk."""
    try:
        event = json.loads(message)
        event_type = event.get("type", "unknown")
        channel = event.get("channel", {})
        channel_id = channel.get("id", "")

        if event_type == "StasisStart":
            # New call entered our application
            caller = channel.get("caller", {})
            caller_info = {
                "number": caller.get("number", "unknown"),
                "name": caller.get("name", "unknown"),
            }
            log.info(f"StasisStart: {channel_id} from {caller_info}")

            handler = CallHandler(ari, channel_id, caller_info)
            calls[channel_id] = handler

            # Start IVR in a separate thread to avoid blocking the event loop
            threading.Thread(target=handler.start, daemon=True).start()

        elif event_type == "StasisEnd":
            # Call left our application
            log.info(f"StasisEnd: {channel_id}")
            handler = calls.pop(channel_id, None)
            if handler:
                handler.cleanup()

        elif event_type == "ChannelDtmfReceived":
            # DTMF digit received
            digit = event.get("digit", "")
            handler = calls.get(channel_id)
            if handler:
                handler.handle_dtmf(digit)

        elif event_type == "PlaybackFinished":
            # Audio playback completed
            playback = event.get("playback", {})
            playback_id = playback.get("id", "")
            # Find which call this playback belongs to
            target_channel = playback.get("target_uri", "").replace("channel:", "")
            handler = calls.get(target_channel)
            if handler:
                handler.handle_playback_finished(playback_id)

        elif event_type == "ChannelDestroyed":
            # Channel was destroyed (hangup)
            handler = calls.pop(channel_id, None)
            if handler:
                handler.cleanup()

    except Exception as e:
        log.error(f"Error handling event: {e}", exc_info=True)


def on_error(ws, error):
    log.error(f"WebSocket error: {error}")


def on_close(ws, close_status_code, close_msg):
    log.warning(f"WebSocket closed: {close_status_code} - {close_msg}")


def on_open(ws):
    log.info("WebSocket connected to Asterisk ARI")


# =============================================================================
# Main
# =============================================================================

def main():
    """Connect to ARI WebSocket and handle events."""
    log.info(f"Starting ARI Auto-Attendant")
    log.info(f"ARI URL: {ARI_URL}")
    log.info(f"Application: {ARI_APP}")

    # Verify ARI is reachable
    try:
        info = ari.get("/asterisk/info")
        log.info(f"Connected to Asterisk {info.get('system', {}).get('version', 'unknown')}")
    except Exception as e:
        log.error(f"Cannot connect to ARI: {e}")
        sys.exit(1)

    # Build WebSocket URL
    ws_url = ARI_URL.replace("http://", "ws://").replace("https://", "wss://")
    ws_url = f"{ws_url}/ari/events?api_key={ARI_USER}:{ARI_PASS}&app={ARI_APP}"

    # Connect with auto-reconnect
    while True:
        try:
            ws = websocket.WebSocketApp(
                ws_url,
                on_open=on_open,
                on_message=on_message,
                on_error=on_error,
                on_close=on_close,
            )
            ws.run_forever(ping_interval=30, ping_timeout=10)
        except KeyboardInterrupt:
            log.info("Shutting down...")
            break
        except Exception as e:
            log.error(f"WebSocket connection failed: {e}")

        log.info("Reconnecting in 5 seconds...")
        time.sleep(5)


if __name__ == "__main__":
    main()
