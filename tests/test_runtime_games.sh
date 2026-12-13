#!/bin/sh
# Runs every benchmark game on a real engine in Docker (tests/runtimes/e2e-games.sh, Debian 12 arm64, virtual display) and checks each wrote its log.
# The logs go to build-out/runtime-games/. The pinned PortMaster files are cached in the Docker volume pockette-rt-cache.
# usage: sh tests/test_runtime_games.sh      (needs Docker; downloads Debian packages and the three PortMaster files; Ren'Py comes from build-out/renpy-runtime the first time)
HERE=$(cd "$(dirname "$0")" && pwd); REPO=$(cd "$HERE/.." && pwd)
mkdir -p "$REPO/build-out/runtime-games"
out=$(docker run --rm --platform linux/arm64 -v "$HERE/runtimes":/e:ro -v "$REPO/tools/runtimes/games":/g:ro -v "$REPO/build-out/renpy-runtime/renpy-8.3.4-aarch64":/built-renpy:ro -v pockette-rt-cache:/cache \
  -v "$REPO/build-out/runtime-games":/out debian:12 sh /e/e2e-games.sh 2>&1)
echo "$out"
echo "$out" | grep -q '^GAME .* FAIL' && { echo "SOME FAILED"; exit 1; }
echo "$out" | grep -q '^GAME love115 PASS' || { echo "SOME FAILED (no result)"; exit 1; }
echo "ALL PASSED (SKIP lines are not passes)"
