#!/usr/bin/env python3
"""Writes the three audible cues as small WAV files (docs/FIRST-RUN.md): soft sine notes with a ramp in and out so there is no click.
usage: gen-cues.py DIR. Standard library only. Run on the build host, never on the unit."""
import math, os, struct, sys, wave
# At 1 kHz and above: the small speaker gave nothing at 440 Hz (r3i6nos 2026-11-09). Levels: soft tones at 0.10 to 0.12 of full scale were
# inaudible at Master 120 to 170, and 0.35 to 0.5 was heard at 145 to 190 (R36S notes, 2026-12-07), so the cues are 0.35 (error 0.40); the
# Master default (150) and cap (190) keep them moderate on earphones. To be confirmed by ear on the unit.
CUES = {"working": [(1320, 150)], "done": [(1047, 160), (1568, 220)], "error": [(1175, 180), (880, 260)] * 3,
        # attention: two even mid notes (the user is needed); carousel-failed: the error cue, then a longer low tone (docs/FIRST-RUN.md)
        "attention": [(1175, 200), (1175, 200)],
        "carousel-failed": [(1175, 180), (880, 260)] * 3 + [(880, 700)]}
LEVELS = {"working": 0.35, "done": 0.35, "error": 0.40, "attention": 0.35, "carousel-failed": 0.40}
def write(path, notes, vol, rate=22050):
    # stereo, both channels alike: the left-only speaker and both earphones get the whole cue (the format the sound check's tones use)
    w = wave.open(path, "wb"); w.setnchannels(2); w.setsampwidth(2); w.setframerate(rate)
    for hz, ms in notes:
        n = int(rate * ms / 1000)
        for i in range(n):
            env = min(1.0, i / (0.02 * rate), (n - i) / (0.06 * rate))
            v = int(32767 * vol * env * math.sin(2 * math.pi * hz * i / rate))
            w.writeframes(struct.pack("<hh", v, v))
    w.close()
os.makedirs(sys.argv[1], exist_ok=True)
for name, notes in CUES.items():
    write(os.path.join(sys.argv[1], name + ".wav"), notes, LEVELS[name])

# sound-check tones: 1 kHz (the small speaker gave nothing heard at 440 Hz, r3i6nos 2026-11-09), 0.9 s, soft, stereo: one channel or both
def tone(path, left, right, hz=1000, ms=900, vol=0.35, rate=22050):   # 0.10 was inaudible at the saved volume of 120 (first unit runs)
    w = wave.open(path, "wb"); w.setnchannels(2); w.setsampwidth(2); w.setframerate(rate)
    n = int(rate * ms / 1000)
    for i in range(n):
        env = min(1.0, i / (0.03 * rate), (n - i) / (0.06 * rate))
        v = int(32767 * vol * env * math.sin(2 * math.pi * hz * i / rate))
        w.writeframes(struct.pack("<hh", v if left else 0, v if right else 0))
    w.close()
for name, l, r in (("tone-left", 1, 0), ("tone-right", 0, 1), ("tone-both", 1, 1)):
    tone(os.path.join(sys.argv[1], name + ".wav"), l, r)
# the loud tone for the output test (menu): a half-scale 1 kHz sine, both channels. The only speaker sound ever heard on this board was a half-scale
# square at Master 215 (docs/R36S-AUDIO.md); the soft check tone (0.10) at Master 170 is about 29 dB below that and may simply be inaudible.
tone(os.path.join(sys.argv[1], "tone-loud.wav"), 1, 1, vol=0.5, ms=1200)
# the speaker lab's long tone: 6 s, so registers can be written while it is already playing (DAPM sets them when a stream starts)
tone(os.path.join(sys.argv[1], "tone-long.wav"), 1, 1, vol=0.5, ms=6000)
# the right-channel lab's tone: 6 s, right channel only, so the registers can be written while it plays
tone(os.path.join(sys.argv[1], "tone-right-long.wav"), 0, 1, vol=0.5, ms=6000)
