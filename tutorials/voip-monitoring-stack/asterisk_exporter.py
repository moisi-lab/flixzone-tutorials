#!/usr/bin/env python3
"""
Asterisk/VoIP Prometheus Exporter
Queries Asterisk CLI + MySQL CDR database to expose VoIP metrics.
Runs on each monitored server, listens on :9101.

Metrics exposed:
  - asterisk_sip_peer_up/status/latency  (SIP peer health)
  - asterisk_active_calls/channels        (call volume)
  - asterisk_channels_by_codec            (codec distribution)
  - asterisk_rtp_packet_loss_percent      (RTP quality)
  - asterisk_rtp_jitter_ms               (RTP jitter)
  - asterisk_transcoding_channels         (transcoding detection)
  - asterisk_agents_logged_in/incall/paused/waiting  (agent states)
  - asterisk_agent_incall_duration_seconds  (zombie call detection)
  - asterisk_agent_pause_duration_seconds   (stuck pause detection)
  - asterisk_queue_depth                    (queue backlog)
  - asterisk_fail2ban_active_bans/total     (security)
  - asterisk_uptime_seconds                 (system health)
  - asterisk_confbridge_count               (conference count)
"""

import http.server
import subprocess
import re
import os
import mysql.connector
from mysql.connector import Error

LISTEN_PORT = int(os.environ.get("EXPORTER_PORT", 9101))
MYSQL_HOST = os.environ.get("MYSQL_HOST", "localhost")
MYSQL_USER = os.environ.get("MYSQL_USER", "cron")
MYSQL_PASS = os.environ.get("MYSQL_PASS", "YOUR_MYSQL_PASSWORD")
MYSQL_DB = os.environ.get("MYSQL_DB", "asterisk")
SERVER_LABEL = os.environ.get("SERVER_LABEL", "server1")


def run_ast_cmd(cmd):
    """Run an Asterisk CLI command and return output."""
    try:
        result = subprocess.run(
            ["asterisk", "-rx", cmd],
            capture_output=True, text=True, timeout=10
        )
        return result.stdout
    except Exception:
        return ""


def get_mysql_connection():
    """Get MySQL connection."""
    try:
        return mysql.connector.connect(
            host=MYSQL_HOST, user=MYSQL_USER,
            password=MYSQL_PASS, database=MYSQL_DB,
            connect_timeout=5
        )
    except Error:
        return None


def collect_sip_peers():
    """Parse 'sip show peers' for status and latency."""
    metrics = []
    output = run_ast_cmd("sip show peers")
    for line in output.splitlines():
        m = re.match(
            r'^(\S+)\s+(\d+\.\d+\.\d+\.\d+)\s+\S+\s+\S+\s+(\S+)\s+(\S+)',
            line
        )
        if m:
            peer = m.group(1).split('/')[0]
            status_str = m.group(3)
            latency_str = m.group(4)
            is_up = 1 if status_str == "OK" else 0
            metrics.append(
                f'asterisk_sip_peer_up{{server="{SERVER_LABEL}",'
                f'peer="{peer}"}} {is_up}'
            )
            metrics.append(
                f'asterisk_sip_peer_status{{server="{SERVER_LABEL}",'
                f'peer="{peer}",status="{status_str}"}} 1'
            )
            lat_match = re.search(r'(\d+)', latency_str)
            if lat_match:
                metrics.append(
                    f'asterisk_sip_peer_latency_ms{{server="{SERVER_LABEL}",'
                    f'peer="{peer}"}} {lat_match.group(1)}'
                )
    return metrics


def collect_channels():
    """Parse 'core show channels' for active call count and codec info."""
    metrics = []
    output = run_ast_cmd("core show channels")
    m = re.search(r'(\d+) active channel', output)
    channels = int(m.group(1)) if m else 0
    m2 = re.search(r'(\d+) active call', output)
    calls = int(m2.group(1)) if m2 else 0
    metrics.append(
        f'asterisk_active_channels{{server="{SERVER_LABEL}"}} {channels}'
    )
    metrics.append(
        f'asterisk_active_calls{{server="{SERVER_LABEL}"}} {calls}'
    )

    # Count codecs from channel stats
    codec_counts = {}
    stats_output = run_ast_cmd("sip show channelstats")
    for line in stats_output.splitlines():
        parts = line.split()
        if len(parts) >= 12:
            codec = parts[11] if len(parts) > 11 else "unknown"
            if codec in ("alaw", "ulaw", "g722", "g729", "gsm", "opus"):
                codec_counts[codec] = codec_counts.get(codec, 0) + 1
    for codec, count in codec_counts.items():
        metrics.append(
            f'asterisk_channels_by_codec{{server="{SERVER_LABEL}",'
            f'codec="{codec}"}} {count}'
        )
    return metrics


