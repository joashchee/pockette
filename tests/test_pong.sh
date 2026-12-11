#!/bin/sh
# Tests pockette-pong (docs/PONG.md) in the build container: it compiles with -Wall -Werror, then plays 10 simulated seconds against a fake
# framebuffer (32 and 16 bits) with recorded pad input, and the result file is checked (per-second rows, the summary, the controls seen and
# never seen, the stick ranges, an unknown key code, the press-to-framebuffer latency) and the picture (the held colour is drawn).
# Says nothing about a real R36S: the framebuffer, vblank, the pad's grab and the figures are untested on a unit.
# usage: sh tests/test_pong.sh   (needs Docker and the build image from image/build.sh; skips without them)
HERE=$(cd "$(dirname "$0")" && pwd); SRC="$HERE/../image/br2-external/package/pockette-pong/src"
BUILDER=$(sh "$(dirname "$0")/../image/builder.sh" --tag-only 2>/dev/null || true)
[ -n "$BUILDER" ] || { echo "SKIP no Docker or no build image (run image/build.sh once)"; exit 0; }
# under the repository (build-out/ is ignored): Colima shares the home folder with the container, not the system temp folder
mkdir -p "$HERE/../build-out"; W=$(mktemp -d "$HERE/../build-out/test-pong.XXXXXX") || exit 1; chmod 777 "$W"; trap 'rm -rf "$W"' EXIT
fail=0; ok() { echo "ok   $1"; }; bad() { echo "FAIL $1"; fail=1; }

# the recorded pad: struct input_event on a 64-bit Linux (sec, usec, type, code, value), times from the start of the run
python3 - "$W" <<'EOF'
import struct, sys
W = sys.argv[1]
def ev(t, typ, code, val):
    t += 0.005   # between two frames, so each press waits for the next one
    return struct.pack('<qqHHi', int(t), int(round((t % 1) * 1e6)), typ, code, val)
EV_KEY, EV_ABS = 1, 3
pad = []
t = 0.5
for code in (544, 545, 546, 547, 305, 304, 307, 308, 310, 311, 312, 313, 704):   # D-pad, A B X Y, L1 R1 L2 R2, select
    pad += [ev(t, EV_KEY, code, 1), ev(t + 0.2, EV_KEY, code, 0)]; t += 0.3
pad += [ev(t, EV_KEY, 999, 1), ev(t + 0.1, EV_KEY, 999, 0)]; t += 0.3       # a code the table does not know
for v in range(0, 1801, 300): pad.append(ev(t, EV_ABS, 0, v)); t += 0.02    # left stick X right, then left
for v in range(0, -1801, -300): pad.append(ev(t, EV_ABS, 0, v)); t += 0.02
pad.append(ev(t, EV_ABS, 4, 1200)); t += 0.1                                 # right stick Y half down: the player takes the right paddle
pad.append(ev(9.0, EV_KEY, 305, 1))                                          # A held to the end: the picture must show the held colour
open(W + '/pad.ev', 'wb').write(b''.join(pad))
open(W + '/vol.ev', 'wb').write(ev(1.0, EV_KEY, 115, 1) + ev(1.1, EV_KEY, 115, 0))
EOF

docker run --rm -v "$SRC":/src:ro -v "$W":/w "$BUILDER" sh -c '
  set -e
  cc -O2 -std=c11 -Wall -Wextra -Werror -o /w/pockette-pong /src/pong.c -lm
  mkdir -p /w/out32 /w/out16
  /w/pockette-pong --fake-fb 640x480x32 --fb /w/fb32 --replay /w/pad.ev --replay /w/vol.ev --frames 600 --out /w/out32 --root /w/noroot --snapshot /w/snap32 > /w/run32.txt
  /w/pockette-pong --fake-fb 320x240x16 --fb /w/fb16 --replay /w/pad.ev --frames 120 --out /w/out16 --root /w/noroot --snapshot /w/snap16 > /w/run16.txt
  /w/pockette-pong --fake-fb 640x480x32 --fb /w/fb32b --replay /w/pad.ev --frames 30 --out /w/out32 --root /w/noroot > /w/run32b.txt
' > "$W/docker.log" 2>&1 && ok "compiles with -Wall -Wextra -Werror and runs" || { bad "compile or run: $(tail -5 "$W/docker.log")"; echo "1 or more failed"; exit 1; }

