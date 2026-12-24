#!/bin/sh
# tools/sync-r3i6nos-theme.sh <r3i6nos checkout> [font table folder]
# Copies r3i6nos's LOVE theme (the Lua files of theme/ and the Lua tables of theme/font/ansiapps-mono/) into the image's pockette-theme package,
# the tables from the second folder when it is given (the ansiapps UI kit's, made from ansiapps-mono-font and newer than r3i6nos's),
# for LOVE games written for r3i6nos (they read R3I6NOS_THEME or /opt/loveos/theme; docs/RUNTIMES.md). Never edited here: change it in r3i6nos
# and sync again. Writes SOURCE.txt (commit, date, and each file's SHA-256); tests/test_runtimes.sh checks the copies against it.
set -eu
SRC=${1:?usage: $0 <r3i6nos checkout> [font table folder]}
FONT=${2:-$SRC/theme/font/ansiapps-mono}
[ -f "$FONT/ansiapps_mono10x20.lua" ] || { echo "no ansiapps_mono10x20.lua in $FONT" >&2; exit 2; }
HERE=$(cd "$(dirname "$0")/.." && pwd)
DST=$HERE/image/br2-external/package/pockette-theme/theme
[ -f "$SRC/theme/r3i6nos_ansiapps.lua" ] || { echo "no theme/r3i6nos_ansiapps.lua in $SRC" >&2; exit 2; }
rm -rf "$DST"; mkdir -p "$DST/font/ansiapps-mono"
for f in "$SRC"/theme/*.lua; do cp "$f" "$DST/"; done
for f in "$FONT"/*.lua; do cp "$f" "$DST/font/ansiapps-mono/"; done
# the font is MIT: its licence as r3i6nos carries it, with the same NOTICE as the installer's copy
cp "$FONT/LICENSE-MIT" "$HERE/installer/app/public/fonts/ansiapps/NOTICE" "$DST/font/ansiapps-mono/"
commit=$(git -C "$SRC" log -1 --format='%H %cs' -- theme 2>/dev/null || echo "unknown")
{ echo "r3i6nos theme/ (MIT) and theme/font/ansiapps-mono/ (ANSIapps Mono, MIT), Lua files only, at r3i6nos commit $commit"
  [ -z "${2:-}" ] || echo "the font tables: the ansiapps UI kit's, at its commit $(git -C "$FONT" log -1 --format='%h %cs' -- . 2>/dev/null || echo unknown)"
  echo "copied by tools/sync-r3i6nos-theme.sh; never edited here"
  ( cd "$DST" && find . -type f ! -name SOURCE.txt | LC_ALL=C sort | while read -r f; do
      if command -v sha256sum >/dev/null 2>&1; then sha256sum "$f"; else shasum -a 256 "$f"; fi; done ) } > "$DST/SOURCE.txt"
echo "synced $(grep -c '  ./' "$DST/SOURCE.txt") files from $commit"