def collect_rtp_stats():
    """Parse 'sip show channelstats' for RTP quality metrics."""
    metrics = []
    output = run_ast_cmd("sip show channelstats")
    for line in output.splitlines():
        parts = line.split()
        if len(parts) >= 10 and parts[0] != "Peer":
            try:
                peer = parts[0]
                recv_loss_pct = (
                    float(parts[3].rstrip('%'))
                    if '%' in parts[3] else 0
                )
                recv_jitter = (
                    float(parts[4])
                    if parts[4].replace('.', '').isdigit() else 0
                )
                rtt = (
                    float(parts[7])
                    if len(parts) > 7
                    and parts[7].replace('.', '').isdigit()
                    else 0
                )
                metrics.append(
                    f'asterisk_rtp_packet_loss_percent'
                    f'{{server="{SERVER_LABEL}",peer="{peer}"}} '
                    f'{recv_loss_pct}'
                )
                metrics.append(
                    f'asterisk_rtp_jitter_ms'
                    f'{{server="{SERVER_LABEL}",peer="{peer}"}} '
                    f'{recv_jitter}'
                )
                if rtt > 0:
                    metrics.append(
                        f'asterisk_rtp_rtt_ms'
                        f'{{server="{SERVER_LABEL}",peer="{peer}"}} '
                        f'{rtt}'
                    )
            except (ValueError, IndexError):
                continue
    return metrics


def collect_uptime():
    """Get Asterisk uptime."""
    metrics = []
    output = run_ast_cmd("core show uptime seconds")
    m = re.search(r'System uptime:\s+(\d+)', output)
    if m:
        metrics.append(
            f'asterisk_uptime_seconds{{server="{SERVER_LABEL}"}} {m.group(1)}'
        )
    return metrics


def collect_confbridge():
    """Count active ConfBridge conferences."""
    metrics = []
    output = run_ast_cmd("confbridge list")
    count = 0
    for line in output.splitlines():
        if re.match(r'^\d+', line):
            count += 1
    metrics.append(
        f'asterisk_confbridge_count{{server="{SERVER_LABEL}"}} {count}'
    )
    return metrics


def collect_transcoding():
    """Detect active transcoding by inspecting channel read/write codecs."""
    metrics = []
    transcoding_count = 0

    output = run_ast_cmd("core show channels verbose")
    sip_channels = []
    for line in output.splitlines():
        m = re.match(r'^(SIP/\S+)', line)
        if m:
            sip_channels.append(m.group(1))

    for chan in sip_channels:
        ch_output = run_ast_cmd(f"core show channel {chan}")
        read_tc = False
        write_tc = False
        for ch_line in ch_output.splitlines():
            ch_line = ch_line.strip()
            if ch_line.startswith("ReadTranscode:") and "Yes" in ch_line:
                read_tc = True
            elif ch_line.startswith("WriteTranscode:") and "Yes" in ch_line:
                write_tc = True
        if read_tc or write_tc:
            transcoding_count += 1

    metrics.append(
        f'asterisk_transcoding_channels{{server="{SERVER_LABEL}"}} '
        f'{transcoding_count}'
    )
    return metrics


def collect_agents():
    """Query MySQL for agent states (ViciDial-specific, adapt for your PBX)."""
    metrics = []
    conn = get_mysql_connection()
    if not conn:
        return metrics
    try:
        cursor = conn.cursor(dictionary=True)

        # Agent counts by status
        cursor.execute("""
            SELECT status, COUNT(*) as cnt
            FROM vicidial_live_agents
            WHERE server_ip != ''
            GROUP BY status
        """)
        logged_in = incall = paused = waiting = 0
        for row in cursor.fetchall():
            s, c = row['status'], row['cnt']
            logged_in += c
            if s == 'INCALL':
                incall = c
            elif s == 'PAUSED':
                paused = c
            elif s in ('READY', 'CLOSER'):
                waiting += c

        metrics.append(
            f'asterisk_agents_logged_in{{server="{SERVER_LABEL}"}} {logged_in}'
        )
        metrics.append(
            f'asterisk_agents_incall{{server="{SERVER_LABEL}"}} {incall}'
        )
        metrics.append(
            f'asterisk_agents_paused{{server="{SERVER_LABEL}"}} {paused}'
        )
        metrics.append(
            f'asterisk_agents_waiting{{server="{SERVER_LABEL}"}} {waiting}'
        )

        # Per-agent status with duration (for zombie/stuck detection)
        cursor.execute("""
            SELECT user, status, pause_code,
                   TIMESTAMPDIFF(SECOND, last_state_change, NOW())
                     as state_duration
            FROM vicidial_live_agents
            WHERE server_ip != ''
        """)
        for row in cursor.fetchall():
            user = row['user']
            status = row['status']
            duration = row['state_duration'] or 0
            if status == 'INCALL':
                metrics.append(
                    f'asterisk_agent_incall_duration_seconds'
                    f'{{server="{SERVER_LABEL}",agent="{user}"}} {duration}'
                )
            elif status == 'PAUSED':
                metrics.append(
                    f'asterisk_agent_pause_duration_seconds'
                    f'{{server="{SERVER_LABEL}",agent="{user}"}} {duration}'
                )

        # Queue depth by campaign/ingroup
        cursor.execute("""
            SELECT campaign_id, COUNT(*) as cnt
            FROM vicidial_auto_calls
            WHERE status = 'LIVE'
            GROUP BY campaign_id
        """)
        for row in cursor.fetchall():
            metrics.append(
                f'asterisk_queue_depth{{server="{SERVER_LABEL}",'
                f'ingroup="{row["campaign_id"]}"}} {row["cnt"]}'
            )

        cursor.close()
    except Exception:
        pass
    finally:
        try:
            conn.close()
        except Exception:
            pass
    return metrics


