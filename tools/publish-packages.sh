#!/bin/bash
# tools/publish-packages.sh [--publish] FILE.deb...: makes the package catalog (docs/PACKAGES-OTA.md) from the files, signs it with the
# release key on the maintainer's Mac (minisign asks for its password) and, only with --publish, uploads it and the files to the
# "packages" release on GitHub. The catalog lists exactly the files named: name every package it should hold.
# env: POCKETTE_MINISIGN_KEY (default ~/.minisign/pockette-release.key). Never on CI.
set -euo pipefail
REPO=$(cd "$(dirname "$0")/.." && pwd)
PUBLISH=0; [ "${1:-}" = --publish ] && { PUBLISH=1; shift; }
[ $# -gt 0 ] || { echo "usage: $0 [--publish] FILE.deb..." >&2; exit 2; }
command -v minisign >/dev/null || { echo "minisign is not installed (brew install minisign)" >&2; exit 1; }
KEY=${POCKETTE_MINISIGN_KEY:-$HOME/.minisign/pockette-release.key}
[ -f "$KEY" ] || { echo "no secret key at $KEY (set POCKETTE_MINISIGN_KEY)" >&2; exit 1; }
OUT="$REPO/build-out/catalog"
python3 -I "$REPO/tools/catalog.py" "$OUT" https://github.com/joashchee/pockette/releases/download/packages "$@"
minisign -S -s "$KEY" -m "$OUT/index.json"
minisign -V -p "$REPO/image/br2-external/board/r36s/overlay/usr/share/pockette/packages.pub" -m "$OUT/index.json" >/dev/null ||
  { echo "the signature does not check against the image's key: wrong secret key?" >&2; exit 1; }
if [ "$PUBLISH" = 0 ]; then echo "made $OUT (not uploaded; --publish uploads)"; exit 0; fi
gh release view packages --repo joashchee/pockette >/dev/null 2>&1 ||
  gh release create packages --repo joashchee/pockette --prerelease --title "Packages" --notes "Apps and tools for pockette-pkg."
# the files first, the list that names them last
gh release upload packages --repo joashchee/pockette --clobber "$@"
gh release upload packages --repo joashchee/pockette --clobber "$OUT/index.json" "$OUT/index.json.minisig"
