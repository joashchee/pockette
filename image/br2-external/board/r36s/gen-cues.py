#!/usr/bin/env python3
"""Writes the three audible cues as small WAV files (docs/FIRST-RUN.md): soft sine notes with a ramp in and out so there is no click.
usage: gen-cues.py DIR. Standard library only. Run on the build host, never on the unit."""
import math, os, struct, sys, wave
CUES = {"working": [(660, 150)], "done": [(523, 160), (784, 220)], "error": [(392, 180), (294, 260)] * 3}
def write(path, notes, vol, rate=22050):
    w = wave.open(path, "wb"); w.setnchannels(1); w.setsampwidth(2); w.setframerate(rate)
    for hz, ms in notes:
        n = int(rate * ms / 1000)
        for i in range(n):
            env = min(1.0, i / (0.02 * rate), (n - i) / (0.06 * rate))
            w.writeframes(struct.pack("<h", int(32767 * vol * env * math.sin(2 * math.pi * hz * i / rate))))
    w.close()
os.makedirs(sys.argv[1], exist_ok=True)
for name, notes in CUES.items():
    write(os.path.join(sys.argv[1], name + ".wav"), notes, 0.16 if name == "error" else 0.12)
