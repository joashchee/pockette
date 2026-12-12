#!/bin/sh
# Builds MIDICHK.COM from midichk.asm with nasm into the image's overlay (tests/test_midi_check.sh checks the committed one).
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
OUT=${1:-$HERE/../../image/br2-external/board/r36s/overlay/usr/share/pockette/midi-check/MIDICHK.COM}
mkdir -p "$(dirname "$OUT")"
nasm -f bin -o "$OUT" "$HERE/midichk.asm"
