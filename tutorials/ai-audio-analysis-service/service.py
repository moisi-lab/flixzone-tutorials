#!/usr/bin/env python3
"""
Audio Quality Analysis Service (FastAPI)

Assembled from the tutorial's code sections:
  - SoX stats, FFmpeg silence detection, channel splitting
  - NISQA neural MOS scoring
  - Silero VAD voice activity detection + one-way audio detection
  - Recording retrieval from remote ViciDial servers
  - Full analysis pipeline with SQLite caching
  - Claude AI analysis (/ai-analyze, /investigate, /ask)
"""

import os
import re
import sys
import time
import json
import hashlib
import sqlite3
import subprocess
import logging

import numpy as np
import torch
import torchaudio
import soundfile as sf
import requests as http_requests
import pymysql

from fastapi import FastAPI, HTTPException, Query
from fastapi.responses import JSONResponse

log = logging.getLogger('audio-analysis')

# ── Configuration ────────────────────────────────────────────────
TEMP_DIR = '/opt/audio-analysis/tmp'
CACHE_DB = '/opt/audio-analysis/cache.db'
ANTHROPIC_KEY_FILE = '/opt/audio-analysis/.api_key'

# Map logical server names to IPs
REC_SERVERS = {
    'uk':      'YOUR_UK_SERVER_IP',
    'romania': 'YOUR_RO_SERVER_IP',
    'france':  'YOUR_FR_SERVER_IP',
    'italy':   'YOUR_IT_SERVER_IP',
}

MYSQL_SERVERS = {
    'uk':      {'host': 'YOUR_UK_SERVER_IP',   'label': 'Alpha'},
    'romania': {'host': 'YOUR_RO_SERVER_IP',   'label': 'Charlie'},
    'france':  {'host': 'YOUR_FR_SERVER_IP',   'label': 'Delta'},
    'italy':   {'host': 'YOUR_IT_SERVER_IP',   'label': 'Echo'},
}
MYSQL_USER = 'YOUR_DB_USER'
MYSQL_PASS = 'YOUR_DB_PASSWORD'
MYSQL_DB   = 'asterisk'

# ── Model loading (once at startup, not per-request) ─────────────
log.info("Loading Silero VAD model...")
vad_model, vad_utils = torch.hub.load(
    repo_or_dir='snakers4/silero-vad',
    model='silero_vad',
    trust_repo=True
)
(get_speech_timestamps, _, read_audio, _, _) = vad_utils
log.info("Silero VAD loaded.")

log.info("Loading NISQA model...")
# Add NISQA to Python path
sys.path.insert(0, '/opt/audio-analysis/NISQA')
from nisqa.NISQA_model import nisqaModel  # noqa: E402
log.info("NISQA loaded.")


# ── Core audio processing: SoX and FFmpeg ────────────────────────
def sox_stats(wav_path: str) -> dict:
    """Run SoX stat on a WAV file, return RMS/peak/duration."""
    try:
        result = subprocess.run(
            ['sox', wav_path, '-n', 'stat'],
            capture_output=True, text=True, timeout=30
        )
        # SoX writes stats to stderr (not stdout)
        text = result.stderr
        stats = {}
        for line in text.splitlines():
            if 'RMS     amplitude' in line:
                val = line.split(':')[-1].strip()
                try:
                    amp = float(val)
                    stats['rms_db'] = round(20 * np.log10(amp + 1e-10), 1)
                except ValueError:
                    stats['rms_db'] = -99.0
            elif 'Maximum amplitude' in line:
                val = line.split(':')[-1].strip()
                try:
                    amp = float(val)
                    stats['peak_db'] = round(20 * np.log10(amp + 1e-10), 1)
                except ValueError:
                    stats['peak_db'] = -99.0
            elif 'Length (seconds)' in line:
                val = line.split(':')[-1].strip()
                try:
                    stats['duration'] = round(float(val), 2)
                except ValueError:
                    pass
        return stats
    except Exception as e:
        return {'error': str(e)}


