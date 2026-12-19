#!/bin/sh
# Tests the long checks' heartbeat and bar (docs/MENU.md) against fakes: pockette-cue's working ping plays when the card is free and is skipped
# while a game holds it (pockette-run-game's sound-held, or the card's own state), never when a done or error cue is asked; pockette-run-game
# marks the card held for a game's run (not with SDL's dummy sound driver) and waits for a cue that is playing; the menu's Runtime check
# pings every few seconds and draws a bar from the check's progress file; the progress readers' arithmetic.
# usage: sh tests/test_heartbeat.sh   (SH=bash sh tests/test_heartbeat.sh for bash)
HERE=$(cd "$(dirname "$0")" && pwd); REPO=$(cd "$HERE/.." && pwd)
SH=${SH:-sh}
OV=$REPO/image/br2-external/board/r36s/overlay
W=$(mktemp -d "${TMPDIR:-/tmp}/pk-hb.XXXXXX") || exit 1; trap 'rm -rf "$W"' EXIT
fail=0; ok() { echo "ok   $1"; }; bad() { echo "FAIL $1"; fail=1; }
chk() { if eval "$2"; then ok "$1"; else bad "$1"; fi; }

R=$W/root; B=$W/bin; mkdir -p "$R/run/pockette" "$R/proc/asound/card0/pcm0p/sub0" "$R/boot" "$R/etc" "$R/roms" "$B" "$W/cues"
mkdir -p "$R/boot/pockette"; : > "$R/boot/pockette/developer"   # the checks are development items (docs/UI.md)
echo "0.0.9 (dos)" > "$R/etc/pockette-version"; echo u-test > "$R/run/pockette/unit-id"; echo "100.00 50.00" > "$R/proc/uptime"
for c in working 'done' error; do printf 'RIFF' > "$W/cues/$c.wav"; done
# a fake aplay: logs what it played, takes a while if asked (to catch a game starting meanwhile)
cat > "$B/aplay" <<'EOF'
#!/bin/sh
for a in "$@"; do f=$a; done
echo "${f##*/}" >> "$PK_ROOT/aplay.log"
[ -n "${FAKE_APLAY_SECS:-}" ] && sleep "$FAKE_APLAY_SECS"
exit 0
EOF
chmod +x "$B/aplay"
cp "$OV/usr/bin/pockette-cue" "$OV/usr/bin/pockette-run-game" "$OV/usr/bin/pockette-menu" "$B/"
command -v setsid >/dev/null 2>&1 || { printf '#!/bin/sh\nexec perl -MPOSIX -e "POSIX::setsid(); exec @ARGV or die" -- "$@"\n' > "$B/setsid"; chmod +x "$B/setsid"; }
export PK_ROOT=$R PK_LIB=$OV/usr/lib/pockette PK_CUES=$W/cues PK_ROMS=$R/roms PATH="$B:$PATH"
plays() { _c=$(grep -c "^$1.wav" "$R/aplay.log" 2>/dev/null); echo "${_c:-0}"; }

echo "# pockette-cue: the working ping"
echo closed > "$R/proc/asound/card0/pcm0p/sub0/status"; : > "$R/aplay.log"
$SH "$B/pockette-cue" working
chk "the card is free: the ping plays" "[ \$(plays working) = 1 ] && [ ! -e $R/run/pockette/cue-playing ]"
: > "$R/run/pockette/sound-held"; $SH "$B/pockette-cue" working
chk "a game holds the card (sound-held): no ping" "[ \$(plays working) = 1 ]"
$SH "$B/pockette-cue" 'done'
chk "a done cue is not a heartbeat: it plays even then" "[ \$(plays done) = 1 ]"
rm -f "$R/run/pockette/sound-held"; printf 'state: RUNNING\nowner_pid   : 42\n' > "$R/proc/asound/card0/pcm0p/sub0/status"
$SH "$B/pockette-cue" working
chk "the card says it is playing (another program): no ping" "[ \$(plays working) = 1 ]"
echo closed > "$R/proc/asound/card0/pcm0p/sub0/status"

echo "# pockette-run-game holds the card for a game"
cat > "$B/pockette-run-love" <<'EOF'
#!/bin/sh
# a fake LÖVE: says whether the card was marked held when it started, and whether a cue was still playing
[ -e "$PK_ROOT/run/pockette/sound-held" ] && echo "held=yes" || echo "held=no"
[ -e "$PK_ROOT/run/pockette/cue-playing" ] && echo "cue=playing" || echo "cue=done"
sleep 0.3
EOF
chmod +x "$B/pockette-run-love"
mkdir -p "$R/roms/Love 11.5/G"; echo x > "$R/roms/Love 11.5/G/main.lua"
U=$R/boot/pockette-units/u-test
$SH "$B/pockette-run-game" love115 "$R/roms/Love 11.5/G" > /dev/null 2>&1
chk "the game started with the card marked held, and it is unmarked after" "grep -q '^held=yes' $U/runtime-love115.log && [ ! -e $R/run/pockette/sound-held ]"
SDL_AUDIODRIVER=dummy $SH "$B/pockette-run-game" love115 "$R/roms/Love 11.5/G" > /dev/null 2>&1
chk "a game on SDL's dummy sound driver leaves the card to the heartbeat" "grep -q '^held=no' $U/runtime-love115.log"
FAKE_APLAY_SECS=0.6 $SH "$B/pockette-cue" working & cp=$!
sleep 0.2
$SH "$B/pockette-run-game" love115 "$R/roms/Love 11.5/G" > /dev/null 2>&1; wait "$cp"
chk "a ping that is playing is let finish before the game starts" "grep -q '^cue=done' $U/runtime-love115.log"

