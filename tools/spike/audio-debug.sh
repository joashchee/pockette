#!/bin/sh
# Plays a long tone on the unit and records the sound card's own state while it plays: the DAPM widgets (is the speaker output powered?), the mixer, the PCM.
# usage: PK_PASS=pockette tools/spike/audio-debug.sh <ip> [user]    -> ~/pk-spike-<ip>/audio-debug.txt
set -u
IP=${1:?usage: audio-debug.sh <ip> [user]}; U=${2:-root}
HERE=$(cd "$(dirname "$0")" && pwd); OUT="$HOME/pk-spike-$IP"; mkdir -p "$OUT"
"$HERE/unit-run.sh" "$IP" "$U" '
mount -t debugfs none /sys/kernel/debug 2>/dev/null
amixer cset name="Playback Mux" SPK >/dev/null; amixer cset name="Master Playback Volume" 215,215 >/dev/null
echo "== before playing"; for f in $(find /sys/kernel/debug/asoc -type f 2>/dev/null | grep -i "dapm" | grep -i "SPKO\|HPOL\|HPOR\|Speaker\|Headphone\|DAC\|Playback"); do echo "-- $f"; cat "$f"; done
( for i in 1 2 3 4 5 6 7 8; do aplay -q /usr/share/pockette/cues/error.wav; done ) &
sleep 3
echo "== while playing"; for f in $(find /sys/kernel/debug/asoc -type f 2>/dev/null | grep -i "dapm" | grep -i "SPKO\|HPOL\|HPOR\|Speaker\|Headphone\|DAC\|Playback"); do echo "-- $f"; cat "$f"; done
echo "== pcm"; cat /proc/asound/card0/pcm0p/sub0/status | head -5
echo "== mixer"; amixer contents
echo "== card controls"; amixer controls
echo "== asoc tree"; find /sys/kernel/debug/asoc -maxdepth 3 2>/dev/null | head -40
wait' > "$OUT/audio-debug.txt" 2>&1
echo "wrote $OUT/audio-debug.txt ($(wc -l < "$OUT/audio-debug.txt") lines)"