def ffmpeg_silence(wav_path: str, noise_db: str = '-35dB',
                   min_dur: str = '0.5') -> list:
    """Run FFmpeg silencedetect, return list of {start, end, duration}."""
    try:
        result = subprocess.run(
            ['ffmpeg', '-i', wav_path, '-af',
             f'silencedetect=noise={noise_db}:d={min_dur}',
             '-f', 'null', '-'],
            capture_output=True, text=True, timeout=60
        )
        text = result.stderr
        silences = []
        starts = []
        for line in text.splitlines():
            if 'silence_start:' in line:
                m = re.search(r'silence_start:\s*([\d.]+)', line)
                if m:
                    starts.append(float(m.group(1)))
            elif 'silence_end:' in line:
                m = re.search(
                    r'silence_end:\s*([\d.]+).*duration:\s*([\d.]+)', line)
                if m:
                    end = float(m.group(1))
                    dur = float(m.group(2))
                    start = starts.pop(0) if starts else end - dur
                    silences.append({
                        'start': round(start, 2),
                        'end': round(end, 2),
                        'duration': round(dur, 2)
                    })
        # Handle trailing silence (silence_start with no matching end)
        if starts:
            silences.append({
                'start': round(starts[0], 2),
                'end': -1,       # -1 means "to end of file"
                'duration': -1
            })
        return silences
    except Exception:
        return []


def split_channels(wav_path: str) -> tuple:
    """Split stereo WAV into two mono files.
    Returns (ch1_path, ch2_path) or (original, None) if mono."""
    try:
        result = subprocess.run(
            ['sox', '--i', '-c', wav_path],
            capture_output=True, text=True, timeout=10
        )
        channels = int(result.stdout.strip())
        if channels < 2:
            return wav_path, None

        base = wav_path.rsplit('.', 1)[0]
        ch1 = base + '_ch1.wav'
        ch2 = base + '_ch2.wav'
        subprocess.run(
            ['sox', wav_path, ch1, 'remix', '1'],
            timeout=30, check=True, capture_output=True)
        subprocess.run(
            ['sox', wav_path, ch2, 'remix', '2'],
            timeout=30, check=True, capture_output=True)
        return ch1, ch2
    except Exception:
        return wav_path, None


def convert_to_wav(input_path: str) -> str:
    """Convert MP3 or other format to WAV using SoX."""
    if input_path.lower().endswith('.wav'):
        return input_path
    wav_path = input_path.rsplit('.', 1)[0] + '.wav'
    try:
        subprocess.run(
            ['sox', input_path, wav_path],
            timeout=60, check=True, capture_output=True
        )
        return wav_path
    except Exception:
        return input_path  # Return original if conversion fails


# ── NISQA neural MOS scoring ─────────────────────────────────────
def nisqa_predict(wav_path: str) -> dict:
    """Run NISQA prediction on a WAV file.
    Returns MOS + quality dimensions."""
    try:
        args = {
            'mode': 'predict_file',
            'pretrained_model': '/opt/audio-analysis/NISQA/weights/nisqa.tar',
            'deg': wav_path,
            'num_workers': 0,
            'bs': 1,
            'ms_channel': None,
            'output_dir': None,
            'tr_bs_val': 1,
            'tr_num_workers': 0,
            'ms_max_segments': 50000,
        }
        model = nisqaModel(args)
        df = model.predict()

        # DataFrame columns: deg, mos_pred, noi_pred, dis_pred,
        #                     col_pred, loud_pred
        row = df.iloc[0]
        return {
            'mos': round(float(row.get('mos_pred', -1)), 2),
            'noisiness': round(float(row.get('noi_pred', -1)), 2),
            'discontinuity': round(float(row.get('dis_pred', -1)), 2),
            'coloration': round(float(row.get('col_pred', -1)), 2),
            'loudness': round(float(row.get('loud_pred', -1)), 2),
        }
    except Exception as e:
        return {'mos': -1, 'error': str(e)}


# ── Silero VAD: voice activity detection ─────────────────────────
def load_audio_wav(wav_path: str, target_sr: int = 8000) -> torch.Tensor:
    """Load audio file to torch tensor at target sample rate."""
    data, sr = sf.read(wav_path, dtype='float32')
    if len(data.shape) > 1:
        data = data[:, 0]  # Take first channel if stereo
    tensor = torch.from_numpy(data)
    if sr != target_sr:
        tensor = torchaudio.functional.resample(tensor, sr, target_sr)
    return tensor


def silero_vad_analysis(wav_path: str) -> dict:
    """Run Silero VAD on a mono WAV.
    Returns speech ratio, segment count, and timestamps."""
    try:
        wav = load_audio_wav(wav_path, target_sr=8000)
        total_samples = len(wav)
        total_duration = total_samples / 8000.0

        speech_timestamps = get_speech_timestamps(
            wav, vad_model,
            sampling_rate=8000,
            threshold=0.5,
            min_speech_duration_ms=250,
            min_silence_duration_ms=300
        )

        speech_samples = sum(
            ts['end'] - ts['start'] for ts in speech_timestamps
        )
        speech_ratio = speech_samples / total_samples \
            if total_samples > 0 else 0

        segments = []
        for ts in speech_timestamps:
            segments.append({
                'start': round(ts['start'] / 8000.0, 2),
                'end': round(ts['end'] / 8000.0, 2)
            })

        return {
            'speech_ratio': round(speech_ratio, 3),
            'speech_pct': round(speech_ratio * 100, 1),
            'total_duration': round(total_duration, 2),
            'speech_segments': segments,
            'segment_count': len(segments)
        }
    except Exception as e:
        return {'speech_ratio': -1, 'speech_pct': -1, 'error': str(e)}


