#!/bin/bash
# Plays a tone through the SPEAKER on a unit and records the RK817 codec's registers while it plays, plus the mixer. Works on the stock 4.4 kernel
# (r3i6nos: Playback Path) and on mainline (Playback Mux), so the two can be compared. Needs root (sudo with the same password for a non-root user).
# usage: PK_PASS=<password> tools/spike/codec-dump.sh <ip> <user> <label>      -> ~/pk-spike-<ip>/codec-<label>.txt
set -u
IP=${1:?usage: codec-dump.sh <ip> <user> <label>}; U=${2:?user}; L=${3:?label}
HERE=$(cd "$(dirname "$0")" && pwd); OUT="$HOME/pk-spike-$IP"; mkdir -p "$OUT"
W=$(mktemp "${TMPDIR:-/tmp}/tone.XXXXXX")
python3 - "$W" <<'PY'
import math, struct, sys, wave
w = wave.open(sys.argv[1], "wb"); w.setnchannels(2); w.setsampwidth(2); w.setframerate(44100)
for i in range(44100 * 12):                       # 12 s, 1 kHz, steady, amplitude 0.5
    v = int(32767 * 0.5 * math.sin(2 * math.pi * 1000 * i / 44100)); w.writeframes(struct.pack("<hh", v, v))
w.close()
PY
export PK_PASS
# push the tone through the connection (no sftp on every system)
B=$(base64 < "$W" | tr -d '\n'); rm -f "$W"
"$HERE/unit-run.sh" "$IP" "$U" "echo '$B' | base64 -d > /tmp/pk-tone.wav; ls -l /tmp/pk-tone.wav" || exit 1
"$HERE/unit-run.sh" "$IP" "$U" '
mount -t debugfs none /sys/kernel/debug 2>/dev/null
echo "== uname"; uname -a
echo "== amixer controls"; amixer controls
if amixer cget name="Playback Path" >/dev/null 2>&1; then
  echo "== route: Playback Path"; amixer cset name="Playback Path" SPK
else
  echo "== route: Playback Mux"; amixer cset name="Playback Mux" SPK; amixer cset name="Master Playback Volume" 255,255 >/dev/null
fi
echo "== mixer before playing"; amixer contents
( aplay -q /tmp/pk-tone.wav 2>&1 || speaker-test -t sine -f 1000 -l 1 2>&1 | head -3 ) &
sleep 4
echo "== regmap devices"; ls /sys/kernel/debug/regmap/ 2>&1
echo "== registers while playing"
for d in /sys/kernel/debug/regmap/*; do n=$(cat $d/name 2>/dev/null); case "$n" in *rk8*|*rk817*|*codec*|*pmic*) echo "-- $d $n"; cat $d/registers 2>/dev/null;; esac; done
echo "== mixer while playing"; amixer contents
echo "== dmesg tail"; dmesg | tail -15
wait' > "$OUT/codec-$L.txt" 2>&1
echo "wrote $OUT/codec-$L.txt ($(wc -l < "$OUT/codec-$L.txt") lines)"
