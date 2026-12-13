#!/bin/sh
# Tests pockette-persist (the saved settings on the data card, docs/DATA-CARD.md) against a fake boot drive and data card.
# usage: sh tests/test_persist.sh [shell]
SH=${1:-sh}
HERE=$(cd "$(dirname "$0")" && pwd); OV="$HERE/../image/br2-external/board/r36s/overlay"
W=$(mktemp -d "${TMPDIR:-/tmp}/pk-persist.XXXXXX") || exit 1; trap 'rm -rf "$W"' EXIT
fail=0; ok() { echo "ok   $1"; }; bad() { echo "FAIL $1"; fail=1; }
R=$W/root; B=$R/boot; C=$R/roms2/pockette/settings
reset() { rm -rf "$R"; mkdir -p "$R/run/pockette" "$B/pockette" "$R/roms2"; printf 'DATA_AT=/roms2\nDATA_STATE=open\n' > "$R/run/pockette/cards"; }
run() { PK_ROOT="$R" PK_LIB="$OV/usr/lib/pockette" $SH "$OV/usr/bin/pockette-persist" "$@" > "$W/out" 2>&1; }
is() { [ "$(cat "$1" 2>/dev/null)" = "$2" ]; }
reflash() { rm -rf "$B"; mkdir -p "$B/pockette"; }
reset; echo 8 > "$B/pockette/timezone"; echo 120 > "$B/pockette-volume"; echo 1000 > "$B/pockette/clock.txt"; : > "$B/pockette/clock-asked"
run; is "$C/timezone" 8 && is "$C/volume" 120 && [ -f "$C/clock-asked" ] && [ -f "$R/roms2/.r3i6nos-card" ] && ok "saved to the card, which gets an id" || bad "save: $(cat "$W/out")"
reflash; run; is "$B/pockette/timezone" 8 && is "$B/pockette-volume" 120 && [ -f "$B/pockette/clock-asked" ] && ok "restored onto a new system card" || bad "restore: $(cat "$W/out")"
echo -3 > "$B/pockette/timezone"; run; is "$C/timezone" -3 && ok "a change here goes to the card" || bad "change here"
echo 2 > "$C/timezone"; run; is "$B/pockette/timezone" 2 && ok "a change on the card comes here" || bad "change there"
rm "$B/pockette-volume"; run; [ ! -e "$C/volume" ] && [ ! -e "$B/pockette-volume" ] && ok "deleted here: the card's copy goes" || bad "delete"
echo 500 > "$C/clock.txt"; run; is "$C/clock.txt" 1000 && ok "the later time wins" || bad "clock"
reflash; echo 5 > "$B/pockette/timezone"; run; is "$B/pockette/timezone" 2 && grep -rq '^5$' "$C/.merge-conflicts" && ok "no last sync: the card wins, the other kept" || bad "first meeting"
reflash; echo 99 > "$C/timezone"; echo 'rm -rf /' > "$C/output"; ln -s /etc/hosts "$C/usb-audio"; run
[ ! -e "$B/pockette/timezone" ] && [ ! -e "$B/pockette-output" ] && [ ! -e "$B/pockette-usb-audio" ] && is "$C/timezone" 99 && ok "bad files and links are left alone" || bad "bad input: $(cat "$W/out")"
reset; printf 'DATA_AT=\nDATA_STATE=none\n' > "$R/run/pockette/cards"; echo 8 > "$B/pockette/timezone"; run
[ ! -e "$C" ] && grep -q 'no data card' "$W/out" && ok "no data card: nothing" || bad "no card"
exit $fail
