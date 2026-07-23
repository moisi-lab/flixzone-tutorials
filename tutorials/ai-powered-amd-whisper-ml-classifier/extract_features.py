#!/usr/bin/env python3
"""
extract_features.py
Extract text and audio features from labeled AMD training clips using Whisper.
"""

import os
import sys
import json
import csv
import re
import time
import wave
import struct
import math
from pathlib import Path
from faster_whisper import WhisperModel

# Configuration
DATA_DIR = '/opt/amd-service/data/augmented'  # or 'labeled' if no augmentation
FEATURES_DIR = '/opt/amd-service/data/features'
WHISPER_MODEL = 'base'  # Use same model you'll deploy with
WHISPER_DEVICE = 'cpu'
WHISPER_COMPUTE = 'int8'

# Known phrases for feature engineering
MACHINE_PHRASES = [
    'leave a message', 'leave your message', 'after the tone',
    'after the beep', 'not available', 'unavailable',
    'cannot take your call', 'can\'t take your call',
    'please leave', 'reached the voicemail', 'voicemail',
    'mailbox', 'press 1', 'press 2', 'press one', 'press two',
    'office hours', 'business hours', 'currently closed',
    'your call is important', 'please hold',
    'record your message', 'leave your name',
    'we will get back', 'we\'ll get back',
    'at the tone', 'not in right now', 'not here right now',
    'this is the voicemail', 'reached the mailbox',
    'number you have dialed', 'number you have called',
    'is not available', 'person you are calling',
]

HUMAN_PHRASES = [
    'hello', 'hi', 'yes', 'yeah', 'hey',
    'who is this', 'who\'s this', 'who are you',
    'speaking', 'can I help', 'how can I help',
    'good morning', 'good afternoon', 'good evening',
    'what do you want', 'what is it',
]


def analyze_audio_properties(filepath):
    """Extract basic audio properties without Whisper."""
    try:
        with wave.open(filepath, 'r') as w:
            frames = w.getnframes()
            rate = w.getframerate()
            duration = frames / float(rate)
            channels = w.getnchannels()
            sampwidth = w.getsampwidth()

            # Read raw audio data for energy analysis
            w.rewind()
            raw_data = w.readframes(frames)

            if sampwidth == 2:
                fmt = f'<{frames * channels}h'
                samples = struct.unpack(fmt, raw_data)
            else:
                return {'duration': duration, 'error': 'unsupported sample width'}

            # Calculate RMS energy in windows
            window_size = int(rate * 0.025)  # 25ms windows
            hop_size = int(rate * 0.010)     # 10ms hop

            energies = []
            for i in range(0, len(samples) - window_size, hop_size):
                window = samples[i:i + window_size]
                rms = math.sqrt(sum(s * s for s in window) / len(window))
                energies.append(rms)

            if not energies:
                return {'duration': duration}

            # Silence threshold: 10% of mean energy
            mean_energy = sum(energies) / len(energies)
            silence_threshold = mean_energy * 0.15

            # Find initial silence (frames before first speech)
            initial_silence_frames = 0
            for e in energies:
                if e > silence_threshold:
                    break
                initial_silence_frames += 1
            initial_silence_sec = initial_silence_frames * 0.010

            # Count silence vs speech frames
            speech_frames = sum(1 for e in energies if e > silence_threshold)
            silence_frames = len(energies) - speech_frames
            speech_ratio = speech_frames / len(energies) if energies else 0

            return {
                'duration': duration,
                'initial_silence': round(initial_silence_sec, 3),
                'speech_ratio': round(speech_ratio, 3),
                'mean_energy': round(mean_energy, 1),
                'max_energy': round(max(energies), 1),
            }
    except Exception as e:
        return {'duration': 0, 'error': str(e)}


def extract_text_features(text):
    """Extract features from transcribed text."""
    text_lower = text.lower().strip()
    words = text_lower.split()

    # Machine phrase matching
    machine_phrase_count = sum(
        1 for phrase in MACHINE_PHRASES if phrase in text_lower
    )
    has_machine_phrase = int(machine_phrase_count > 0)

    # Human phrase matching
    human_phrase_count = sum(
        1 for phrase in HUMAN_PHRASES if phrase in text_lower
    )
    has_human_phrase = int(human_phrase_count > 0)

    # Text structure features
    word_count = len(words)
    char_count = len(text_lower)
    has_question = int('?' in text)
    sentence_count = max(1, len(re.split(r'[.!?]+', text_lower)))
    avg_word_length = (
        sum(len(w) for w in words) / len(words) if words else 0
    )

    # Specific pattern checks
    contains_phone_number = int(bool(re.search(r'\d{3,}', text_lower)))
    contains_name_intro = int(bool(re.search(
        r"(this is|you've reached|you have reached|my name is)", text_lower
    )))
    contains_instruction = int(bool(re.search(
        r'(press|leave|record|wait|hold|dial)', text_lower
    )))

    return {
        'text': text,
        'word_count': word_count,
        'char_count': char_count,
        'has_question': has_question,
        'sentence_count': sentence_count,
        'avg_word_length': round(avg_word_length, 2),
        'machine_phrase_count': machine_phrase_count,
        'has_machine_phrase': has_machine_phrase,
        'human_phrase_count': human_phrase_count,
        'has_human_phrase': has_human_phrase,
        'contains_phone_number': contains_phone_number,
        'contains_name_intro': contains_name_intro,
        'contains_instruction': contains_instruction,
    }


