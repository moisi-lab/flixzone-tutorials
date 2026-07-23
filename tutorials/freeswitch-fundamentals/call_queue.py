#!/usr/bin/env python3
"""
call_queue.py
Simple call queue: callers hear hold music, agents dial in to take the next call.
Uses ESL inbound mode.
"""

import greenswitch
from collections import deque
from datetime import datetime
import threading


class CallQueue:
    def __init__(self, host='127.0.0.1', port=8021, password='YOUR_SECURE_ESL_PASSWORD'):
        self.conn = greenswitch.InboundESL(host=host, port=port, password=password)
        self.waiting_callers = deque()  # Queue of caller UUIDs
        self.available_agents = []       # List of agent UUIDs
        self.lock = threading.Lock()

    def connect(self):
        self.conn.connect()
        self.conn.send('event plain CHANNEL_ANSWER CHANNEL_HANGUP_COMPLETE')
        print(f"[{self._now()}] Queue system connected")

    def add_caller(self, uuid):
        """Add a caller to the queue and play hold music."""
        with self.lock:
            self.waiting_callers.append(uuid)
            # Play music on hold to the caller
            self.conn.send(
                f'api uuid_broadcast {uuid} '
                f'local_stream://moh both'
            )
            print(f"[{self._now()}] Caller {uuid} added to queue. "
                  f"Queue depth: {len(self.waiting_callers)}")
            self._try_connect()

    def add_agent(self, uuid):
        """Register an agent as available."""
        with self.lock:
            self.available_agents.append(uuid)
            print(f"[{self._now()}] Agent {uuid} available. "
                  f"Agents: {len(self.available_agents)}")
            self._try_connect()

    def _try_connect(self):
        """Try to bridge a waiting caller with an available agent."""
        if self.waiting_callers and self.available_agents:
            caller_uuid = self.waiting_callers.popleft()
            agent_uuid = self.available_agents.pop(0)

            # Bridge the two calls
            self.conn.send(
                f'api uuid_bridge {caller_uuid} {agent_uuid}'
            )
            print(
                f"[{self._now()}] CONNECTED: caller={caller_uuid} "
                f"agent={agent_uuid}"
            )

    def get_stats(self):
        """Return current queue statistics."""
        with self.lock:
            return {
                'waiting_callers': len(self.waiting_callers),
                'available_agents': len(self.available_agents),
                'timestamp': self._now()
            }

    def _now(self):
        return datetime.now().strftime('%Y-%m-%d %H:%M:%S')


if __name__ == '__main__':
    queue = CallQueue()
    queue.connect()
    # In production, callers and agents would be added via
    # dialplan outbound ESL or API calls
    print("Queue system running. Use ESL commands to add callers/agents.")