def collect_fail2ban():
    """Parse fail2ban-client for ban counts."""
    metrics = []
    try:
        result = subprocess.run(
            ["fail2ban-client", "status"],
            capture_output=True, text=True, timeout=5
        )
        jails = re.findall(r'Jail list:\s*(.*)', result.stdout)
        if jails:
            for jail in jails[0].split(','):
                jail = jail.strip()
                if not jail:
                    continue
                jr = subprocess.run(
                    ["fail2ban-client", "status", jail],
                    capture_output=True, text=True, timeout=5
                )
                banned = re.search(
                    r'Currently banned:\s+(\d+)', jr.stdout
                )
                total = re.search(
                    r'Total banned:\s+(\d+)', jr.stdout
                )
                if banned:
                    metrics.append(
                        f'asterisk_fail2ban_active_bans'
                        f'{{server="{SERVER_LABEL}",jail="{jail}"}} '
                        f'{banned.group(1)}'
                    )
                if total:
                    metrics.append(
                        f'asterisk_fail2ban_bans_total'
                        f'{{server="{SERVER_LABEL}",jail="{jail}"}} '
                        f'{total.group(1)}'
                    )
    except Exception:
        pass
    return metrics


def collect_all():
    """Collect all metrics and return Prometheus text format."""
    lines = [
        "# HELP asterisk_sip_peer_up SIP peer reachability (1=up, 0=down)",
        "# TYPE asterisk_sip_peer_up gauge",
        "# HELP asterisk_sip_peer_latency_ms SIP peer qualify latency in ms",
        "# TYPE asterisk_sip_peer_latency_ms gauge",
        "# HELP asterisk_active_calls Number of active calls",
        "# TYPE asterisk_active_calls gauge",
        "# HELP asterisk_active_channels Number of active channels",
        "# TYPE asterisk_active_channels gauge",
        "# HELP asterisk_agents_logged_in Number of agents logged in",
        "# TYPE asterisk_agents_logged_in gauge",
        "# HELP asterisk_agents_incall Number of agents in call",
        "# TYPE asterisk_agents_incall gauge",
        "# HELP asterisk_agents_paused Number of agents paused",
        "# TYPE asterisk_agents_paused gauge",
        "# HELP asterisk_queue_depth Calls waiting in queue per ingroup",
        "# TYPE asterisk_queue_depth gauge",
        "# HELP asterisk_fail2ban_active_bans Current fail2ban active bans",
        "# TYPE asterisk_fail2ban_active_bans gauge",
        "# HELP asterisk_fail2ban_bans_total Total fail2ban bans",
        "# TYPE asterisk_fail2ban_bans_total counter",
        "# HELP asterisk_uptime_seconds Asterisk system uptime",
        "# TYPE asterisk_uptime_seconds gauge",
        "# HELP asterisk_confbridge_count Active ConfBridge conferences",
        "# TYPE asterisk_confbridge_count gauge",
        "# HELP asterisk_rtp_packet_loss_percent RTP packet loss percentage",
        "# TYPE asterisk_rtp_packet_loss_percent gauge",
        "# HELP asterisk_rtp_jitter_ms RTP jitter in ms",
        "# TYPE asterisk_rtp_jitter_ms gauge",
        "# HELP asterisk_transcoding_channels Channels actively transcoding",
        "# TYPE asterisk_transcoding_channels gauge",
        "",
    ]
    lines.extend(collect_sip_peers())
    lines.extend(collect_channels())
    lines.extend(collect_rtp_stats())
    lines.extend(collect_uptime())
    lines.extend(collect_confbridge())
    lines.extend(collect_agents())
    lines.extend(collect_fail2ban())
    lines.extend(collect_transcoding())
    return "\n".join(lines) + "\n"


class MetricsHandler(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path == "/metrics":
            body = collect_all()
            self.send_response(200)
            self.send_header("Content-Type", "text/plain; charset=utf-8")
            self.end_headers()
            self.wfile.write(body.encode())
        else:
            self.send_response(200)
            self.send_header("Content-Type", "text/html")
            self.end_headers()
            self.wfile.write(b"<a href='/metrics'>Metrics</a>")

    def log_message(self, format, *args):
        pass  # Suppress request logging


if __name__ == "__main__":
    server = http.server.HTTPServer(("0.0.0.0", LISTEN_PORT), MetricsHandler)
    print(f"asterisk_exporter listening on :{LISTEN_PORT}")
    server.serve_forever()