echo "# the menu's Runtime check: a ping every few seconds and a bar"
cat > "$B/pockette-runtime-check" <<'EOF'
#!/bin/sh
# a fake check: two steps of the progress format, a second or so each, then its result file
P=$PK_ROOT/run/pockette/rtcheck.progress; U=$PK_ROOT/boot/pockette-units/u-test; mkdir -p "$U"
now() { awk '{ printf "%d", $1 * 100 }' "$PK_ROOT/proc/uptime"; }
printf '1 2 %s 10 LÖVE 11.5 on panfrost\n' "$(now)" > "$P"; sleep 1.2
printf '2 2 %s 380 AGS test on panfrost\n' "$(now)" > "$P"; sleep 1.2
printf '# pockette runtime check 2\n== summary\nnone LÖVE 11.5 PASS fps 60\nend\n' > "$U/runtime-check-9.txt"; echo "$U/runtime-check-9.txt"
EOF
chmod +x "$B/pockette-runtime-check"
printf 'down\ndown\ndown\ndown\ndown\ndown\na\na\na\nb\nb\nb\neof\n' > "$W/keys"
: > "$R/aplay.log"
PK_KEYFILE="$W/keys" PK_NAP=0.5 $SH "$B/pockette-menu" > "$W/menu.out" 2>&1 < /dev/null
chk "the check ran and its summary was shown" "grep -q 'Runtime check: running' $W/menu.out && grep -q 'LÖVE 11.5 PASS fps 60' $W/menu.out"
chk "the heartbeat pinged while it ran (every nap), and done at the end" "[ \$(plays working) -ge 3 ] && [ \$(plays done) -ge 1 ]"
chk "a bar was drawn with the step and its text" "grep -q '\\[#*-*\\] *[0-9]*%' $W/menu.out && grep -q '1 of 2: LÖVE 11.5 on panfrost' $W/menu.out && grep -q '2 of 2: AGS test on panfrost' $W/menu.out"
chk "the screen says what the ping means" "grep -q 'A soft ping every 4 s while it works' $W/menu.out"

echo "# progress arithmetic"
r=$(PK_KEYFILE=/dev/null $SH -c '. "$PK_LIB/common.sh"; . "$PK_LIB/ui.sh"; COLS=28; progress_bar 1 50 100 "half"' | sed 's/\x1b\[[0-9;]*[A-Za-z]//g')
chk "a bar half full is half #, half -, 50 %" "[ \"\$(printf '%s' \"$r\" | head -c 27)\" = '[##########----------]  50%' ]"
r=$(PK_KEYFILE=/dev/null $SH -c '. "$PK_LIB/common.sh"; . "$PK_LIB/ui.sh"; COLS=28; progress_bar 1 300 100 "over"' | sed 's/\x1b\[[0-9;]*[A-Za-z]//g')
chk "more than done is shown as full, not past it" "printf '%s' \"$r\" | grep -q '100%'"

echo "# a wait in the boot's scripts (pk_wait_start)"
rm -f "$R/run/pockette/sound-held" "$R/run/pockette/cue-playing"; echo closed > "$R/proc/asound/card0/pcm0p/sub0/status"
: > "$R/aplay.log"; PK_TTY="$W/tty" $SH -c '. "$PK_LIB/common.sh"; pk_wait_start "opening the cards" 3; pk_wait_stop 0'
chk "work that ends before the delay says and plays nothing" "[ ! -s $W/tty ] && [ \$(plays working) = 0 ] && [ \$(plays done) = 0 ]"
: > "$R/aplay.log"; PK_TTY="$W/tty" $SH -c '. "$PK_LIB/common.sh"; pk_wait_start "making the data partition"; sleep 2.5; pk_wait_stop 0'
chk "a long one: the text, a count of seconds, the ping, then done" "grep -q 'making the data partition' $W/tty && grep -q '1 s' $W/tty && [ \$(plays working) -ge 1 ] && [ \$(plays done) = 1 ]"
: > "$R/aplay.log"; PK_TTY="$W/tty" $SH -c '. "$PK_LIB/common.sh"; pk_wait_start "x"; sleep 0.5; pk_wait_stop 1'
chk "a failed one ends with the error cue" "[ \$(plays error) = 1 ]"

[ $fail = 0 ] && echo "ALL PASSED" || echo "SOME FAILED"; exit $fail
