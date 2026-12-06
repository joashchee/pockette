#!/bin/bash
# Plays a tone through the SPEAKER on a unit and records the RK817 codec's registers while it plays, plus the mixer. Works on the stock 4.4 kernel
# (r3i6nos: Playback Path) and on mainline (Playback Mux), so the two can be compared. Needs root (sudo with the same password for a non-root user).
# usage: PK_PASS=<password> tools/spike/codec-dump.sh <ip> <user> <label>      -> ~/pk-spike-<ip>/codec-<label>.txt
set -u
IP=${1:?usage: codec-dump.sh <ip> <user> <label>}; U=${2:?user}; L=${3:?label}
HERE=$(cd "$(dirname "$0")" && pwd); OUT="$HOME/pk-spike-$IP"; mkdir -p "$OUT"
export PK_PASS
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
# a 1 kHz square wave, 8 kHz mono 16 bit, built here from a 16-byte period doubled 14 times (about 16 s); no python or wav tools needed
printf "\\000\\040\\000\\040\\000\\040\\000\\040\\000\\340\\000\\340\\000\\340\\000\\340" > /tmp/pk-p
i=0; while [ $i -lt 14 ]; do cat /tmp/pk-p /tmp/pk-p > /tmp/pk-q; mv /tmp/pk-q /tmp/pk-p; i=$((i+1)); done
ls -l /tmp/pk-p
( aplay -q -t raw -f S16_LE -r 8000 -c 1 /tmp/pk-p 2>&1 || speaker-test -t sine -f 1000 -l 1 2>&1 | head -3 ) &
sleep 4
echo "== regmap devices"; ls /sys/kernel/debug/regmap/ 2>&1
echo "== registers while playing"
for d in /sys/kernel/debug/regmap/*; do n=$(cat $d/name 2>/dev/null); case "$n" in *rk8*|*rk817*|*codec*|*pmic*) echo "-- $d $n"; cat $d/registers 2>/dev/null;; esac; done
echo "== mixer while playing"; amixer contents
echo "== dmesg tail"; dmesg | tail -15
wait' > "$OUT/codec-$L.txt" 2>&1
echo "wrote $OUT/codec-$L.txt ($(wc -l < "$OUT/codec-$L.txt") lines)"
