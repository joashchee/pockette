#!/bin/sh
# Keeps every unit's results from a Pockette card (the data card, which holds everything when one was in, or the BOOT drive), by unit ID, in units/ (ignored by git: raw device logs). Run it each time a card comes back.
# Nothing kept is ever lost: a file that changed keeps its old copy beside it. usage: tools/keep-reports.sh [CARD_DIR] [KEEP_DIR]; with no CARD_DIR, every mounted card with results
# Apps' own reports on a data card (<App>/*report*.txt, benchmark.txt) are kept under units/apps/<card id>/<App>/.
set -eu
if [ $# -eq 0 ]; then
  any=0; for v in "${PK_VOLUMES:-/Volumes}"/*; do
    [ -d "$v/pockette-units" ] && { any=1; echo "== $v"; sh "$0" "$v"; }
  done
  [ "$any" = 1 ] || { echo "no Pockette card with results mounted (nothing kept)"; exit 1; }
  exit 0
fi
BOOT=$1; KEEP=${2:-$(cd "$(dirname "$0")/.." && pwd)/units}
SRC=$BOOT/pockette-units
[ -d "$SRC" ] || { echo "no $SRC: put a Pockette card in (nothing kept)"; exit 1; }
keep() {   # keep SRC_DIR NAME [apps]: its files into KEEP/NAME (apps: only report and benchmark texts)
  u=$1; id=$2; only=${3:-}
  ( cd "$u" && find . -type f ! -name '._*' ! -name .DS_Store ) | while read -r f; do
    f=${f#./}; to=$KEEP/$id/$f
    [ -z "$only" ] || case ${f##*/} in *report*.txt|benchmark.txt) ;; *) continue ;; esac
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
# a data card's apps write their own reports in their own folders
card=$(sed -n 's/.*"id": *"\([0-9a-f]*\)".*/\1/p' "$BOOT/.r3i6nos-card" 2>/dev/null | head -n 1)
if [ -n "$card" ]; then
  for a in "$BOOT"/*/; do
    a=${a%/}; n=${a##*/}
    case $n in pockette|pockette-units|stock-card) continue ;; esac
    ls "$a"/*report*.txt "$a"/benchmark.txt 2>/dev/null | grep -q . && keep "$a" "apps/$card/$n" apps
  done
fi
[ "$found" = 1 ] || { echo "no unit folders in $SRC"; exit 1; }
