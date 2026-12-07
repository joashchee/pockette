#!/bin/sh
# tools/sync-r3i6nos-theme.sh <r3i6nos checkout>
# Copies r3i6nos's LOVE theme (the Lua files of theme/ and the Lua tables of theme/font/ansiapps-mono/) into the image's pockette-theme package,
# for LOVE games written for r3i6nos (they read R3I6NOS_THEME or /opt/loveos/theme; docs/RUNTIMES.md). Never edited here: change it in r3i6nos
# and sync again. Writes SOURCE.txt (commit, date, and each file's SHA-256); tests/test_runtimes.sh checks the copies against it.
set -eu
SRC=${1:?usage: $0 <r3i6nos checkout>}
HERE=$(cd "$(dirname "$0")/.." && pwd)
DST=$HERE/image/br2-external/package/pockette-theme/theme
[ -f "$SRC/theme/r3i6nos_ansiapps.lua" ] || { echo "no theme/r3i6nos_ansiapps.lua in $SRC" >&2; exit 2; }
rm -rf "$DST"; mkdir -p "$DST/font/ansiapps-mono"
for f in "$SRC"/theme/*.lua; do cp "$f" "$DST/"; done
for f in "$SRC"/theme/font/ansiapps-mono/*.lua; do cp "$f" "$DST/font/ansiapps-mono/"; done
# the font is MIT since 2026-12-07 (the maintainer; r3i6nos's README.txt there still says OFL): the same licence files as the installer's copy
cp "$HERE/installer/app/public/fonts/ansiapps/LICENSE-MIT" "$HERE/installer/app/public/fonts/ansiapps/NOTICE" "$DST/font/ansiapps-mono/"
commit=$(git -C "$SRC" log -1 --format='%H %cs' -- theme 2>/dev/null || echo "unknown")
{ echo "r3i6nos theme/ (MIT) and theme/font/ansiapps-mono/ (ANSIapps Mono, MIT), Lua files only, at r3i6nos commit $commit"
  echo "copied by tools/sync-r3i6nos-theme.sh; never edited here"
  ( cd "$DST" && find . -type f ! -name SOURCE.txt | LC_ALL=C sort | while read -r f; do
      if command -v sha256sum >/dev/null 2>&1; then sha256sum "$f"; else shasum -a 256 "$f"; fi; done ) } > "$DST/SOURCE.txt"
echo "synced $(grep -c '  ./' "$DST/SOURCE.txt") files from $commit"
