#!/bin/bash
# Builds the image's root file system in Docker (Colima or Docker Desktop must be running). Output: build-out/rootfs.ext4
# usage: image/build.sh [--modules ~/pk-treeos-modules.tgz] [--nttplay DIR] [--ntt DIR] [--playfont DIR] [--hydrolik DIR] [--nttfiles DIR] [--mididos DIR] [--launcher DIR] [--config stage1|stage2|dos] [--jobs N] [--legal] [--full-kernel]   (dos: graphics and the DOS runtime; its own output folder; hours the first time)
# --nttplay: a folder with nttplay, NOTICE and SOURCE as the shared packages' own R36S build makes it (never committed here: proprietary, R36S-only grant); it wins over --ntt's nttplay
# --ntt: a folder with nttplay/ and nttview/ subfolders (each binary with its NOTICE and SOURCE); the graphics image installs them
# --hydrolik: a folder with Hydrolik.deb as Hydrolik's own build makes it (proprietary, free for the R36S: never committed here; releases carry it as a binary, decided 2026-12-14); the graphics image installs it
# --playfont: a folder with PlayFont.deb as PlayFont's own build makes it (closed source, sold: never committed here; releases carry it as a binary, decided 2026-12-12); the graphics image installs it
# --nttfiles: a folder with NTTFiles.deb as NTTFiles's own build makes it; the graphics image installs it (docs/NTTFILES.md)
# --mididos: build mididos (GPL-2.0-or-later, the only DOS engine) from a local checkout, for trying work in progress; without it the graphics image builds the pinned commit, the only kind a release takes (docs/DOS-RUNTIME.md)
# --launcher: a folder with LAUNCHER.EXE and its notices as its own build makes it (ansiapps' DOS launcher, closed source: never committed here); the graphics image installs it and the menu's DOS item opens it (docs/DOS-LAUNCHER.md)
# --legal: also make the source archive a release needs (legal-info.tgz for dos, about 835 MB; stage1 and stage2 make theirs anyway) and copy Buildroot's tarball beside it
# --full-kernel: (stage2, dos) the kernel without trim.fragment, to compare with or to try when a driver seems missing. Not for a release: outputs end in -full
# --jobs: parallel compiles per package (default: CPUs + 1). The dos config builds host clang for Panfrost: use --jobs 2 in an 8 GB VM (5 jobs ran out of memory, exit 137).
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd); REPO=$(cd "$HERE/.." && pwd)
BR_VERSION=2026.02.3
BR_SHA256=5a59e7501b0b4ec52c41f4bfa79412320e0b37eae5f719605a258e8d0c6fc7fb   # buildroot.org's own .sign file for that tarball
MODULES=""; NTT=""; NTTPLAY=""; PLAYFONT=""; HYDROLIK=""; NTTFILES=""; MIDIDOS=""; LAUNCHER=""; CONFIG=stage1; JOBS=0; LEGAL=""; FULL=""
while [ $# -gt 0 ]; do case $1 in --modules) shift; MODULES=$1;; --ntt) shift; NTT=$1;; --nttplay) shift; NTTPLAY=$1;; --playfont) shift; PLAYFONT=$1;; --hydrolik) shift; HYDROLIK=$1;; --nttfiles) shift; NTTFILES=$1;; --mididos) shift; MIDIDOS=$1;; --launcher) shift; LAUNCHER=$1;; --config) shift; CONFIG=$1;; --jobs) shift; JOBS=$1;; --legal) LEGAL=1;; --full-kernel) FULL=1;; *) echo "usage: $0 [--modules FILE] [--nttplay DIR] [--ntt DIR] [--playfont DIR] [--hydrolik DIR] [--nttfiles DIR] [--mididos DIR] [--launcher DIR] [--config stage1|stage2|dos] [--jobs N] [--legal] [--full-kernel]"; exit 2;; esac; shift; done
[ -z "$FULL" ] || { [ "$CONFIG" != stage1 ] && [ -z "$LEGAL" ]; } || { echo "--full-kernel is for stage2 or dos, without --legal"; exit 2; }
# the build runs in a Docker VM that shares only the home folder: an input folder elsewhere (a temp folder) is mounted EMPTY, and the build then quietly leaves that part out
for _d in "$MODULES" "$NTT" "$NTTPLAY" "$PLAYFONT" "$HYDROLIK" "$NTTFILES" "$MIDIDOS" "$LAUNCHER"; do
  [ -n "$_d" ] || continue
  _p=$(cd "$(dirname "$_d")" 2>/dev/null && pwd)/$(basename "$_d")
  case $_p in "$HOME"/*) ;; *) echo "$_d is outside $HOME: the Docker VM would see it empty. Put it under your home folder (build-out/inputs/ is fine)."; exit 2;; esac
done
# a Docker config that names a credential helper which is not installed (docker-credential-desktop) breaks every pull: use an empty config then
if grep -q '"credsStore"' "$HOME/.docker/config.json" 2>/dev/null && ! command -v "docker-credential-$(python3 -c "import json,os;print(json.load(open(os.path.expanduser('~/.docker/config.json'))).get('credsStore',''))")" >/dev/null 2>&1; then
  DH=$(docker context inspect --format '{{.Endpoints.docker.Host}}' 2>/dev/null || true)
  export DOCKER_CONFIG="${TMPDIR:-/tmp}/pk-docker-config"; mkdir -p "$DOCKER_CONFIG"; echo '{}' > "$DOCKER_CONFIG/config.json"
  [ -n "$DH" ] && export DOCKER_HOST="$DH"
fi
docker info >/dev/null 2>&1 || { echo "Docker is not running (try: colima start --cpu 4 --memory 8 --disk 60)"; exit 1; }
OUT="$REPO/build-out"; mkdir -p "$OUT"
BUILDER=$(sh "$HERE/builder.sh")   # r3i6nos's shared Buildroot image, or image/docker/ built here
echo "building in $BUILDER"
MOUNT=(); [ -n "$MODULES" ] && MOUNT=(-v "$(cd "$(dirname "$MODULES")" && pwd)/$(basename "$MODULES"):/modules.tgz:ro")
[ -n "$NTT" ] && MOUNT+=(-v "$(cd "$NTT" && pwd):/ntt:ro")
[ -n "$NTTPLAY" ] && MOUNT+=(-v "$(cd "$NTTPLAY" && pwd):/nttplay:ro")
[ -n "$PLAYFONT" ] && MOUNT+=(-v "$(cd "$PLAYFONT" && pwd):/playfont:ro")
[ -n "$HYDROLIK" ] && MOUNT+=(-v "$(cd "$HYDROLIK" && pwd):/hydrolik:ro")
[ -n "$NTTFILES" ] && MOUNT+=(-v "$(cd "$NTTFILES" && pwd):/nttfiles:ro")
[ -n "$MIDIDOS" ] && MOUNT+=(-v "$(cd "$MIDIDOS" && pwd):/mididos:ro")
[ -n "$LAUNCHER" ] && MOUNT+=(-v "$(cd "$LAUNCHER" && pwd):/launcher:ro")
docker run --rm -e LEGAL="$LEGAL" -e FULL="$FULL" -e CONFIG="$CONFIG" -e JOBS="$JOBS" -e BR_VERSION="$BR_VERSION" -e BR_SHA256="$BR_SHA256" \
  -v "$REPO":/repo:ro -v pockette-br-build:/build -v pockette-br-dl:/dl -v "$OUT":/artifacts ${MOUNT[@]+"${MOUNT[@]}"} \
  "$BUILDER" bash /repo/image/docker/inside-build.sh
[ "$CONFIG" = stage1 ] && echo "built: $OUT/rootfs.ext4" || echo "built: $OUT/rootfs-$CONFIG${FULL:+-full}.ext4"
