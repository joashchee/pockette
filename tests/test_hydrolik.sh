#!/bin/sh
# Tests pockette-run-hydrolik (docs/HYDROLIK.md) against a fake root and a fake hydrolik: no binary says so, the data folder is made on the
# games card (Hydrolik/) and passed as --data and as R3I6NOS_APP_DATA, an explicit --data wins, the log names the data folder, and the exit status comes back.
# usage: sh tests/test_hydrolik.sh   (run it with dash and with bash: SH=bash sh tests/test_hydrolik.sh)
HERE=$(cd "$(dirname "$0")" && pwd); REPO=$(cd "$HERE/.." && pwd)
SH=${SH:-sh}
OV=$REPO/image/br2-external/board/r36s/overlay
W=$(mktemp -d "${TMPDIR:-/tmp}/pk-hy.XXXXXX") || exit 1; trap 'rm -rf "$W"' EXIT
fail=0; ok() { echo "ok   $1"; }; bad() { echo "FAIL $1"; fail=1; }
chk() { if eval "$2"; then ok "$1"; else bad "$1"; fi; }
R=$W/root; mkdir -p "$R/run/pockette" "$R/proc" "$R/boot" "$R/roms" "$R/etc"
echo "123.45 100.00" > "$R/proc/uptime"; echo u-test > "$R/run/pockette/unit-id"
export PK_ROOT=$R PK_LIB=$OV/usr/lib/pockette PK_ROMS=$R/roms PK_ROMS2=$R/roms2
B=$W/bin; mkdir -p "$B"; for f in pockette-quit pockette-run-hydrolik; do cp "$OV/usr/bin/$f" "$B/"; done
export PATH="$B:$PATH"
command -v setsid >/dev/null 2>&1 || { printf '#!/bin/sh\nexec perl -MPOSIX -e "POSIX::setsid(); exec @ARGV or die" -- "$@"\n' > "$B/setsid"; chmod +x "$B/setsid"; }
printf '#!/bin/sh\necho "args: $*" > %s/args; echo "sdl: $SDL_VIDEODRIVER $SDL_AUDIODRIVER" >> %s/args; echo "env: $R3I6NOS_APP_DATA $R3I6NOS_ROMS [$R3I6NOS_DATA_CARD]" >> %s/args; echo "voices: $NTTPLAY_VOICES" >> %s/args; exit ${FAKE_RC:-0}\n' "$W" "$W" "$W" "$W" > "$W/fakepf"; chmod +x "$W/fakepf"

POCKETTE_HYDROLIK=$W/missing $SH "$B/pockette-run-hydrolik" > "$W/o1" 2>&1; rc=$?
chk "no Hydrolik in the image: says so and fails" "[ $rc -ne 0 ] && grep -q 'Hydrolik is not in this image' $W/o1"
POCKETTE_HYDROLIK=$W/fakepf $SH "$B/pockette-run-hydrolik" > "$W/o2" 2>&1; rc=$?
chk "starts it with --data on the games card, SDL on KMS/DRM and ALSA" "[ $rc -eq 0 ] && grep -q \"args: --data $R/roms/Hydrolik\" $W/args && grep -q 'sdl: kmsdrm alsa' $W/args && [ -d $R/roms/Hydrolik ]"
chk "the log names the data folder" "grep -q \"data: $R/roms/Hydrolik\" $R/boot/pockette-units/*/hydrolik.log && grep -q '== exit 0' $R/boot/pockette-units/*/hydrolik.log"
chk "r3i6nos's app variables: its folder, the games card, no data card" "grep -q \"env: $R/roms/Hydrolik $R/roms \\[\\]\" $W/args"
chk "nttplay is given 256 MIDI voices" "grep -q '^voices: 256$' $W/args"
NTTPLAY_VOICES=64 POCKETTE_HYDROLIK=$W/fakepf $SH "$B/pockette-run-hydrolik" > "$W/o5" 2>&1
chk "a number already set is kept" "grep -q '^voices: 64$' $W/args"
POCKETTE_HYDROLIK=$W/fakepf $SH "$B/pockette-run-hydrolik" --report --run 1 --data /x > "$W/o3" 2>&1
chk "an explicit --data is kept, with the rest of the arguments" "grep -q 'args: --report --run 1 --data /x' $W/args"
FAKE_RC=3 POCKETTE_HYDROLIK=$W/fakepf $SH "$B/pockette-run-hydrolik" > "$W/o4" 2>&1; rc=$?
chk "its exit status comes back" "[ $rc -eq 3 ]"
[ $fail -eq 0 ] && echo "ALL PASSED" || { echo "SOME FAILED"; exit 1; }
