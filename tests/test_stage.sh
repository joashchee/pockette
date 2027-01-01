#!/bin/sh
# Tests stage.sh, the first start's big screens (docs/FIRST-RUN.md): every kind and step is drawn, through tools/console-preview.py, with
# only code page 437's glyphs (the console's font) and nothing outside 64x24; the palette is Nord; the bar fills with its total, sweeps
# without one; pk_stage_wait draws, counts, pings and ends with the done cue. Says nothing about how it looks on the panel: the previews
# (STAGE_PREVIEWS=DIR keeps them as PNG) are drawn with the console's font and colours, as the unit should show them.
# usage: sh tests/test_stage.sh [shell]   (needs python3 for the previews; skips them without)
SH=${1:-sh}
HERE=$(cd "$(dirname "$0")" && pwd); REPO=$(cd "$HERE/.." && pwd); LIB=$REPO/image/br2-external/board/r36s/overlay/usr/lib/pockette
W=$(mktemp -d "${TMPDIR:-/tmp}/pk-stage.XXXXXX") && [ -d "$W" ] || { echo "FAIL no temp folder"; exit 1; }; trap 'rm -rf "$W"' EXIT
fail=0; ok() { echo "ok   $1"; }; bad() { echo "FAIL $1"; fail=1; }
P=${STAGE_PREVIEWS:-$W/png}; mkdir -p "$P"
draw() {   # draw NAME COMMANDS...: the screen into NAME.ansi, then its preview checked
  $SH -c ". '$LIB/stage.sh'; stage_palette; $2" > "$W/$1.ansi" 2>"$W/$1.err" || { bad "$1: the shell failed: $(cat "$W/$1.err")"; return 1; }
  command -v python3 >/dev/null 2>&1 || return 0
  if r=$(python3 "$REPO/tools/console-preview.py" --check "$W/$1.ansi" "$P/$1.png" 2>&1); then ok "$1: only the console's glyphs, all inside 64x24"
  else bad "$1: $r"; fi
}
LEAVE="LEAVE IT ON  -  DO NOT TAKE OUT THE CARD"
draw cards "stage_screen work cards 'OPENING THE CARDS' 'A new card can take a while to open the first time.' 'Nothing on it is changed.' '$LEAVE' 'Next: a check of this unit, then EASYROMS grows.'; stage_bar 0 0 5 working"
draw check "stage_screen work check 'CHECKING THIS UNIT: ABOUT 2 MINUTES' 'Screen, sound, buttons, power and speed are measured.' 'The results go on the boot drive, in pockette-units.' 'LEAVE IT ALONE  -  DO NOT PRESS ANYTHING' 'Next: EASYROMS grows to fill the card, then it turns off.'; stage_bar 6 14 47 'step 7 of 14: sound'"
draw games "stage_screen work games 'MAKING ROOM FOR YOUR GAMES' 'EASYROMS grows from 0 GB to 116 GB: the whole card.' 'What is on it is copied, then checked one by one.' '$LEAVE' 'Next: it turns off by itself. Press POWER to go on.'; stage_bar 37 100 83 'copying files: 412 of 1100'"
draw turnon "stage_screen done turnon 'ALL DONE: EASYROMS IS NOW 116 GB' 'It turns off in a moment. Then press POWER to start it.' 'Hold POWER for a second until the screen lights.' 'THEN TURN IT ON WITH THE POWER BUTTON' 'Next start: the data space is made (about a minute).'"
draw data "stage_screen work data 'MAKING THE DATA SPACE: ABOUT A MINUTE' 'A part of the card for caches and logs, kept apart from' 'your games. Nothing on EASYROMS changes.' '$LEAVE' 'Next: the menu.'; stage_bar 0 0 22 working"
draw error "stage_screen error games 'EASYROMS WAS NOT GROWN' 'the new table could not be written' 'Your games are where they were: nothing was changed.' 'PRESS A BUTTON TO GO ON' 'The menu opens next. Grow EASYROMS is under Settings.'"
draw plain "stage_screen work - 'OPENING THE CARDS' 'A big card can take a while to open.' 'Nothing on it is changed.' '$LEAVE' 'Next: the menu.'; stage_bar 0 0 9 working"
draw ask "stage_ask 'Panel 4' 1 3 0"
draw ask2 "stage_ask 'Panel 4' 1 3 0; stage_ask 'Panel 4' 2 3 1"
draw long "stage_screen work games 'A TITLE THAT IS FAR TOO LONG FOR THE BOX AND MUST BE CUT SHORT HERE' 'a line that is far too long for the box, which must cut it short before the frame' 'x' 'A BAND THAT IS FAR TOO LONG FOR THE SCREEN AND MUST NOT WRAP AROUND IT AT ALL' 'a next line too long for the screen, which must not run past its right edge at all'; stage_bar 300 100 3601 'a status line that is far too long for the line under the bar, cut short'"

