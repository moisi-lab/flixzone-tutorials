#!/usr/bin/env python3
"""
Bulk softphone config generator.
Reads extensions.csv and produces one config file per extension.
Supports tSIP (JSON) and MicroSIP (INI) output formats.

Usage:
    python3 generate_configs.py --format tsip --output ./configs/
    python3 generate_configs.py --format microsip --output ./configs/
"""

import csv
import json
import os
import argparse
import shutil
from pathlib import Path


# ============================================================
# CONFIGURATION - Edit these values for your environment
# ============================================================
SIP_SERVER = "sip.example.com"       # Your Asterisk/SIP server IP or hostname
PRIMARY_CODEC = "PCMA"               # PCMA = a-law (EU/UK), PCMU = u-law (NA)
SECONDARY_CODEC = "PCMU"             # Fallback codec
SRTP_MODE = "disabled"               # disabled | optional | mandatory
EVENT_URL = "http://monitor.example.com:8090"  # FastAPI event receiver URL
# ============================================================


def load_tsip_template():
    """Return the tSIP JSON config as a Python dict."""
    return {
        "info": "ViciPhone locked config - generated automatically",
        "Accounts": [
            {
                "reg_server": SIP_SERVER,
                "reg_user": "",
                "reg_password": "",
                "reg_expires": 120,
                "transport": "UDP",
                "auth_user": "",
                "display_name": "",
                "stun_server": "",
                "outbound_proxy": "",
                "audio_codecs": [
                    {"name": PRIMARY_CODEC, "enabled": True},
                    {"name": SECONDARY_CODEC, "enabled": True},
                    {"name": "GSM", "enabled": False},
                    {"name": "speex/8000", "enabled": False},
                    {"name": "G.722", "enabled": False},
                    {"name": "opus/48000", "enabled": False},
                ],
                "ptime": 20,
                "answer_any": 0,
                "auto_answer": 1,
                "auto_answer_code": 200,
                "auto_answer_delay_ms": 0,
                "auto_answer_play_ring": 0,
            }
        ],
        "uaConf": {
            "local_port": 0,
            "rtp_port_min": 10000,
            "rtp_port_max": 10100,
            "log_messages": 0,
            "srtp": SRTP_MODE,
        },
        "frmMain": {
            "hide_settings": True,
            "hide_view": True,
            "hide_tools": True,
            "hide_help": False,
            "always_on_top": False,
            "start_minimized_to_tray": False,
            "show_when_answering": True,
            "hide_main_menu": True,
            "hide_statusbar": False,
            "hide_dialpad": True,
        },
        "Logging": {
            "log_to_file": True,
            "log_flush": True,
            "max_file_size_kb": 1024,
            "log_rotate": 3,
        },
        "Events": {
            "on_registration_state": f"{EVENT_URL}/event/registration",
            "on_call_state": f"{EVENT_URL}/event/call",
        },
    }


def generate_tsip_config(extension, password, agent_name):
    """Generate a tSIP JSON config for one extension."""
    config = load_tsip_template()
    account = config["Accounts"][0]
    account["reg_user"] = extension
    account["auth_user"] = extension
    account["reg_password"] = password
    account["display_name"] = f"{agent_name} ({extension})"
    return json.dumps(config, indent=2)


def generate_microsip_config(extension, password, agent_name):
    """Generate a MicroSIP INI config for one extension."""
    return f"""[Settings]
sipServer={SIP_SERVER}
sipUser={extension}
sipPassword={password}
sipAuthID={extension}
sipDisplayName={agent_name} ({extension})
sipTransport=udp
sipPort=5060

audioCodecs={PRIMARY_CODEC} {SECONDARY_CODEC}
volumeRing=100
volumeOutput=100
volumeInput=100

autoAnswer=1
autoAnswerDelay=0
autoAnswerPlayBeep=0

enableSRTP={SRTP_MODE}

disableSettings=1
disableAccountEdit=1
singleMode=1

localPort=0
rtpPortMin=10000
rtpPortMax=10100
enableSTUN=0
enableICE=0

enableLog=1
logFile=viciphone_{extension}.log
bringToFrontOnIncoming=1
enableAutostart=1
"""


def main():
    parser = argparse.ArgumentParser(
        description="Generate per-extension softphone configs"
    )
    parser.add_argument(
        "--format",
        choices=["tsip", "microsip"],
        required=True,
        help="Output format: tsip (JSON) or microsip (INI)",
    )
    parser.add_argument(
        "--output",
        default="./configs",
        help="Output directory (default: ./configs)",
    )
    parser.add_argument(
        "--csv",
        default="extensions.csv",
        help="Path to extensions CSV file",
    )
    args = parser.parse_args()

    output_dir = Path(args.output)
    output_dir.mkdir(parents=True, exist_ok=True)

    generated = 0
    with open(args.csv, newline="") as csvfile:
        reader = csv.DictReader(csvfile)
        for row in reader:
            ext = row["extension"]
            pwd = row["password"]
            name = row.get("agent_name", f"Agent {ext}")

            if args.format == "tsip":
                content = generate_tsip_config(ext, pwd, name)
                filename = f"tSIP_{ext}.json"
            else:
                content = generate_microsip_config(ext, pwd, name)
                filename = f"microsip_{ext}.ini"

            filepath = output_dir / filename
            filepath.write_text(content, encoding="utf-8")
            generated += 1
            print(f"  Generated: {filepath}")

    print(f"\nDone. {generated} config files written to {output_dir}/")
    print(f"Format: {args.format}")
    print(f"SIP server: {SIP_SERVER}")
    print(f"Codecs: {PRIMARY_CODEC} / {SECONDARY_CODEC}")


if __name__ == "__main__":
    main()
