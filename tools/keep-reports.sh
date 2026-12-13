#!/bin/sh
# Keeps every unit's results from a Pockette card, by unit ID, in units/ (ignored by git: raw device logs). Run it each time a card comes back.
# Nothing kept is ever lost: a file that changed keeps its old copy beside it. usage: tools/keep-reports.sh [BOOT_DIR] [KEEP_DIR]
set -eu
BOOT=${1:-/Volumes/BOOT}; KEEP=${2:-$(cd "$(dirname "$0")/.." && pwd)/units}
SRC=$BOOT/pockette-units
[ -d "$SRC" ] || { echo "no $SRC: put a Pockette card's BOOT drive in (nothing kept)"; exit 1; }
keep() {   # keep SRC_DIR NAME: its files into KEEP/NAME
  u=$1; id=$2
  ( cd "$u" && find . -type f ! -name '._*' ! -name .DS_Store ) | while read -r f; do
    f=${f#./}; to=$KEEP/$id/$f
    mkdir -p "$(dirname "$to")"
    if [ ! -e "$to" ]; then cp -p "$u/$f" "$to"; echo new
    elif ! cmp -s "$u/$f" "$to"; then
      old=$to.before-$(date +%Y%m%d-%H%M%S); n=1; while [ -e "$old" ]; do n=$((n+1)); old=${old%.[0-9]}.$n; done
      mv "$to" "$old"; cp -p "$u/$f" "$to"; echo changed
    fi
  done > "${TMPDIR:-/tmp}/keep-reports.$$"
  new=$(grep -c '^new$' "${TMPDIR:-/tmp}/keep-reports.$$" || true); changed=$(grep -c '^changed$' "${TMPDIR:-/tmp}/keep-reports.$$" || true)
  rm -f "${TMPDIR:-/tmp}/keep-reports.$$"
  echo "$id: $new new, $changed changed -> $KEEP/$id"
}
found=0
for u in "$SRC"/u-* "$SRC"/c-*; do
  [ -d "$u" ] || continue
  found=1; keep "$u" "${u##*/}"
done
# files a tester copied from the unit's original card (docs/TESTERS.md)
[ -d "$BOOT/stock-card" ] && keep "$BOOT/stock-card" stock-card
[ "$found" = 1 ] || { echo "no unit folders in $SRC"; exit 1; }
