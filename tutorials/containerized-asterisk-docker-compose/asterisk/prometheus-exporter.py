#!/usr/bin/env python3
"""
Asterisk Prometheus Exporter (sidecar)
Exposes Asterisk metrics at :9200/metrics

Connects to Asterisk via AMI (local socket or TCP).
"""

import http.server
import os
import re
import socket
import time

AMI_HOST = os.getenv("AMI_HOST", "127.0.0.1")
AMI_PORT = int(os.getenv("AMI_PORT", "5038"))
AMI_USER = os.getenv("AMI_USERNAME", "ami_admin")
AMI_PASS = os.getenv("AMI_PASSWORD", "")
LISTEN_PORT = int(os.getenv("EXPORTER_PORT", "9200"))


def ami_command(action: str, **kwargs) -> str:
    """Send an AMI command and return the response."""
    try:
        sock = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
        sock.settimeout(5)
        sock.connect((AMI_HOST, AMI_PORT))

        # Read banner
        sock.recv(4096)

        # Login
        login = f"Action: Login\r\nUsername: {AMI_USER}\r\nSecret: {AMI_PASS}\r\n\r\n"
        sock.send(login.encode())
        sock.recv(4096)

        # Send command
        cmd = f"Action: {action}\r\n"
        for k, v in kwargs.items():
            cmd += f"{k}: {v}\r\n"
        cmd += "\r\n"
        sock.send(cmd.encode())

        # Read response (with timeout)
        response = b""
        while True:
            try:
                data = sock.recv(4096)
                if not data:
                    break
                response += data
                if b"\r\n\r\n" in data:
                    break
            except socket.timeout:
                break

        # Logoff
        sock.send(b"Action: Logoff\r\n\r\n")
        sock.close()
        return response.decode("utf-8", errors="replace")
    except Exception as e:
        return f"Error: {e}"


def collect_metrics() -> str:
    """Collect all metrics and return Prometheus text format."""
    lines = []

    # ---- Active channels ----
    resp = ami_command("Command", Command="core show channels count")
    match = re.search(r"(\d+) active channel", resp)
    channels = int(match.group(1)) if match else 0
    match2 = re.search(r"(\d+) active call", resp)
    calls = int(match2.group(1)) if match2 else 0

    lines.append("# HELP asterisk_active_channels Number of active channels")
    lines.append("# TYPE asterisk_active_channels gauge")
    lines.append(f"asterisk_active_channels {channels}")
    lines.append("# HELP asterisk_active_calls Number of active calls")
    lines.append("# TYPE asterisk_active_calls gauge")
    lines.append(f"asterisk_active_calls {calls}")

    # ---- PJSIP endpoints ----
    resp = ami_command("Command", Command="pjsip show endpoints")
    available = len(re.findall(r"Avail\b", resp))
    unavailable = len(re.findall(r"Unavail\b", resp))

    lines.append("# HELP asterisk_pjsip_endpoints_available Available PJSIP endpoints")
    lines.append("# TYPE asterisk_pjsip_endpoints_available gauge")
    lines.append(f"asterisk_pjsip_endpoints_available {available}")
    lines.append("# HELP asterisk_pjsip_endpoints_unavailable Unavailable PJSIP endpoints")
    lines.append("# TYPE asterisk_pjsip_endpoints_unavailable gauge")
    lines.append(f"asterisk_pjsip_endpoints_unavailable {unavailable}")

    # ---- Uptime ----
    resp = ami_command("Command", Command="core show uptime seconds")
    match = re.search(r"System uptime:\s+(\d+)", resp)
    uptime = int(match.group(1)) if match else 0
    match2 = re.search(r"Last reload:\s+(\d+)", resp)
    reload_time = int(match2.group(1)) if match2 else 0

    lines.append("# HELP asterisk_uptime_seconds System uptime in seconds")
    lines.append("# TYPE asterisk_uptime_seconds gauge")
    lines.append(f"asterisk_uptime_seconds {uptime}")

    # ---- SIP registrations ----
    resp = ami_command("Command", Command="pjsip show registrations")
    registered = len(re.findall(r"Registered\b", resp))
    unregistered = len(re.findall(r"Unregistered\b", resp))

    lines.append("# HELP asterisk_pjsip_registrations_registered Registered trunk count")
    lines.append("# TYPE asterisk_pjsip_registrations_registered gauge")
    lines.append(f"asterisk_pjsip_registrations_registered {registered}")
    lines.append("# HELP asterisk_pjsip_registrations_unregistered Unregistered trunk count")
    lines.append("# TYPE asterisk_pjsip_registrations_unregistered gauge")
    lines.append(f"asterisk_pjsip_registrations_unregistered {unregistered}")

    # ---- ConfBridge conferences ----
    resp = ami_command("Command", Command="confbridge list")
    conferences = len(re.findall(r"Conference\s+\d+", resp))

    lines.append("# HELP asterisk_confbridge_active Active conference rooms")
    lines.append("# TYPE asterisk_confbridge_active gauge")
    lines.append(f"asterisk_confbridge_active {conferences}")

    return "\n".join(lines) + "\n"


class MetricsHandler(http.server.BaseHTTPRequestHandler):
    """HTTP handler for /metrics endpoint."""

    def do_GET(self):
        if self.path == "/metrics":
            metrics = collect_metrics()
            self.send_response(200)
            self.send_header("Content-Type", "text/plain; version=0.0.4")
            self.end_headers()
            self.wfile.write(metrics.encode())
        elif self.path == "/health":
            self.send_response(200)
            self.end_headers()
            self.wfile.write(b"OK\n")
        else:
            self.send_response(404)
            self.end_headers()

    def log_message(self, format, *args):
        pass  # Suppress access logs


if __name__ == "__main__":
    print(f"Asterisk Prometheus Exporter listening on :{LISTEN_PORT}")
    server = http.server.HTTPServer(("0.0.0.0", LISTEN_PORT), MetricsHandler)
    server.serve_forever()
