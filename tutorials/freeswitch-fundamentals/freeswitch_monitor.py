#!/usr/bin/env python3
"""
freeswitch_monitor.py
Monitor FreeSWITCH events via ESL (inbound mode).
Logs call activity and tracks concurrent calls.
"""

import greenswitch
import json
from datetime import datetime


class FreeSWITCHMonitor:
    def __init__(self, host='127.0.0.1', port=8021, password='YOUR_SECURE_ESL_PASSWORD'):
        self.host = host
        self.port = port
        self.password = password
        self.active_calls = {}
        self.conn = None

    def connect(self):
        """Establish ESL connection."""
        self.conn = greenswitch.InboundESL(
            host=self.host,
            port=self.port,
            password=self.password
        )
        self.conn.connect()
        print(f"[{self._now()}] Connected to FreeSWITCH at {self.host}:{self.port}")

    def subscribe_events(self):
        """Subscribe to call-related events."""
        # Subscribe to specific events
        self.conn.send(
            'event plain CHANNEL_CREATE CHANNEL_ANSWER '
            'CHANNEL_HANGUP_COMPLETE DTMF CODEC'
        )

        # Register event handlers
        self.conn.register_handle('CHANNEL_CREATE', self._on_channel_create)
        self.conn.register_handle('CHANNEL_ANSWER', self._on_channel_answer)
        self.conn.register_handle('CHANNEL_HANGUP_COMPLETE', self._on_channel_hangup)
        self.conn.register_handle('DTMF', self._on_dtmf)

    def _on_channel_create(self, event):
        """Called when a new channel is created."""
        uuid = event.headers.get('Unique-ID', 'unknown')
        caller = event.headers.get('Caller-Caller-ID-Number', 'unknown')
        dest = event.headers.get('Caller-Destination-Number', 'unknown')
        direction = event.headers.get('Call-Direction', 'unknown')

        self.active_calls[uuid] = {
            'caller': caller,
            'destination': dest,
            'direction': direction,
            'created': datetime.now(),
            'state': 'ringing'
        }
        print(f"[{self._now()}] NEW CALL: {caller} -> {dest} ({direction}) UUID={uuid}")
        print(f"  Active calls: {len(self.active_calls)}")

    def _on_channel_answer(self, event):
        """Called when a channel is answered."""
        uuid = event.headers.get('Unique-ID', 'unknown')
        if uuid in self.active_calls:
            self.active_calls[uuid]['state'] = 'answered'
            caller = self.active_calls[uuid]['caller']
            dest = self.active_calls[uuid]['destination']
            print(f"[{self._now()}] ANSWERED: {caller} -> {dest} UUID={uuid}")

    def _on_channel_hangup(self, event):
        """Called when a channel hangs up."""
        uuid = event.headers.get('Unique-ID', 'unknown')
        cause = event.headers.get('Hangup-Cause', 'unknown')
        duration = event.headers.get('variable_billsec', '0')

        if uuid in self.active_calls:
            call = self.active_calls.pop(uuid)
            print(
                f"[{self._now()}] HANGUP: {call['caller']} -> {call['destination']} "
                f"Duration={duration}s Cause={cause} UUID={uuid}"
            )
            print(f"  Active calls: {len(self.active_calls)}")

    def _on_dtmf(self, event):
        """Called when DTMF is received."""
        uuid = event.headers.get('Unique-ID', 'unknown')
        digit = event.headers.get('DTMF-Digit', '?')
        print(f"[{self._now()}] DTMF: digit={digit} UUID={uuid}")

    def run_api(self, command):
        """Execute an API command and return the result."""
        result = self.conn.send(f'api {command}')
        return result.data if result else None

    def originate_call(self, endpoint, app='&park()'):
        """Place a new call."""
        cmd = f'api originate {endpoint} {app}'
        result = self.conn.send(cmd)
        print(f"[{self._now()}] Originate result: {result.data if result else 'failed'}")
        return result

    def _now(self):
        return datetime.now().strftime('%Y-%m-%d %H:%M:%S')

    def run(self):
        """Main event loop."""
        self.connect()
        self.subscribe_events()
        print(f"[{self._now()}] Listening for events... (Ctrl+C to stop)")

        # Get initial status
        status = self.run_api('status')
        if status:
            print(f"\n--- FreeSWITCH Status ---\n{status}\n")

        try:
            # This blocks and processes events
            self.conn.process_events()
        except KeyboardInterrupt:
            print(f"\n[{self._now()}] Shutting down...")


if __name__ == '__main__':
    monitor = FreeSWITCHMonitor(
        host='127.0.0.1',
        port=8021,
        password='YOUR_SECURE_ESL_PASSWORD'
    )
    monitor.run()