def detect_one_way_audio(inbound_vad: dict, outbound_vad: dict) -> dict:
    """Compare speech activity between caller and agent legs."""
    in_speech = inbound_vad.get('speech_pct', 50)
    out_speech = outbound_vad.get('speech_pct', 50)

    one_way = False
    direction = None

    if in_speech < 5 and out_speech > 20:
        one_way = True
        direction = 'inbound_silent'  # Caller's audio not reaching agent
    elif out_speech < 5 and in_speech > 20:
        one_way = True
        direction = 'outbound_silent'  # Agent's audio not reaching caller

    return {
        'one_way_audio': one_way,
        'one_way_direction': direction,
        'caller_speech_pct': in_speech,
        'agent_speech_pct': out_speech,
    }


# ── Recording retrieval from remote servers ──────────────────────
def _download_file(url: str, local_path: str) -> bool:
    """Download a URL to local path. Returns True on success."""
    try:
        resp = http_requests.head(url, timeout=5)
        if resp.status_code != 200:
            return False
        r = http_requests.get(url, timeout=120, stream=True)
        with open(local_path, 'wb') as f:
            for chunk in r.iter_content(8192):
                f.write(chunk)
        return True
    except Exception:
        return False


def fetch_recording(server: str, filename: str) -> dict:
    """Download recording from production server.

    Strategy:
      1. Try separate in/out WAV legs from ORIG/ (best quality)
      2. Fall back to mixed -all.wav
      3. Fall back to mixed -all.mp3
    """
    host = REC_SERVERS.get(server)
    if not host:
        return {'in_path': None, 'out_path': None,
                'mix_path': None, 'has_legs': False, 'files': []}

    # Strip extension and -all/-in/-out suffix to get base name
    base = re.sub(r'-(all|in|out)\.(wav|mp3)$', '', filename, flags=re.I)
    base = re.sub(r'\.(wav|mp3)$', '', base, flags=re.I)

    result = {'in_path': None, 'out_path': None,
              'mix_path': None, 'has_legs': False, 'files': []}

    # Strategy 1: Separate legs (preferred for per-channel analysis)
    in_local = os.path.join(TEMP_DIR, f"{base}-in.wav")
    out_local = os.path.join(TEMP_DIR, f"{base}-out.wav")

    in_ok = _download_file(
        f"http://{host}/RECORDINGS/ORIG/{base}-in.wav", in_local)
    out_ok = _download_file(
        f"http://{host}/RECORDINGS/ORIG/{base}-out.wav", out_local)

    if in_ok and out_ok:
        # Verify files are not empty stubs
        # (ViciDial creates 44-byte empty WAVs for failed recordings)
        in_size = os.path.getsize(in_local)
        out_size = os.path.getsize(out_local)
        if in_size > 100 and out_size > 100:
            result['in_path'] = in_local
            result['out_path'] = out_local
            result['has_legs'] = True
            result['files'] = [in_local, out_local]
            return result
        # Clean up stubs
        for p in [in_local, out_local]:
            if os.path.exists(p):
                os.remove(p)
    else:
        for p in [in_local, out_local]:
            if os.path.exists(p):
                os.remove(p)

    # Strategy 2: Mixed audio
    mix_candidates = [
        (f"http://{host}/RECORDINGS/{base}-all.wav",
         f"{base}-all.wav"),
        (f"http://{host}/RECORDINGS/MP3/{base}-all.mp3",
         f"{base}-all.mp3"),
        (f"http://{host}/RECORDINGS/{filename}", filename),
    ]
    seen = set()
    for url, local_name in mix_candidates:
        if url in seen:
            continue
        seen.add(url)
        local_path = os.path.join(TEMP_DIR, local_name)
        if _download_file(url, local_path):
            result['mix_path'] = local_path
            result['files'] = [local_path]
            return result

    return result


