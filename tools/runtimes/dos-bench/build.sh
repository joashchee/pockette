#!/bin/sh
# Builds PBENCH.COM from pbench.asm with nasm into tools/runtimes/games/DOS/Pockette_Bench/ (tests/test_runtimes.sh checks the committed one).
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
nasm -f bin -o "${1:-$HERE/../games/DOS/Pockette_Bench/PBENCH.COM}" "$HERE/pbench.asm"