grep -q "$(printf '\033]P02E3440')" "$W/cards.ansi" && grep -q "$(printf '\033]PFECEFF4')" "$W/cards.ansi" && ok "the palette is Nord (nord0 background, nord6 white)" || bad "no Nord palette"
grep -q 'F I R S T   S T A R T' "$W/games.ansi" && ! grep -q 'F I R S T' "$W/plain.ansi" && ok "the first start's steps only on its screens" || bad "first-start title"
grep -q '►.*Games' "$W/games.ansi" && grep -q '■ .*Cards' "$W/games.ansi" && grep -q '○ .*Data' "$W/games.ansi" && ok "steps: done, now and to come marked" || bad "step marks"
grep -q ' 37%' "$W/games.ansi" && grep -q '1:23' "$W/games.ansi" && ok "the bar's percent and the time" || bad "bar percent or time"
grep -q '100%' "$W/long.ansi" && ok "a count past its total stops at 100%" || bad "past the total"
grep -q ' 22s ' "$W/data.ansi" && ok "no total: the seconds in place of the percent" || bad "no-total seconds"

# stray lines while a screen is up (a boot script's echo, a kernel message) scroll the bottom row only: the logo, the box and the bar stay put
$SH -c ". '$LIB/stage.sh'; stage_screen work data 'MAKING THE DATA SPACE' 'one' 'two' '$LEAVE' 'Next: the menu.'
  echo 'pockette: making the data partition: 2048 MB'; echo 'usb 1-1: device descriptor read/64, error -71'; stage_bar 3 10 30 'step 4 of 10'" > "$W/stray.ansi"
if command -v python3 >/dev/null 2>&1 && python3 "$REPO/tools/console-preview.py" --text "$W/stray.txt" "$W/stray.ansi" "$P/stray.png"; then
  row() { sed -n "${1}p" "$W/stray.txt"; }
  case "$(row 3)" in *████*) l=1;; *) l=0;; esac; case "$(row 14)" in *"MAKING THE DATA SPACE"*) b=1;; *) b=0;; esac
  case "$(row 19)" in *█*░*) r=1;; *) r=0;; esac; case "$(row 23)" in *"Next: the menu."*) s=1;; *) s=0;; esac
  [ "$l$b$r$s" = 1111 ] && ok "stray lines scroll the bottom row only: logo, box and bar in place" || bad "stray lines moved the screen (logo $l, box $b, bar $r, next line $s)"
fi

# pk_stage_wait in a boot script: the screen at once, the seconds, the ping, then the done cue
B=$W/bin; mkdir -p "$B" "$W/root/run/pockette"
printf '#!/bin/sh\necho "$1" >> "%s/cues"\n' "$W" > "$B/pockette-cue"; chmod +x "$B/pockette-cue"
PATH="$B:$PATH" PK_ROOT="$W/root" PK_LIB="$LIB" PK_TTY="$W/tty" $SH -c '. "$PK_LIB/common.sh"; . "$PK_LIB/stage.sh"
  pk_stage_wait data "MAKING THE DATA SPACE" "line one" "line two" "Next: the menu."; sleep 2.5; pk_wait_stop 0'
grep -q 'MAKING THE DATA SPACE' "$W/tty" && grep -q -E ' [12]s ' "$W/tty" && grep -q working "$W/cues" && [ "$(tail -n 1 "$W/cues")" = done ] \
  && ok "pk_stage_wait: the screen, the seconds, the ping, then done" || bad "pk_stage_wait: $(cat "$W/cues" 2>/dev/null | tr '\n' ' ')"
: > "$W/tty2"; PATH="$B:$PATH" PK_ROOT="$W/root" PK_LIB="$LIB" PK_TTY="$W/tty2" $SH -c '. "$PK_LIB/common.sh"; . "$PK_LIB/stage.sh"
  pk_stage_wait - "QUICK" "a" "b" "c" 3; sleep 0.3; pk_wait_stop 0'
[ ! -s "$W/tty2" ] && ok "pk_stage_wait: nothing at all for a wait shorter than its delay" || bad "a short wait drew"
exit $fail