# ── The analysis pipeline ────────────────────────────────────────
def _silence_summary(silence_list, total_dur):
    """Summarize silence detection results."""
    if not silence_list or total_dur <= 0:
        return {'count': 0, 'total_sec': 0, 'ratio_pct': 0,
                'longest_ms': 0}
    total_silence = sum(
        s['duration'] for s in silence_list if s['duration'] > 0)
    longest = max(
        (s['duration'] for s in silence_list if s['duration'] > 0),
        default=0)
    return {
        'count': len(silence_list),
        'total_sec': round(total_silence, 2),
        'ratio_pct': round(total_silence / total_dur * 100, 1),
        'longest_ms': round(longest * 1000)
    }


def run_full_analysis(server: str, filename: str) -> dict:
    """Complete analysis pipeline for one recording."""
    t0 = time.time()

    rec = fetch_recording(server, filename)
    if not rec['files']:
        raise FileNotFoundError("Recording not found on server")

    temp_files = list(rec['files'])

    try:
        ch_in = {}
        ch_out = {}
        has_legs = rec['has_legs']
        duration = 0

        if has_legs:
            # --- Separate leg analysis (best case) ---
            in_path = rec['in_path']
            out_path = rec['out_path']

            # Audio stats
            ch_in['stats'] = sox_stats(in_path)
            ch_out['stats'] = sox_stats(out_path)
            duration = max(
                ch_in['stats'].get('duration', 0),
                ch_out['stats'].get('duration', 0))

            # Silence detection
            ch_in['silence'] = ffmpeg_silence(in_path)
            ch_out['silence'] = ffmpeg_silence(out_path)

            # Voice activity detection
            ch_in['vad'] = silero_vad_analysis(in_path)
            ch_out['vad'] = silero_vad_analysis(out_path)

            # Neural MOS scoring (per leg)
            nisqa_in = nisqa_predict(in_path)
            nisqa_out = nisqa_predict(out_path)
            nisqa_result = {
                'mos': round(
                    (nisqa_in['mos'] + nisqa_out['mos']) / 2, 2),
                'mos_in': nisqa_in['mos'],
                'mos_out': nisqa_out['mos'],
                'noisiness': round(
                    (nisqa_in['noisiness'] +
                     nisqa_out['noisiness']) / 2, 2),
                'discontinuity': round(
                    (nisqa_in['discontinuity'] +
                     nisqa_out['discontinuity']) / 2, 2),
                'coloration': round(
                    (nisqa_in['coloration'] +
                     nisqa_out['coloration']) / 2, 2),
                'loudness': round(
                    (nisqa_in['loudness'] +
                     nisqa_out['loudness']) / 2, 2),
            }
        else:
            # --- Mixed audio analysis ---
            mix_path = rec['mix_path']
            wav_path = convert_to_wav(mix_path)
            if wav_path != mix_path:
                temp_files.append(wav_path)

            overall_stats = sox_stats(wav_path)
            duration = overall_stats.get('duration', 0)

            # Try splitting stereo into channels
            ch1_path, ch2_path = split_channels(wav_path)
            if ch2_path:
                temp_files.extend([ch1_path, ch2_path])
                ch_in['stats'] = sox_stats(ch1_path)
                ch_out['stats'] = sox_stats(ch2_path)
                ch_in['silence'] = ffmpeg_silence(ch1_path)
                ch_out['silence'] = ffmpeg_silence(ch2_path)
                ch_in['vad'] = silero_vad_analysis(ch1_path)
                ch_out['vad'] = silero_vad_analysis(ch2_path)
            else:
                ch_in['stats'] = overall_stats
                ch_in['silence'] = ffmpeg_silence(wav_path)
                ch_in['vad'] = silero_vad_analysis(wav_path)

            nisqa_result = nisqa_predict(wav_path)

        # --- One-way audio detection ---
        one_way = False
        one_way_direction = None
        if ch_out.get('vad'):
            in_speech = ch_in.get('vad', {}).get('speech_pct', 50)
            out_speech = ch_out.get('vad', {}).get('speech_pct', 50)
            if in_speech < 5 and out_speech > 20:
                one_way = True
                one_way_direction = 'inbound_silent'
            elif out_speech < 5 and in_speech > 20:
                one_way = True
                one_way_direction = 'outbound_silent'

        # --- Build result ---
        elapsed = round(time.time() - t0, 2)
        has_outbound = bool(ch_out.get('vad'))

        result = {
            'server': server,
            'file': filename,
            'duration': duration,
            'has_legs': has_legs,
            'nisqa': nisqa_result,
            'inbound': {
                'rms_db': ch_in.get('stats', {}).get('rms_db'),
                'peak_db': ch_in.get('stats', {}).get('peak_db'),
                'speech_pct': ch_in.get('vad', {}).get(
                    'speech_pct', -1),
                'silence': _silence_summary(
                    ch_in.get('silence', []), duration),
                'speech_segments': ch_in.get('vad', {}).get(
                    'speech_segments', []),
            },
            'outbound': {
                'rms_db': ch_out.get('stats', {}).get('rms_db'),
                'peak_db': ch_out.get('stats', {}).get('peak_db'),
                'speech_pct': ch_out.get('vad', {}).get(
                    'speech_pct', -1),
                'silence': _silence_summary(
                    ch_out.get('silence', []), duration),
                'speech_segments': ch_out.get('vad', {}).get(
                    'speech_segments', []),
            } if has_outbound else None,
            'one_way_audio': one_way,
            'one_way_direction': one_way_direction,
            'analysis_time_sec': elapsed,
        }

        return result

    finally:
        # Always clean up temp files
        for p in temp_files:
            if p and os.path.exists(p) and p.startswith(TEMP_DIR):
                try:
                    os.remove(p)
                except OSError:
                    pass


