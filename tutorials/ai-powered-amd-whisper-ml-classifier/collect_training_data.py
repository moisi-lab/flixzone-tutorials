#!/usr/bin/env python3
"""
collect_training_data.py
Extract first 5 seconds from ViciDial recordings for AMD training.
"""

import os
import sys
import subprocess
import csv
import mysql.connector
from pathlib import Path

# Configuration
DB_CONFIG = {
    'host': 'YOUR_SERVER_IP',
    'port': 3306,
    'user': 'report_cron',
    'password': 'YOUR_DB_PASSWORD',
    'database': 'asterisk',
    'connect_timeout': 10,
}

RECORDING_BASE_PATH = '/var/spool/asterisk/monitorDONE'  # Adjust for your server
OUTPUT_DIR = '/opt/amd-service/data/labeled'
CLIP_DURATION = 5  # seconds
SAMPLE_RATE = 16000  # Whisper expects 16kHz
MIN_SAMPLES_PER_CLASS = 500


def get_training_candidates(cursor, status_list, label, limit=1000):
    """Query ViciDial for calls with known outcomes."""
    statuses = ','.join(f"'{s}'" for s in status_list)
    query = f"""
        SELECT
            vl.uniqueid,
            vl.phone_number,
            vl.call_date,
            vl.status,
            vl.length_in_sec,
            vr.recording_id,
            vr.filename,
            vr.location
        FROM vicidial_log vl
        JOIN recording_log vr ON vr.vicidial_id = vl.uniqueid
        WHERE vl.call_date >= DATE_SUB(NOW(), INTERVAL 90 DAY)
          AND vl.status IN ({statuses})
          AND vl.length_in_sec >= 5
          AND vr.filename IS NOT NULL
          AND vr.length_in_sec > 3
        ORDER BY RAND()
        LIMIT {limit}
    """
    cursor.execute(query)
    results = cursor.fetchall()
    print(f"  Found {len(results)} {label} candidates")
    return results


def extract_clip(input_path, output_path, duration=5):
    """Extract first N seconds from a recording, convert to 16kHz mono WAV."""
    cmd = [
        'ffmpeg', '-y',
        '-i', input_path,
        '-t', str(duration),
        '-ar', str(SAMPLE_RATE),
        '-ac', '1',           # mono
        '-acodec', 'pcm_s16le',
        output_path
    ]
    try:
        result = subprocess.run(
            cmd, capture_output=True, timeout=30, text=True
        )
        if result.returncode != 0:
            return False
        # Verify output file exists and has content
        if os.path.exists(output_path) and os.path.getsize(output_path) > 1000:
            return True
        return False
    except (subprocess.TimeoutExpired, Exception) as e:
        print(f"    Error extracting {input_path}: {e}")
        return False


def find_recording_file(filename, location):
    """Locate the actual recording file on disk."""
    # ViciDial stores recordings in various locations
    search_paths = [
        location,  # Full path from recording_log
        os.path.join(RECORDING_BASE_PATH, filename),
        os.path.join(RECORDING_BASE_PATH, f"{filename}.wav"),
        os.path.join(RECORDING_BASE_PATH, f"{filename}.mp3"),
        os.path.join(RECORDING_BASE_PATH, f"{filename}.gsm"),
    ]

    for path in search_paths:
        if path and os.path.isfile(path):
            return path
    return None


def main():
    # Create output directories
    os.makedirs(f"{OUTPUT_DIR}/human", exist_ok=True)
    os.makedirs(f"{OUTPUT_DIR}/machine", exist_ok=True)

    # Connect to database
    print("Connecting to ViciDial database...")
    conn = mysql.connector.connect(**DB_CONFIG)
    cursor = conn.cursor(dictionary=True)

    # Define status codes for each class
    human_statuses = ['SALE', 'CALLBK', 'NI', 'XFER', 'A', 'B', 'CB', 'DNC', 'N', 'NP']
    machine_statuses = ['AA', 'AM', 'AL', 'ADC', 'AMVM', 'VM']

    manifest = []  # Track all extracted clips

    for label, statuses in [('human', human_statuses), ('machine', machine_statuses)]:
        print(f"\nCollecting {label} samples...")
        candidates = get_training_candidates(cursor, statuses, label, limit=1500)

        extracted = 0
        for row in candidates:
            if extracted >= MIN_SAMPLES_PER_CLASS * 2:  # Collect extra for validation
                break

            # Find the recording file
            recording_path = find_recording_file(
                row['filename'], row.get('location', '')
            )
            if not recording_path:
                continue

            # Extract clip
            output_filename = f"{label}_{row['uniqueid']}_{row['recording_id']}.wav"
            output_path = os.path.join(OUTPUT_DIR, label, output_filename)

            if extract_clip(recording_path, output_path, CLIP_DURATION):
                extracted += 1
                manifest.append({
                    'filename': output_filename,
                    'label': label,
                    'uniqueid': row['uniqueid'],
                    'phone_number': row['phone_number'],
                    'status': row['status'],
                    'original_file': recording_path,
                })
                if extracted % 50 == 0:
                    print(f"  Extracted {extracted} {label} clips...")

        print(f"  Total {label} clips extracted: {extracted}")

    # Save manifest
    manifest_path = os.path.join(OUTPUT_DIR, 'manifest.csv')
    with open(manifest_path, 'w', newline='') as f:
        writer = csv.DictWriter(f, fieldnames=manifest[0].keys())
        writer.writeheader()
        writer.writerows(manifest)

    print(f"\nManifest saved to {manifest_path}")
    print(f"Total clips: {len(manifest)}")

    cursor.close()
    conn.close()


if __name__ == '__main__':
    main()
