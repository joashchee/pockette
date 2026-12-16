#!/bin/sh
# Tests pockette_dpad.h (Solarus's patch 0003: the R36S's D-pad of four buttons is hat 0 too) with a virtual SDL joystick, in a Debian
# container with SDL 2. Says nothing about Solarus on the unit. Skips without Docker.
# usage: sh tests/test_solarus_dpad.sh
HERE=$(cd "$(dirname "$0")" && pwd); REPO=$(cd "$HERE/.." && pwd)
docker info >/dev/null 2>&1 || { echo "SKIP Docker is not running"; exit 0; }
SH36=${R36S_IMAGE_SH:-$REPO/tools/r36s-image.sh}   # the shared image has SDL's headers already
IMG=$(bash "$SH36" build 2>/dev/null) || IMG=
exec docker run --rm --user root -v "$REPO":/repo:ro "${IMG:-debian:12-slim}" sh -c '
  command -v g++ >/dev/null && [ -f /usr/include/SDL2/SDL.h ] || { apt-get update -qq >/dev/null && apt-get install -y -qq g++ libsdl2-dev >/dev/null 2>&1; } || exit 1
  g++ -Wall -I/repo/image/br2-external/package/solarus-pockette $(sdl2-config --cflags) /repo/tests/solarus_dpad/test.cpp -o /tmp/t $(sdl2-config --libs) && /tmp/t && echo ALL PASSED'
