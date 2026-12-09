#!/bin/sh
# Fetches the source of the Ren'Py in the graphics image (docs/SOURCE-OFFER.md): Ren'Py's LGPL-2.1+ parts need their source offered with the binary.
# The image carries PortMaster-New's prebuilt 8.3.4; the final 8.3.4 tag of each repository is taken, pinned by SHA-256 (2026-12-09). It is not proven
# that PortMaster built exactly this tag: if a later build says otherwise, change the tag and the hashes here.
# usage: tools/fetch-renpy-source.sh [OUTDIR]   (default build-out/source); then: image/release.sh ... --extra OUTDIR/renpy-8.3.4.24120703-source.tar.gz --extra OUTDIR/renpy-build-8.3.4.24120703-source.tar.gz
set -eu
TAG=8.3.4.24120703
OUT=${1:-$(cd "$(dirname "$0")/.." && pwd)/build-out/source}
mkdir -p "$OUT"
fetch() {   # fetch FILE URL SHA256
  f=$OUT/$1
  if [ -f "$f" ] && [ "$(shasum -a 256 "$f" | cut -d' ' -f1)" = "$3" ]; then echo "have $1"; return 0; fi
  curl -fsSL -o "$f.part" "$2"
  [ "$(shasum -a 256 "$f.part" | cut -d' ' -f1)" = "$3" ] || { rm -f "$f.part"; echo "SHA-256 of $1 differs from the pinned one: not kept" >&2; exit 1; }
  mv "$f.part" "$f"; echo "fetched $1"
}
fetch renpy-$TAG-source.tar.gz "https://github.com/renpy/renpy/archive/refs/tags/$TAG.tar.gz" caf5dbb5d990aca4dc7fefe2549df178a181f9cc10d3f61955c7c0d240bc77db
fetch renpy-build-$TAG-source.tar.gz "https://github.com/renpy/renpy-build/archive/refs/tags/renpy-$TAG.tar.gz" 7a6b606ca064cc2a57782a86fcea8a2cd68f4d7368651118ebcc89fc85a2b26d
