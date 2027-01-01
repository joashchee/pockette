#!/bin/sh
# Tests the board file and the panel carousel (docs/FIRST-RUN.md, docs/BOARD-FILE.md) against fakes: a face button writes the board file;
# a card with a good one is not asked; a bad or newer file means unknown; nothing pressed ends after three rounds with the failed cue and
# no file. Says nothing about a real R36S.
# usage: sh tests/test_carousel.sh   (SH=dash for dash)
HERE=$(cd "$(dirname "$0")" && pwd); REPO=$(cd "$HERE/.." && pwd); SH=${SH:-sh}
OV=$REPO/image/br2-external/board/r36s/overlay
W=$(mktemp -d "${TMPDIR:-/tmp}/pk-car.XXXXXX") || exit 1; trap 'rm -rf "$W"' EXIT
fail=0; ok() { echo "ok   $1"; }; bad() { echo "FAIL $1"; fail=1; }
chk() { if eval "$2"; then ok "$1"; else bad "$1"; fi; }
R=$W/root; B=$W/bin; mkdir -p "$R/run/pockette" "$R/etc" "$R/boot" "$B"
echo "0.0.13 (dos)" > "$R/etc/pockette-version"; echo u-test > "$R/run/pockette/unit-id"; echo "100.00 50.00" > "$R/proc.uptime"
printf '#!/bin/sh\necho "$1" >> "$PK_ROOT/cues"\n' > "$B/pockette-cue"; chmod +x "$B/pockette-cue"
export PK_ROOT=$R PK_LIB=$OV/usr/lib/pockette PATH="$B:$PATH"
BF=$R/boot/pockette/board.txt
run() {   # run KEYS...: the carousel with those lines as the keys
  printf '%s\n' "$@" eof > "$W/keys"; : > "$R/cues"
  PK_KEYFILE="$W/keys" $SH -c '. "$PK_LIB/common.sh"; . "$PK_LIB/ui.sh"; . "$PK_LIB/stage.sh"; . "$PK_LIB/panel.sh"; keys_start; panel_carousel' > "$W/screen" 2>&1
}
run a
chk "it asks, with the attention cue" "grep -q 'CAN YOU SEE THIS' $W/screen && grep -q 'Screen: Panel 4' $W/screen && head -n 1 $R/cues | grep -q attention"
chk "a face button writes the board file (format 1, confirmed by the carousel)" "grep -qx 'format: 1' $BF && grep -qx 'panel: panel4' $BF && grep -qx 'confirmed-by: carousel' $BF && grep -q '^by: pockette 0.0.13' $BF"
chk "and plays done; no .tmp is left" "tail -n 1 $R/cues | grep -q done && [ ! -e $BF.tmp ]"
run a
chk "a card with a board file is not asked" "[ ! -s $R/cues ] && ! grep -q 'CAN YOU SEE' $W/screen"
printf 'format: 2\npanel: panel4\nconfirmed-by: installer\n' > "$BF"; run y
chk "a newer format means unknown: asked, and written anew" "grep -qx 'format: 1' $BF"
printf 'format: 1\r\npanel: panel4\r\nconfirmed-by: installer\r\n' > "$BF"; run a
chk "the installer's file (even with CR line ends) is taken as it is" "[ ! -s $R/cues ] && grep -q installer $BF"
printf 'format: 1\npanel: ../x\nconfirmed-by: user\n' > "$BF"; run x
chk "a panel that is not an id means unknown" "grep -qx 'panel: panel4' $BF"
rm -rf "$R/boot/pockette"
run up down start t+500 t+500 t+500 t+500 t+500 t+500 t+500 t+500
chk "other buttons and silence: no file" "[ ! -e $BF ]"
chk "three rounds, then the failed cue; the log says so" "[ \$(grep -c 'showed panel4' $R/boot/pockette/carousel.log) = 3 ] && tail -n 1 $R/cues | grep -q carousel-failed && grep -q 'no button was pressed' $R/boot/pockette/carousel.log"
[ $fail = 0 ] && echo "ALL PASSED" || echo "SOME FAILED"; exit $fail
