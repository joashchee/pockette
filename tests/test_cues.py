#!/usr/bin/env python3
"""Renders the cues with gen-cues.py and checks each offline (docs/FIRST-RUN.md): length, peak level, no clipping, a quiet start and end
(no click), and every note at 880 Hz or above (the speaker is small). Says nothing about how they sound on a unit.
usage: python3 tests/test_cues.py"""
import os, struct, subprocess, sys, tempfile, wave
HERE = os.path.dirname(os.path.abspath(__file__))
GEN = os.path.join(HERE, "..", "image", "br2-external", "board", "r36s", "gen-cues.py")
fail = 0
def check(name, ok, why=""):
    global fail
    print(("ok   " if ok else "FAIL ") + name + ("" if ok else f" ({why})"))
    fail |= not ok
with tempfile.TemporaryDirectory() as d:
    subprocess.run([sys.executable, GEN, d], check=True)
    want = {"working": (0.10, 0.30, 0.33, 0.37), "done": (0.30, 0.50, 0.33, 0.37), "error": (1.20, 1.60, 0.38, 0.42),
            "attention": (0.30, 0.60, 0.33, 0.37), "carousel-failed": (1.90, 2.50, 0.38, 0.42)}
    for name, (lo_s, hi_s, lo_p, hi_p) in want.items():
        w = wave.open(os.path.join(d, name + ".wav"))
        n, rate, ch = w.getnframes(), w.getframerate(), w.getnchannels()
        x = struct.unpack("<%dh" % (n * ch), w.readframes(n))
        check(f"{name}: stereo with both channels alike", ch == 2 and x[0::2] == x[1::2])
        x = x[0::2]
        secs, peak = n / rate, max(abs(v) for v in x) / 32767
        check(f"{name}: {secs:.2f} s long", lo_s <= secs <= hi_s, f"want {lo_s} to {hi_s}")
        check(f"{name}: peak {peak:.2f} of full scale", lo_p <= peak <= hi_p, f"want {lo_p} to {hi_p}")
        check(f"{name}: no clipping", max(abs(v) for v in x) < 32767)
        check(f"{name}: starts and ends quietly (no click)", abs(x[0]) < 200 and abs(x[-1]) < 2000)
    src = open(GEN).read()
    check("every cue note is at 880 Hz or above", all(int(f) >= 880 for f in __import__("re").findall(r"\((\d+), \d+\)", src.split("LEVELS")[0].split("CUES =")[1])))
print("ALL PASSED" if not fail else "SOME FAILED"); sys.exit(fail)
