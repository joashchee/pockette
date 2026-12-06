#!/bin/sh
# Plays a long tone on the unit and records the sound card's own state while it plays: the DAPM widgets (is the speaker output powered?), the mixer, the PCM.
# usage: PK_PASS=pockette tools/spike/audio-debug.sh <ip> [user] [label]   -> ~/pk-spike-<ip>/audio-debug-<label>.txt (label defaults to "now")
set -u
IP=${1:?usage: audio-debug.sh <ip> [user] [label]}; U=${2:-root}; L=${3:-now}
HERE=$(cd "$(dirname "$0")" && pwd); OUT="$HOME/pk-spike-$IP"; mkdir -p "$OUT"
"$HERE/unit-run.sh" "$IP" "$U" '
mount -t debugfs none /sys/kernel/debug 2>/dev/null
amixer cset name="Playback Mux" SPK >/dev/null; amixer cset name="Master Playback Volume" 215,215 >/dev/null
( for i in 1 2 3 4 5 6 7 8; do aplay -q /usr/share/pockette/cues/error.wav; done ) &
sleep 3
echo "== every DAPM widget while playing (name: state)"
find /sys/kernel/debug/asoc -path "*dapm*" -type f 2>/dev/null | while read -r f; do printf "%s\n" "$(head -1 "$f")"; done | sort -u
echo "== codec registers while playing (regmap)"
for d in /sys/kernel/debug/regmap/*; do case "$(cat $d/name 2>/dev/null)" in *rk8*|*codec*) echo "-- $d $(cat $d/name)"; cat $d/registers 2>/dev/null | head -250;; esac; done
echo "== pcm"; cat /proc/asound/card0/pcm0p/sub0/status | head -5
echo "== gpio state (debug)"; cat /sys/kernel/debug/gpio 2>/dev/null | head -120; echo "== jack"; amixer cget iface=CARD,name="Headphones Jack" | tail -2; cat /proc/asound/card0/codec* 2>/dev/null | head -5
echo "== regulators with a consumer count"; for r in /sys/class/regulator/*; do echo "$(cat $r/name 2>/dev/null) $(cat $r/state 2>/dev/null) $(cat $r/microvolts 2>/dev/null)"; done
wait' > "$OUT/audio-debug-$L.txt" 2>&1
echo "wrote $OUT/audio-debug-$L.txt ($(wc -l < "$OUT/audio-debug-$L.txt") lines)"
