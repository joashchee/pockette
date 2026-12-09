#!/bin/bash
# (tmp is a Docker volume: the host folder is mounted nodev, and debootstrap needs device nodes.)
# Builds Ren'Py from source for the R36S (linux aarch64) in Docker with renpy-build. Output: build-out/renpy-build/ (hours the first time; needs Docker/Colima, 30 GB).
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd); REPO=$(cd "$HERE/../.." && pwd)
OUT=$REPO/build-out/renpy-build; mkdir -p "$OUT"
TAG=8.3.4.24120703
[ -d "$OUT/renpy-build" ] || { mkdir -p "$OUT/renpy-build" && tar xzf "$REPO/build-out/source/renpy-build-$TAG-source.tar.gz" --exclude=.vscode --exclude=.gitmodules --exclude="*/.gitmodules" --exclude=.gitignore -C "$OUT/renpy-build" --strip-components=1; }
docker build -q -t pockette-renpy-build "$HERE" >/dev/null
docker run --rm --privileged -v "$OUT":/work -v pockette-renpy-tmp:/work/renpy-build/tmp -v "$HERE/run.sh":/run.sh:ro -e TAG=$TAG pockette-renpy-build \
  bash -c 'chown -R rb /work && su rb -c "bash /run.sh"'