# ── SQLite caching layer ─────────────────────────────────────────
def get_db():
    """Get a SQLite connection with row factory."""
    db = sqlite3.connect(CACHE_DB)
    db.row_factory = sqlite3.Row
    db.execute("""CREATE TABLE IF NOT EXISTS analysis_cache (
        cache_key TEXT PRIMARY KEY,
        result_json TEXT NOT NULL,
        created_at REAL NOT NULL
    )""")
    db.commit()
    return db


def get_cached_or_analyze(server: str, filename: str) -> dict:
    """Return cached result or run fresh analysis."""
    cache_key = f"{server}:{filename}"

    # Check cache
    try:
        db = get_db()
        row = db.execute(
            "SELECT result_json FROM analysis_cache WHERE cache_key=?",
            (cache_key,)).fetchone()
        if row:
            db.close()
            return json.loads(row['result_json'])
        db.close()
    except Exception:
        pass

    # Run analysis
    result = run_full_analysis(server, filename)

    # Cache result
    try:
        db = get_db()
        db.execute(
            "INSERT OR REPLACE INTO analysis_cache "
            "(cache_key, result_json, created_at) VALUES (?,?,?)",
            (cache_key, json.dumps(result), time.time()))
        db.commit()
        db.close()
    except Exception:
        pass

    return result


# Small cache helpers referenced by the AI endpoints
# (not shown as standalone blocks in the tutorial).
def check_cache(cache_key: str):
    try:
        db = get_db()
        row = db.execute(
            "SELECT result_json FROM analysis_cache WHERE cache_key=?",
            (cache_key,)).fetchone()
        db.close()
        if row:
            return json.loads(row['result_json'])
    except Exception:
        pass
    return None


def save_to_cache(cache_key: str, result: dict):
    try:
        db = get_db()
        db.execute(
            "INSERT OR REPLACE INTO analysis_cache "
            "(cache_key, result_json, created_at) VALUES (?,?,?)",
            (cache_key, json.dumps(result), time.time()))
        db.commit()
        db.close()
    except Exception:
        pass


