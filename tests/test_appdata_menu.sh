#!/bin/sh
# Tests the menu's dialogs for an app's data on the two cards (usr/lib/pockette/appdata.sh, pockette-menu), on fake cards with the real
# engine (python3). usage: sh tests/test_appdata_menu.sh [shell]
SH=${1:-sh}
HERE=$(cd "$(dirname "$0")" && pwd); OV="$HERE/../image/br2-external/board/r36s/overlay"
W=$(mktemp -d "${TMPDIR:-/tmp}/pk-appmenu.XXXXXX") || exit 1; trap 'rm -rf "$W"' EXIT
fail=0; ok() { echo "ok   $1"; }; bad() { echo "FAIL $1"; fail=1; }
R=$W/root; B=$W/bin; mkdir -p "$B"
for c in pockette-cue pockette-sound pockette-battery evtest amixer; do printf '#!/bin/sh\nexit 0\n' > "$B/$c"; chmod +x "$B/$c"; done
printf '#!/bin/sh\n[ "$1" = --have ] && exit 0\necho ran >> "%s/ran"\n' "$W" > "$B/pockette-run-nttfiles"; chmod +x "$B/pockette-run-nttfiles"
export PATH="$B:$OV/usr/bin:$PATH" PK_ROOT="$R" PK_LIB="$OV/usr/lib/pockette" PK_ROMS="$R/roms" PK_ROMS2="$R/roms2" PK_NAP=0
reset() {
  rm -rf "$R" "$W/ran"; mkdir -p "$R/run/pockette" "$R/proc" "$R/boot" "$R/roms/NTTFiles" "$R/roms2"
  echo save > "$R/roms/NTTFiles/settings.conf"; printf 'x %s exfat rw 0 0\n' "$R/roms2" > "$R/proc/mounts"
  printf 'SYSTEM_AT=%s\nSYSTEM_FS=exfat\nDATA_AT=%s\nDATA_FS=exfat\nDATA_STATE=open\n' "$R/roms" "$R/roms2" > "$R/run/pockette/cards"
  # the cards file holds paths as the unit sees them; here they are under the fake root, so PK_ROOT is not added to them again
}
pick() { printf "$1" > "$W/keys"; PK_KEYFILE="$W/keys" $SH "$OV/usr/bin/pockette-menu" --item NTTFiles > "$W/out" 2>&1 < /dev/null; }
reset; pick 'a\neof\n'
grep -q 'has data on the games card' "$W/out" && [ -f "$R/roms/NTTFiles/settings.conf" ] && [ -f "$W/ran" ] && ok "Not now (the first choice): nothing moves, the app starts" || bad "not now: $(cat "$W/out")"
reset; pick 'down\na\neof\n'
[ -f "$R/roms2/NTTFiles/settings.conf" ] && [ ! -e "$R/roms/NTTFiles" ] && [ -f "$W/ran" ] && ok "Move all: on the data card, gone from the games card" || bad "move: $(cat "$W/out")"
reset; pick 'down\ndown\na\neof\n'; rm "$W/ran"; pick 'eof\n'
! grep -q 'has data on the games card' "$W/out" && [ -f "$R/roms/NTTFiles/settings.conf" ] && ok "Keep: not asked again" || bad "keep: $(cat "$W/out")"
reset; mkdir -p "$R/roms2/NTTFiles"; echo other > "$R/roms2/NTTFiles/other"; pick 'down\na\neof\n'
grep -q 'has data on both cards' "$W/out" && [ -f "$R/roms2/NTTFiles/settings.conf" ] && [ -f "$R/roms2/NTTFiles/other" ] && ok "Merge into the data card" || bad "merge: $(cat "$W/out")"
reset; pick 'down\na\neof\n'; rm "$W/ran"; printf 'SYSTEM_AT=%s\nSYSTEM_FS=exfat\nDATA_AT=\nDATA_FS=\nDATA_STATE=none\n' "$R/roms" > "$R/run/pockette/cards"; pick 'a\neof\n'
grep -q 'on a data card that is not in' "$W/out" && [ ! -f "$W/ran" ] && ok "Needs the data card: Quit (the first choice) starts nothing" || bad "needs card: $(cat "$W/out")"
pick 'down\na\neof\n'; [ -f "$W/ran" ] && ok "Use the games card starts it" || bad "use games card: $(cat "$W/out")"
exit $fail
