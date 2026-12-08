#!/bin/sh
# Opens the image's default sound device (/etc/asound.conf) with the image's alsa-lib in Docker, against a stand-in for the R36S sound card
# (tests/alsa/rkhw.c, the card's limits), in each output mode, with aplay and SDL2 as the runtimes open it. The unit's first Runtime check
# (2026-12-07) had every runtime abort in alsa-lib on its first sound; this is that failure, caught before a card is written.
# usage: sh tests/test_alsa_default.sh      (needs Docker; downloads Debian packages and alsa-lib the first time, cached in pockette-rt-cache)
HERE=$(cd "$(dirname "$0")" && pwd); REPO=$(cd "$HERE/.." && pwd)
out=$(docker run --rm -v "$HERE/alsa":/a:ro -v "$REPO/image/br2-external/board/r36s/overlay/etc/asound.conf":/conf/asound.conf:ro \
  -v pockette-rt-cache:/cache debian:12 bash /a/in-container.sh 2>&1)
echo "$out"
echo "$out" | grep -q '^ALSA .* FAIL' && { echo "SOME FAILED"; exit 1; }
echo "$out" | grep -q '^ALSA none sdl PASS' || { echo "SOME FAILED (no result)"; exit 1; }
echo "ALL PASSED"
