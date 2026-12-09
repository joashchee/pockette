#!/bin/bash
# Lays the finished renpy-build tree out as Ren'Py's own Linux folder (what the image's Buildroot package copies): build-out/renpy-runtime/renpy-8.3.4-aarch64/
#   renpy/ (the engine's scripts, compiled), lib/py3-linux-aarch64/ (the built Python, librenpython.so, the launchers), lib/python3.9/ (its library),
#   startRENPY (renpy.sh) and startRENPY.py (renpy.py), the names the launcher script pockette-run-renpy uses.
# The built library lists libGL.so.1 as needed but calls no GL function of it (SDL finds them at run time through EGL/GLES on the unit): that entry is removed.
# Not the proprietary parts: no Live2D, no Steamworks. usage: tools/renpy-build/assemble.sh (after build.sh)
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd); REPO=$(cd "$HERE/../.." && pwd)
SRC=$REPO/build-out/renpy-build/renpy-build/renpy; OUT=$REPO/build-out/renpy-runtime
[ -f "$SRC/lib/py3-linux-aarch64/librenpython.so" ] || { echo "run build.sh first" >&2; exit 1; }
mkdir -p "$OUT"
docker build -q -t pockette-renpy-build "$HERE" >/dev/null
docker run --rm -v "$SRC":/src:ro -v "$OUT":/out -v "$HERE/assemble-inside.sh":/inside.sh:ro pockette-renpy-build bash /inside.sh