# ── AI-powered analysis with Claude ──────────────────────────────
def build_call_data_prompt(analysis: dict) -> str:
    """Format analysis results as structured text for Claude."""
    n = analysis.get('nisqa', {})
    inb = analysis.get('inbound', {})
    outb = analysis.get('outbound', {})
    dur = analysis.get('duration', 0)
    m, s = int(dur // 60), int(dur % 60)
    has_legs = analysis.get('has_legs', False)

    lines = []
    lines.append(f"Duration: {m}m {s}s")
    lines.append("Analysis type: "
                 + ('Separate caller/agent legs' if has_legs
                    else 'Mixed single audio'))
    lines.append("Codec: 8kHz ulaw (narrowband telephony)")
    lines.append("")
    lines.append("NISQA scores (1-5, higher=better):")
    lines.append(f"  Overall MOS: {n.get('mos', '?')}")
    lines.append(f"  Noisiness: {n.get('noisiness', '?')}")
    lines.append(f"  Discontinuity: {n.get('discontinuity', '?')}")
    lines.append(f"  Coloration: {n.get('coloration', '?')}")
    lines.append(f"  Loudness: {n.get('loudness', '?')}")
    if n.get('mos_in') is not None:
        lines.append(f"  Caller leg MOS: {n['mos_in']}")
        lines.append(f"  Agent leg MOS: {n['mos_out']}")

    lines.append("")
    lines.append("Caller (inbound):")
    lines.append(f"  Speech: {inb.get('speech_pct', '?')}% of call")
    lines.append(f"  Volume: RMS {inb.get('rms_db', '?')}dB, "
                 f"Peak {inb.get('peak_db', '?')}dB")
    sil = inb.get('silence', {})
    lines.append(f"  Silence gaps: {sil.get('count', 0)}, "
                 f"longest {sil.get('longest_ms', 0)}ms")

    # Include speech segment timestamps
    in_segs = inb.get('speech_segments', [])
    if in_segs:
        lines.append(f"  Speech segments ({len(in_segs)}):")
        for seg in in_segs:
            lines.append(f"    {seg['start']:.1f}s - {seg['end']:.1f}s")

    if outb:
        lines.append("")
        lines.append("Agent (outbound):")
        lines.append(f"  Speech: {outb.get('speech_pct', '?')}% of call")
        lines.append(f"  Volume: RMS {outb.get('rms_db', '?')}dB, "
                     f"Peak {outb.get('peak_db', '?')}dB")

        out_segs = outb.get('speech_segments', [])
        if out_segs:
            lines.append(f"  Speech segments ({len(out_segs)}):")
            for seg in out_segs:
                lines.append(
                    f"    {seg['start']:.1f}s - {seg['end']:.1f}s")

    lines.append("")
    lines.append("One-way audio detected: "
                 + ('Yes' if analysis.get('one_way_audio') else 'No'))

    return "\n".join(lines)


ANALYSIS_PROMPT = """You are a senior VoIP call quality analyst at a call \
center. You analyze phone calls based on detailed metrics and speech \
activity data.

DOMAIN KNOWLEDGE you must apply:
- These are 8kHz narrowband ulaw telephony calls. NISQA coloration scores \
  of 2.0-3.0 are NORMAL for narrowband -- this is NOT a defect. Only flag \
  coloration below 1.5.
- When one party is silent but the other is actively speaking (check the \
  speech segment timestamps), the silent party is LISTENING -- not on \
  hold, not disconnected. This is normal conversation.
- Silence gaps in the 0.5-3s range are normal conversational pauses. Only \
  flag gaps >5s as notable.
- NISQA noisiness 3.0-3.5 is borderline -- call it "minor" not \
  "significant". Only flag below 2.5 as a real problem.
- NISQA discontinuity >3.5 means SMOOTH audio with NO dropouts. Only \
  flag below 2.5 as packet loss.
- RMS around -25dB is normal volume. Below -35dB is too quiet. \
  Above -10dB is too loud.

YOUR JOB: Give an honest, simple, human-readable assessment. Write like \
you are explaining to a supervisor who is not technical. No jargon. No \
speculation about causes unless the data clearly supports it.

IMPORTANT: Cross-reference the speech segment timestamps. If the agent has \
a 20s silence from 170s-190s but the caller has multiple speech segments \
in that same window, the agent was simply listening to the caller -- say \
that, do not call it a problem.

Write your assessment in this format:
- One sentence overall verdict
- 2-3 short bullet points with specific findings (reference actual numbers)
- Keep it under 80 words total
- Be honest -- if the call quality is actually fine for narrowband \
  telephony, say so"""


def call_claude_api(prompt: str, max_tokens: int = 300) -> str:
    """Call Claude Haiku via the Anthropic Messages API."""
    api_key = ''
    if os.path.exists(ANTHROPIC_KEY_FILE):
        api_key = open(ANTHROPIC_KEY_FILE).read().strip()
    if not api_key:
        raise RuntimeError("Anthropic API key not configured")

    resp = http_requests.post(
        "https://api.anthropic.com/v1/messages",
        headers={
            "x-api-key": api_key,
            "content-type": "application/json",
            "anthropic-version": "2023-06-01",
        },
        json={
            "model": "claude-haiku-4-5-20251001",
            "max_tokens": max_tokens,
            "messages": [{"role": "user", "content": prompt}],
        },
        timeout=60,
    )
    if resp.status_code != 200:
        err = resp.json().get('error', {}).get('message',
                                                resp.text[:200])
        raise RuntimeError(f"API error ({resp.status_code}): {err}")
    return resp.json()['content'][0]['text'].strip()


def call_claude_admin(messages: list, max_tokens: int = 2000) -> str:
    """Call Claude (Sonnet/Opus) with a full message list for the
    /ask admin assistant. Referenced in the tutorial; mirrors
    call_claude_api but passes the conversation through."""
    api_key = ''
    if os.path.exists(ANTHROPIC_KEY_FILE):
        api_key = open(ANTHROPIC_KEY_FILE).read().strip()
    if not api_key:
        raise RuntimeError("Anthropic API key not configured")

    resp = http_requests.post(
        "https://api.anthropic.com/v1/messages",
        headers={
            "x-api-key": api_key,
            "content-type": "application/json",
            "anthropic-version": "2023-06-01",
        },
        json={
            "model": "claude-sonnet-4-5",
            "max_tokens": max_tokens,
            "messages": messages,
        },
        timeout=120,
    )
    if resp.status_code != 200:
        err = resp.json().get('error', {}).get('message',
                                                resp.text[:200])
        raise RuntimeError(f"API error ({resp.status_code}): {err}")
    return resp.json()['content'][0]['text'].strip()


# ── Data source executors for the admin assistant ────────────────
def query_mysql(server_key: str, sql: str, limit: int = 50) -> list:
    """Run a read-only query against a ViciDial server."""
    srv = MYSQL_SERVERS.get(server_key)
    if not srv:
        return [{"error": f"Unknown server: {server_key}"}]

    try:
        conn = pymysql.connect(
            host=srv['host'], port=3306,
            user=MYSQL_USER, password=MYSQL_PASS,
            database=MYSQL_DB, connect_timeout=5,
            read_timeout=10, charset='utf8')

        with conn.cursor(pymysql.cursors.DictCursor) as cur:
            # Safety: only allow SELECT/SHOW
            stripped = sql.strip().upper()
            if not stripped.startswith('SELECT') and \
               not stripped.startswith('SHOW'):
                return [{"error": "Only SELECT/SHOW queries allowed"}]

            cur.execute(sql)
            rows = cur.fetchmany(limit)

            # Convert non-serializable types for JSON
            result = []
            for row in rows:
                clean = {}
                for k, v in row.items():
                    if hasattr(v, 'isoformat'):
                        clean[k] = v.isoformat()
                    elif isinstance(v, (bytes, bytearray)):
                        clean[k] = v.decode('utf-8', errors='replace')
                    elif isinstance(v, __import__('decimal').Decimal):
                        clean[k] = float(v)
                    else:
                        clean[k] = v
                result.append(clean)
            conn.close()
            return result

    except Exception as e:
        return [{"error": f"MySQL error: {str(e)[:200]}"}]


def query_prometheus(query: str) -> dict:
    """Run a PromQL instant query."""
    try:
        resp = http_requests.get(
            "http://localhost:9090/api/v1/query",
            params={"query": query},
            timeout=10)
        data = resp.json()
        if data.get('status') != 'success':
            return {"error": data.get('error', 'query failed')}
        results = []
        for r in data.get('data', {}).get('result', [])[:30]:
            metric = {k: v for k, v in r.get('metric', {}).items()
                      if k != '__name__'}
            val = r.get('value', [None, None])
            results.append({
                "labels": metric,
                "value": val[1] if len(val) > 1 else None})
        return {"results": results}
    except Exception as e:
        return {"error": str(e)[:200]}


# ── FastAPI application ──────────────────────────────────────────
app = FastAPI(title="Audio Quality Analysis")


@app.get("/health")
async def health():
    """Health check endpoint. Confirms models are loaded."""
    return {"status": "ok", "models": ["silero_vad", "nisqa"]}


@app.get("/analyze")
async def analyze(
    server: str = Query(...,
        description="Server key: uk, romania, france, italy"),
    file: str = Query(...,
        description="Recording filename")
):
    """Full audio quality analysis for a recording."""
    if server not in REC_SERVERS:
        raise HTTPException(400, f"Unknown server: {server}")
    if not file or not re.match(r'^[a-zA-Z0-9_\-\.]+$', file):
        raise HTTPException(400, "Invalid filename")

    # Check cache first
    result = get_cached_or_analyze(server, file)
    return JSONResponse(result)


@app.get("/ai-analyze")
async def ai_analyze(
    server: str = Query(...),
    file: str = Query(...),
):
    """AI-powered call quality assessment."""
    if server not in REC_SERVERS:
        raise HTTPException(400, f"Unknown server: {server}")

    # Check AI-specific cache
    cache_key = f"ai:{server}:{file}"
    cached = check_cache(cache_key)
    if cached:
        return JSONResponse(cached)

    # Run standard analysis first (also cached)
    analysis_data = get_cached_or_analyze(server, file)

    t0 = time.time()
    call_data = build_call_data_prompt(analysis_data)

    prompt = ANALYSIS_PROMPT + "\n\n" + call_data
    ai_text = call_claude_api(prompt)

    elapsed = round(time.time() - t0, 2)
    result = {
        "ai_analysis": ai_text,
        "model": "claude-haiku",
        "has_legs": analysis_data.get('has_legs', False),
        "analysis_time_sec": elapsed,
    }

    save_to_cache(cache_key, result)
    return JSONResponse(result)


@app.post("/investigate")
async def investigate(payload: dict):
    """Analyze SIP trace + call context with Claude to explain
    what happened."""
    sip_trace = payload.get('sip_trace', '')
    call_info = payload.get('call_info', '')
    status = payload.get('status', '')

    if not sip_trace and not call_info:
        raise HTTPException(400, "No call data provided")

    # Cache by hash of input
    cache_key = (
        f"inv:{hashlib.md5((sip_trace + call_info).encode()).hexdigest()}"
    )
    cached = check_cache(cache_key)
    if cached:
        return JSONResponse(cached)

    t0 = time.time()

    prompt = f"""You are a senior VoIP/SIP engineer at a call center. \
A call ended with status "{status}" and the supervisor wants to know \
what happened in simple, non-technical terms.

REFERENCE -- SIP CODES:
100=Trying, 180=Ringing, 183=Progress, 200=OK, 408=Timeout, \
480=Unavailable, 486=Busy, 487=Cancelled, 503=Overloaded, \
BYE=Hangup

REFERENCE -- CARRIER HANGUP CAUSES:
1=Unallocated number, 16=Normal clearing, 17=User busy, \
18=No response, 19=No answer, 21=Call rejected, 27=Dest out of order, \
28=Invalid number, 31=Normal unspecified, 34=No circuit, \
38=Network out of order

=== CALL DATA ===
{call_info}

=== SIP TRACE ===
{sip_trace if sip_trace else '(No SIP trace available)'}

Explain what happened in 2-4 short sentences for a non-technical \
supervisor. Be specific -- reference actual codes and durations."""

    ai_text = call_claude_api(prompt, max_tokens=600)
    elapsed = round(time.time() - t0, 2)

    result = {"explanation": ai_text, "analysis_time_sec": elapsed}
    save_to_cache(cache_key, result)
    return JSONResponse(result)


@app.post("/ask")
async def admin_ask(payload: dict):
    """Multi-turn AI assistant that can query live databases."""
    question = payload.get('question', '').strip()
    conversation = payload.get('conversation', [])

    if not question and not conversation:
        raise HTTPException(400, "No question provided")

    t0 = time.time()

    # Build messages
    if conversation:
        messages = conversation
    else:
        messages = [{"role": "user", "content": question}]

    # Call Claude (Sonnet or Opus for complex reasoning)
    response_text = call_claude_admin(messages, max_tokens=2000)

    # Data request loop: up to 3 rounds
    total_queries = 0
    for round_num in range(3):
        if '<data_request>' not in response_text:
            break

        match = re.search(
            r'<data_request>\s*(\[.*?\])\s*</data_request>',
            response_text, re.DOTALL)
        if not match:
            break

        queries = json.loads(match.group(1))

        # Execute all queries (max 10 per round)
        query_results = []
        for q in queries[:10]:
            qtype = q.get('type', '')
            if qtype == 'mysql':
                result = query_mysql(
                    q.get('server', ''), q.get('sql', ''))
                query_results.append({
                    "type": "mysql",
                    "server": q.get('server', ''),
                    "rows": result,
                    "count": len(result),
                })
            elif qtype == 'prometheus':
                result = query_prometheus(q.get('query', ''))
                query_results.append({
                    "type": "prometheus",
                    "data": result,
                })

        total_queries += len(query_results)

        # Send results back to Claude for analysis
        messages.append({
            "role": "assistant", "content": response_text})
        messages.append({
            "role": "user",
            "content": (
                "Here are the query results:\n\n```json\n"
                + json.dumps(query_results, indent=2, default=str)
                + "\n```\n\nAnalyze this data and give me a clear "
                "answer. Use markdown formatting.")
        })

        response_text = call_claude_admin(messages, max_tokens=3000)

    # Return final answer
    elapsed = round(time.time() - t0, 2)
    messages.append({"role": "assistant", "content": response_text})

    return JSONResponse({
        "answer": response_text,
        "queries_executed": total_queries,
        "elapsed_sec": elapsed,
        "conversation": messages,  # For multi-turn continuations
    })


@app.delete("/cache")
async def clear_cache(server: str = "", file: str = ""):
    """Clear cache for a specific recording or all."""
    db = get_db()
    if server and file:
        db.execute(
            "DELETE FROM analysis_cache WHERE cache_key=?",
            (f"{server}:{file}",))
    else:
        db.execute("DELETE FROM analysis_cache")
    db.commit()
    cnt = db.total_changes
    db.close()
    return {"deleted": cnt}
