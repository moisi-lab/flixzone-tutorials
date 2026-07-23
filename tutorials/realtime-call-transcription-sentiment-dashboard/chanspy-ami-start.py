#!/usr/bin/env python3
"""
Start ChanSpy-based transcription for a specific channel via AMI.
"""

import socket
import time


def ami_spy_channel(
    ami_host: str,
    ami_port: int,
    ami_user: str,
    ami_secret: str,
    target_channel: str,
):
    """Originate a ChanSpy channel to tap into a live call."""
    sock = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    sock.connect((ami_host, ami_port))
    sock.recv(1024)  # Welcome message

    # Login
    sock.send(
        f"Action: Login\r\n"
        f"Username: {ami_user}\r\n"
        f"Secret: {ami_secret}\r\n"
        f"\r\n".encode()
    )
    time.sleep(0.5)
    sock.recv(4096)

    # Originate ChanSpy
    spy_exten = f"spy-{target_channel}"
    sock.send(
        f"Action: Originate\r\n"
        f"Channel: Local/{spy_exten}@transcription-chanspy\r\n"
        f"Application: Wait\r\n"
        f"Data: 7200\r\n"
        f"Async: true\r\n"
        f"ActionID: spy-{int(time.time())}\r\n"
        f"\r\n".encode()
    )
    time.sleep(0.5)
    response = sock.recv(4096).decode()

    sock.send(b"Action: Logoff\r\n\r\n")
    sock.close()

    return response