R=$W/out32/pong-1.txt
[ -r "$R" ] && [ "$(cat "$W/run32.txt")" = /w/out32/pong-1.txt ] && ok "result file named pong-1.txt and printed" || bad "result path: $(cat "$W/run32.txt")"
[ -r "$W/out32/pong-2.txt" ] && ok "a second run gets pong-2.txt" || bad "second run name"
[ "$(tail -n 1 "$R")" = end ] && ok "ends with end" || bad "no end line"
rows=$(awk '/^== per second ==/{f=1; next} /^$/{f=0} f && /^[0-9]/' "$R" | wc -l)
[ "$rows" -eq 10 ] && ok "10 per-second rows" || bad "rows: $rows"
awk -F'\t' '/^== per second ==/{f=1; next} /^$/{f=0} f && /^[0-9]/ && $2 != 60 {exit 1}' "$R" && ok "60 frames each second on the simulated clock" || bad "frames per second"
grep -q '^INFO frames: 600 in 10.0 s, 60.0 a second (target 60.0)' "$R" && ok "summary frames" || bad "summary: $(grep frames: "$R")"
grep -q '^INFO late frames: 0 ' "$R" && ok "no late frames simulated" || bad "late: $(grep late "$R")"
grep -q '^INFO controls pressed: 14 of 19: up x1, down x1, left x1, right x1, A x2, B x1, X x1, Y x1, L1 x1, R1 x1, L2 x1, R2 x1, select x1, vol+ x1' "$R" \
  && ok "controls pressed, counted, in order" || bad "pressed: $(grep 'controls pressed' "$R")"
grep -q '^INFO controls never pressed: start, F, L3, R3, vol-$' "$R" && ok "controls never pressed listed" || bad "never: $(grep never "$R")"
grep -q '^PASS axis ABS_X: seen -1800 to 1800 of -1800 to 1800 (100% of the range)' "$R" && ok "full left stick X range is a PASS" || bad "axis X: $(grep ABS_X "$R")"
grep -q '^INFO axis ABS_RY: seen 0 to 1200 ' "$R" && ok "a partial axis is INFO" || bad "axis RY: $(grep 'axis ABS_RY' "$R")"
grep -q '^WARN unknown key code: 999$' "$R" && ok "an unknown key code is reported" || bad "unknown key"
grep -q '^INFO press to framebuffer ms: 15 presses, p50 [0-9.]*, p99 [0-9.]*, max 1[0-7]\.[0-9]' "$R" \
  && ok "press latency measured for every press, under a frame" || bad "latency: $(grep 'press to' "$R")"
grep -q '^INFO battery: none found' "$R" && ok "no battery under a fake root is said, not guessed" || bad "battery line"
grep -q '^FAIL' "$R" && bad "a FAIL line: $(grep '^FAIL' "$R")" || ok "no FAIL with a pad"
# the picture: A is held at the end, so the held colour (0x40e0ff) is on screen; the panel colour too
python3 - "$W" <<'EOF' && ok "last frame: A in the held colour, the panel drawn, the screen blanked on exit (32 and 16 bits)" || bad "picture"
import sys, struct
W = sys.argv[1]
s32 = open(W + '/snap32', 'rb').read(); s16 = open(W + '/snap16', 'rb').read()
assert len(s32) == 640 * 480 * 4 and len(s16) == 320 * 240 * 2
px = struct.unpack('<%dI' % (640 * 480), s32)
held = px.count(0x40e0ff); panel = px.count(0x181d24)
assert held > 50, 'held colour: %d pixels' % held          # A, held since 9.0 s (the 32-bit run)
assert panel > 640 * 50, 'panel: %d pixels' % panel
# 16 bits: the panel colour 0x181d24 as RGB565
p16 = struct.unpack('<%dH' % (320 * 240), s16)
c = (0x18 >> 3) << 11 | (0x1d >> 2) << 5 | (0x24 >> 3)
assert p16.count(c) > 320 * 25, '16-bit panel'
for f in ('fb32', 'fb16'):
    assert set(open(W + '/' + f, 'rb').read()) == {0}, f + ' not blanked on exit'
EOF
echo; [ "$fail" = 0 ] && echo "all passed" || echo "1 or more failed"
exit $fail
