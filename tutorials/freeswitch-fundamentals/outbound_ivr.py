#!/usr/bin/env python3
"""
outbound_ivr.py
Simple outbound ESL IVR server.
FreeSWITCH connects to this app for call handling.
"""

import socket
import threading


def handle_call(client_socket, addr):
    """Handle one incoming ESL connection (one call)."""
    print(f"New call connection from {addr}")

    # Read the initial connect message
    data = client_socket.recv(65536).decode()

    # Send connect command
    client_socket.sendall(b'connect\n\n')
    data = client_socket.recv(65536).decode()

    # Parse caller info from headers
    headers = {}
    for line in data.split('\n'):
        if ':' in line:
            key, value = line.split(':', 1)
            headers[key.strip()] = value.strip()

    caller = headers.get('Caller-Caller-ID-Number', 'unknown')
    dest = headers.get('Caller-Destination-Number', 'unknown')
    uuid = headers.get('Unique-ID', 'unknown')

    print(f"Call from {caller} to {dest} (UUID: {uuid})")

    # Answer the call
    send_command(client_socket, 'answer')

    # Play a greeting
    send_command(client_socket, 'playback /var/lib/freeswitch/sounds/ivr/ivr-welcome.wav')

    # Collect digits
    send_command(
        client_socket,
        'play_and_get_digits 1 1 3 10000 # '
        '/var/lib/freeswitch/sounds/ivr/ivr-please_make_selection.wav '
        '/var/lib/freeswitch/sounds/ivr/ivr-that_was_an_invalid_entry.wav '
        'selection \\d 10000'
    )

    # Read the response to get the collected digit
    # (In production, parse CHANNEL_EXECUTE_COMPLETE events)

    # Transfer based on selection
    send_command(client_socket, 'transfer 1001 XML default')

    client_socket.close()


def send_command(sock, command):
    """Send an ESL command."""
    msg = f'sendmsg\ncall-command: execute\nexecute-app-name: {command}\n\n'
    sock.sendall(msg.encode())
    # Read response
    try:
        return sock.recv(65536).decode()
    except Exception:
        return ''


def main():
    server = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    server.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    server.bind(('127.0.0.1', 9090))
    server.listen(50)
    print("Outbound ESL server listening on 127.0.0.1:9090")

    while True:
        client, addr = server.accept()
        thread = threading.Thread(target=handle_call, args=(client, addr))
        thread.daemon = True
        thread.start()


if __name__ == '__main__':
    main()