def extract_whisper_features(model, filepath):
    """Run Whisper and extract transcription + metadata features."""
    try:
        segments, info = model.transcribe(
            filepath,
            beam_size=3,
            best_of=3,
            language='en',  # Set to your primary language
            vad_filter=True,
            vad_parameters=dict(
                min_silence_duration_ms=200,
                speech_pad_ms=100,
            ),
        )

        # Collect all segments
        segment_list = []
        full_text = ''
        for seg in segments:
            segment_list.append({
                'start': seg.start,
                'end': seg.end,
                'text': seg.text.strip(),
                'avg_logprob': seg.avg_logprob,
                'no_speech_prob': seg.no_speech_prob,
            })
            full_text += seg.text

        full_text = full_text.strip()

        # Whisper metadata features
        num_segments = len(segment_list)

        if segment_list:
            avg_confidence = sum(
                math.exp(s['avg_logprob']) for s in segment_list
            ) / num_segments
            avg_no_speech = sum(
                s['no_speech_prob'] for s in segment_list
            ) / num_segments
            total_speech_duration = sum(
                s['end'] - s['start'] for s in segment_list
            )
            avg_segment_duration = total_speech_duration / num_segments
            first_speech_start = segment_list[0]['start']

            # Words per second
            word_count = len(full_text.split())
            wps = word_count / total_speech_duration if total_speech_duration > 0 else 0
        else:
            avg_confidence = 0
            avg_no_speech = 1.0
            total_speech_duration = 0
            avg_segment_duration = 0
            first_speech_start = 5.0  # No speech detected
            wps = 0

        return {
            'transcript': full_text,
            'num_segments': num_segments,
            'avg_confidence': round(avg_confidence, 4),
            'avg_no_speech_prob': round(avg_no_speech, 4),
            'total_speech_duration': round(total_speech_duration, 3),
            'avg_segment_duration': round(avg_segment_duration, 3),
            'first_speech_start': round(first_speech_start, 3),
            'words_per_second': round(wps, 2),
            'language_prob': round(info.language_probability, 4),
            'detected_language': info.language,
        }
    except Exception as e:
        return {
            'transcript': '',
            'error': str(e),
            'num_segments': 0,
            'avg_confidence': 0,
            'avg_no_speech_prob': 1.0,
            'total_speech_duration': 0,
            'avg_segment_duration': 0,
            'first_speech_start': 5.0,
            'words_per_second': 0,
            'language_prob': 0,
            'detected_language': 'unknown',
        }


def main():
    os.makedirs(FEATURES_DIR, exist_ok=True)

    # Load Whisper model
    print(f"Loading Whisper model '{WHISPER_MODEL}'...")
    model = WhisperModel(WHISPER_MODEL, device=WHISPER_DEVICE, compute_type=WHISPER_COMPUTE)
    print("Model loaded.")

    all_features = []

    for label in ['human', 'machine']:
        label_dir = os.path.join(DATA_DIR, label)
        if not os.path.isdir(label_dir):
            print(f"Warning: {label_dir} not found, skipping")
            continue

        files = sorted([
            f for f in os.listdir(label_dir)
            if f.endswith('.wav')
        ])
        print(f"\nProcessing {len(files)} {label} files...")

        for i, filename in enumerate(files):
            filepath = os.path.join(label_dir, filename)

            # Extract audio properties
            audio_props = analyze_audio_properties(filepath)

            # Extract Whisper features
            whisper_feats = extract_whisper_features(model, filepath)

            # Extract text features from transcript
            text_feats = extract_text_features(whisper_feats.get('transcript', ''))

            # Combine all features
            features = {
                'filename': filename,
                'label': label,
                'label_numeric': 0 if label == 'human' else 1,
                **audio_props,
                **whisper_feats,
                **text_feats,
            }
            all_features.append(features)

            if (i + 1) % 100 == 0:
                print(f"  Processed {i + 1}/{len(files)}...")

    # Save features to CSV
    if not all_features:
        print("No features extracted!")
        return

    output_path = os.path.join(FEATURES_DIR, 'amd_features.csv')
    fieldnames = all_features[0].keys()

    with open(output_path, 'w', newline='') as f:
        writer = csv.DictWriter(f, fieldnames=fieldnames)
        writer.writeheader()
        writer.writerows(all_features)

    print(f"\nFeatures saved to {output_path}")
    print(f"Total samples: {len(all_features)}")

    # Print class distribution
    human_count = sum(1 for f in all_features if f['label'] == 'human')
    machine_count = sum(1 for f in all_features if f['label'] == 'machine')
    print(f"  Human:   {human_count}")
    print(f"  Machine: {machine_count}")

    # Print sample transcripts
    print("\nSample HUMAN transcripts:")
    for f in all_features[:5]:
        if f['label'] == 'human':
            print(f"  \"{f.get('transcript', '')}\"")

    print("\nSample MACHINE transcripts:")
    for f in all_features:
        if f['label'] == 'machine':
            print(f"  \"{f.get('transcript', '')}\"")
            break


if __name__ == '__main__':
    main()
