#!/usr/bin/env python3
"""
augment_data.py
Augment AMD training data with realistic audio variations.
"""

import os
import random
import subprocess
from pathlib import Path

INPUT_DIR = '/opt/amd-service/data/labeled'
OUTPUT_DIR = '/opt/amd-service/data/augmented'
SAMPLE_RATE = 16000


def augment_speed(input_path, output_path, factor):
    """Change playback speed (simulates different speaking rates)."""
    cmd = [
        'sox', input_path, output_path,
        'speed', str(factor),
        'rate', str(SAMPLE_RATE)
    ]
    subprocess.run(cmd, capture_output=True, timeout=30)


def augment_noise(input_path, output_path, noise_level=0.005):
    """Add white noise (simulates line noise)."""
    # Generate noise file first, then mix
    duration_cmd = ['soxi', '-D', input_path]
    result = subprocess.run(duration_cmd, capture_output=True, text=True, timeout=10)
    duration = float(result.stdout.strip())

    noise_path = output_path + '.noise.wav'
    cmd_noise = [
        'sox', '-n', '-r', str(SAMPLE_RATE), '-c', '1', noise_path,
        'synth', str(duration), 'whitenoise',
        'vol', str(noise_level)
    ]
    subprocess.run(cmd_noise, capture_output=True, timeout=30)

    cmd_mix = [
        'sox', '-m', input_path, noise_path, output_path
    ]
    subprocess.run(cmd_mix, capture_output=True, timeout=30)

    # Cleanup noise file
    if os.path.exists(noise_path):
        os.remove(noise_path)


def augment_volume(input_path, output_path, db_change):
    """Change volume (simulates different phone volumes)."""
    cmd = [
        'sox', input_path, output_path,
        'vol', f'{db_change}dB'
    ]
    subprocess.run(cmd, capture_output=True, timeout=30)


def augment_telephone_filter(input_path, output_path):
    """Apply telephone bandpass filter (300-3400 Hz)."""
    cmd = [
        'sox', input_path, output_path,
        'sinc', '300-3400'
    ]
    subprocess.run(cmd, capture_output=True, timeout=30)


def main():
    for label in ['human', 'machine']:
        input_dir = os.path.join(INPUT_DIR, label)
        output_dir = os.path.join(OUTPUT_DIR, label)
        os.makedirs(output_dir, exist_ok=True)

        files = [f for f in os.listdir(input_dir) if f.endswith('.wav')]
        print(f"Augmenting {len(files)} {label} samples...")

        # Copy originals
        for f in files:
            src = os.path.join(input_dir, f)
            dst = os.path.join(output_dir, f)
            subprocess.run(['cp', src, dst], capture_output=True)

        # Generate augmented versions
        for f in files:
            src = os.path.join(input_dir, f)
            base = f.replace('.wav', '')

            # Speed variations (0.9x and 1.1x)
            augment_speed(src, os.path.join(output_dir, f'{base}_slow.wav'), 0.9)
            augment_speed(src, os.path.join(output_dir, f'{base}_fast.wav'), 1.1)

            # Noise addition
            augment_noise(src, os.path.join(output_dir, f'{base}_noisy.wav'), 0.003)

            # Volume variations
            augment_volume(src, os.path.join(output_dir, f'{base}_quiet.wav'), -6)
            augment_volume(src, os.path.join(output_dir, f'{base}_loud.wav'), 3)

            # Telephone filter (if original was higher quality)
            augment_telephone_filter(
                src, os.path.join(output_dir, f'{base}_phone.wav')
            )

        augmented_count = len(os.listdir(output_dir))
        print(f"  {label}: {len(files)} originals → {augmented_count} total samples")


if __name__ == '__main__':
    main()
