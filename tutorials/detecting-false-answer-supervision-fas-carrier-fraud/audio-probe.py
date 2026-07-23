#!/usr/bin/env python3
"""Check the inbound leg of a call for post-answer ringback (early-media FAS).

Usage: audio-probe.py <leg-in.wav>   (8kHz mono 16-bit PCM, Asterisk monitor format)

Reading the output on an IVR campaign:
  RMS < 50                       normal (callee silently listening)
  RMS > 500, ringband > 25%      ringback AFTER answer -> early-media FAS
  RMS > 500, speech-band peak    carrier announcement / bot loop billed as a call
"""
import sys, wave
import numpy as np

w = wave.open(sys.argv[1], 'rb')
n = min(int(w.getframerate() * 5), w.getnframes())
b = np.frombuffer(w.readframes(n), dtype=np.int16).astype(float)
rms = np.sqrt(np.mean(b**2))
sp = np.abs(np.fft.rfft(b))
fr = np.fft.rfftfreq(len(b), 1 / w.getframerate())
band = sp[(fr >= 400) & (fr <= 480)].sum() / sp.sum()
print(f"RMS={rms:.0f}  peak={fr[np.argmax(sp)]:.0f}Hz  ringband={band:.0%}")
