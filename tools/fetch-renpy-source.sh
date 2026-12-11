#!/bin/sh
# Fetches the source of the Ren'Py in the graphics image (docs/SOURCE-OFFER.md): Ren'Py's LGPL-2.1+ parts need their source offered with the binary.
# The image's Ren'Py is built by tools/renpy-build from these: renpy, renpy-build (which carries the tarballs of Python, SDL2, FFmpeg and the
# other libraries it builds) and pygame_sdl2, pinned by SHA-256; and the three libraries renpy-build clones with git (aom, libavif, libyuv),
# taken at the commits its tasks name and packed with git archive (the commit is the pin).
# usage: tools/fetch-renpy-source.sh [OUTDIR]   (default build-out/source); then image/release.sh ... --extra for each file it lists.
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
fetch pygame_sdl2-renpy-$TAG-source.tar.gz "https://github.com/renpy/pygame_sdl2/archive/refs/tags/renpy-$TAG.tar.gz" bb739c5fab2e61d97a7355dcb94633dcf4d23f344a4b7cb2fc7a6599795ca862
pack() {   # pack NAME URL COMMIT: the tree at COMMIT as NAME-<commit>.tar.gz (git checks the content against the commit)
  f=$OUT/$1-$(echo "$3" | cut -c1-12).tar.gz
  if [ -s "$f" ]; then echo "have ${f##*/}"; return 0; fi
  w=$(mktemp -d "${TMPDIR:-/tmp}/pk-src.XXXXXX") || exit 1
  git -C "$w" init -q && git -C "$w" fetch -q --depth 1 "$2" "$3" || { rm -rf "$w"; echo "could not fetch $1 at $3" >&2; exit 1; }
  git -C "$w" archive --format=tar --prefix="$1/" FETCH_HEAD | gzip -n > "$f.part" && mv "$f.part" "$f"
  rm -rf "$w"; echo "fetched ${f##*/}"
}
pack aom https://aomedia.googlesource.com/aom bcfe6fbfed315f83ee8a95465c654ee8078dbff9        # tag v3.5.0 (tasks/aom.py)
pack libavif https://github.com/AOMediaCodec/libavif 6ab53189045e7a6fe0bd93d14977b2a4f8efa5e9  # tag v0.11.1 (tasks/libavif.py)
pack libyuv https://chromium.googlesource.com/libyuv/libyuv 331c361581896292fb46c8c6905e41262b7ca95f   # tasks/libyuv.py
echo; echo "for image/release.sh:"; for f in "$OUT"/*.tar.gz; do printf ' --extra %s' "$f"; done; echo
