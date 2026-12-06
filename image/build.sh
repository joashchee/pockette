#!/bin/bash
# Builds the image's root file system in Docker (Colima or Docker Desktop must be running). Output: ~/pockette-build/rootfs.ext4
# usage: image/build.sh [--modules ~/pk-treeos-modules.tgz]
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd); REPO=$(cd "$HERE/.." && pwd)
BR_VERSION=2026.02.3
BR_SHA256=5a59e7501b0b4ec52c41f4bfa79412320e0b37eae5f719605a258e8d0c6fc7fb   # buildroot.org's own .sign file for that tarball
MODULES=""
while [ $# -gt 0 ]; do case $1 in --modules) shift; MODULES=$1;; *) echo "usage: $0 [--modules FILE]"; exit 2;; esac; shift; done
docker info >/dev/null 2>&1 || { echo "Docker is not running (try: colima start --cpu 4 --memory 8 --disk 60)"; exit 1; }
OUT="$HOME/pockette-build"; mkdir -p "$OUT"
docker build -q -t pockette-br "$HERE/docker" >/dev/null
MOUNT=(); [ -n "$MODULES" ] && MOUNT=(-v "$(cd "$(dirname "$MODULES")" && pwd)/$(basename "$MODULES"):/modules.tgz:ro")
docker run --rm -e BR_VERSION="$BR_VERSION" -e BR_SHA256="$BR_SHA256" \
  -v "$REPO":/repo:ro -v pockette-br-build:/build -v pockette-br-dl:/dl -v "$OUT":/artifacts "${MOUNT[@]}" \
  pockette-br bash /repo/image/docker/inside-build.sh
echo "built: $OUT/rootfs.ext4"
