#!/bin/sh
# S31music against a fake root: the image's music goes to Music/ on the games card once, never over a file that is there, never again after it was deleted.
# usage: sh tests/test_music.sh   Not run on a unit.
OV=$(cd "$(dirname "$0")/.." && pwd)/image/br2-external/board/r36s/overlay
R=$(mktemp -d "${TMPDIR:-/tmp}/pk-music.XXXXXX") || exit 1; trap 'chmod -R u+w "$R"; rm -rf "$R"' EXIT
fail=0; chk() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; fail=1; fi; }
mkdir -p "$R/proc" "$R/roms" "$R/boot" "$R/usr/share/pockette"; cp -R "$OV/usr/share/pockette/music" "$R/usr/share/pockette/"
run() { PK_ROOT=$R PK_LIB=$OV/usr/lib/pockette ${SH:-sh} "$OV/etc/init.d/S31music" start; }
N=citadel_at_dawn_256.mid; : > "$R/proc/mounts"
run; chk "no games card: nothing made, nothing remembered" "[ ! -e '$R/roms/Music' ] && [ ! -e '$R/boot/pockette/music-given' ]"
echo "x $R/roms exfat rw 0 0" > "$R/proc/mounts"
run; chk "given to an empty games card" "cmp -s '$R/roms/Music/$N' '$OV/usr/share/pockette/music/$N' && [ \"\$(cat '$R/boot/pockette/music-given')\" = $N ]"
rm "$R/roms/Music/$N"; run; chk "deleted by the user: stays deleted" "[ ! -e '$R/roms/Music/$N' ]"
rm "$R/boot/pockette/music-given"; echo mine > "$R/roms/Music/$N"; run
chk "a file of that name is not written over" "[ \"\$(cat '$R/roms/Music/$N')\" = mine ] && grep -qx $N '$R/boot/pockette/music-given'"
rm "$R/boot/pockette/music-given" "$R/roms/Music/$N"; chmod a-w "$R/roms/Music"; run
chk "a card that cannot be written: tried again next time" "! grep -q . '$R/boot/pockette/music-given'"
[ $fail = 0 ] && echo "ALL PASSED" || { echo "SOME FAILED"; exit 1; }
