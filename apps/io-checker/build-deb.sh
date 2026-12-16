#!/bin/bash
# apps/io-checker/build-deb.sh [--clean-room]
#
# IO Checker for Pockette (docs/IO-CHECKER.md): build-out/io-checker/IO_Checker_Native.deb (package r36s-io-checker, arm64) and the LÖVE
# copy, IO_Checker.love. Needs only Docker (Colima on an Apple chip). --clean-room also installs the .deb in a clean Debian 12 with
# pockette-apps, as the unit does, and runs its self-test from /data/apps/io-checker/.
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd); REPO=$(cd "$HERE/../.." && pwd); OUT=$REPO/build-out/io-checker
CLEAN=0; case ${1:-} in --clean-room) CLEAN=1 ;; "") ;; *) echo "usage: $0 [--clean-room]" >&2; exit 2 ;; esac
VERSION=2.1
mkdir -p "$OUT"
python3 - "$HERE/love" "$OUT/IO_Checker.love" <<'PY'
import sys, zipfile
from pathlib import Path
with zipfile.ZipFile(sys.argv[2], "w", zipfile.ZIP_DEFLATED) as z:
    for f in sorted(Path(sys.argv[1]).glob("*.lua")):
        z.writestr(zipfile.ZipInfo(f.name, (2026, 1, 1, 0, 0, 0)), f.read_bytes(), zipfile.ZIP_DEFLATED)
PY
IMG=$("$REPO/tools/r36s-image.sh" build)
docker run --rm --platform linux/arm64 -e VERSION="$VERSION" -v "$REPO":/src:ro -v "$OUT":/out "$IMG" bash -euc '
  A=/src/apps/io-checker; P=$(mktemp -d); D=$P/usr/share/doc/io-checker
  mkdir -p "$P/DEBIAN" "$P/usr/games" "$D"
  gcc -std=gnu11 -Wall -Wextra -O2 -mcpu=cortex-a35 -I"$A/ui/r36s" -o "$P/usr/games/io-checker" "$A/io_checker.c" $(pkg-config --cflags --libs sdl2) -lm
  strip "$P/usr/games/io-checker"
  cp /src/LICENSE "$D/copyright"
  cp "$A/ui/r36s/font/ansiapps-mono/LICENSE-MIT" "$A/ui/r36s/font/ansiapps-mono/README.txt" "$D/"
  printf "Package: r36s-io-checker\nVersion: %s\nArchitecture: arm64\nMaintainer: ANSI Apps <noreply@ansiapps.com>\nDepends: libsdl2-2.0-0\nDescription: IO Checker: input and output checks for the R36S\n" "$VERSION" > "$P/DEBIAN/control"
  find "$P" -exec touch -h -d "2026-01-01 00:00:00 UTC" {} +
  dpkg-deb --root-owner-group -Zxz --build "$P" /out/IO_Checker_Native.deb >/dev/null
  cd /tmp && SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy "$P/usr/games/io-checker" --selftest'
if [ "$CLEAN" = 1 ]; then
  CIMG=$("$REPO/tools/r36s-image.sh" clean)
  docker run --rm --platform linux/arm64 -v "$REPO":/src:ro -v "$OUT":/out:ro "$CIMG" bash -euc '
    OV=/src/image/br2-external/board/r36s/overlay; R=$(mktemp -d)
    mkdir -p "$R/proc" "$R/roms/pockette/install" "$R/data"
    printf "x %s exfat rw 0 0\n" "$R/roms" > "$R/proc/mounts"
    cp /out/IO_Checker_Native.deb "$R/roms/pockette/install/"
    export PK_ROOT=$R PK_LIB=$OV/usr/lib/pockette
    sh "$OV/usr/bin/pockette-apps" install
    cd /tmp && SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy "$R/data/apps/io-checker/usr/games/io-checker" --selftest'
fi
echo "built $OUT/IO_Checker_Native.deb and IO_Checker.love"
