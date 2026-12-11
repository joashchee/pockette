#!/bin/sh
# Tests S95report (the first-run report, docs/FIRST-RUN.md) against fakes: written once per image version into the unit's folder, with the
# boot's logs and the device report; again for a new image; not on stop. Says nothing about a real R36S.
# usage: sh tests/test_first_report.sh   (SH=dash for dash)
HERE=$(cd "$(dirname "$0")" && pwd); REPO=$(cd "$HERE/.." && pwd); SH=${SH:-sh}
OV=$REPO/image/br2-external/board/r36s/overlay
W=$(mktemp -d "${TMPDIR:-/tmp}/pk-first.XXXXXX") || exit 1; trap 'rm -rf "$W"' EXIT
fail=0; ok() { echo "ok   $1"; }; bad() { echo "FAIL $1"; fail=1; }
chk() { if eval "$2"; then ok "$1"; else bad "$1"; fi; }
R=$W/root; B=$W/bin; mkdir -p "$R/run/pockette" "$R/etc" "$R/boot/pockette" "$B"
echo u-test > "$R/run/pockette/unit-id"; echo "0.0.13 (dos)" > "$R/etc/pockette-version"
echo "1.0 1.4 S01base" > "$R/run/pockette-boot.log"; echo "the data partition is ready" > "$R/boot/pockette/data-partition.log"
printf '#!/bin/sh\necho "== system =="; echo "INFO kernel: fake"\n' > "$B/pockette-report"; chmod +x "$B/pockette-report"
export PK_ROOT=$R PK_LIB=$OV/usr/lib/pockette PK_FIRST_DELAY=0 PK_FIRST_FOREGROUND=1 PATH="$B:$PATH"
F=$R/boot/pockette-units/u-test/first-boot.txt
$SH "$OV/etc/init.d/S95report" stop; chk "stop does nothing" "[ ! -e $F ]"
$SH "$OV/etc/init.d/S95report" start
chk "the first boot writes first-boot.txt in the unit's folder" "grep -q '^image: 0.0.13 (dos)' $F && grep -q '^unit: u-test' $F"
chk "with the boot's times, the data partition's log and the device report" "grep -q 'S01base' $F && grep -q 'data partition is ready' $F && grep -q 'INFO kernel: fake' $F"
echo marker >> "$F"; $SH "$OV/etc/init.d/S95report" start
chk "the next boot of the same image leaves it alone" "grep -q '^marker' $F"
echo "0.0.14 (dos)" > "$R/etc/pockette-version"; $SH "$OV/etc/init.d/S95report" start
chk "a new image writes it again" "grep -q '^image: 0.0.14' $F && ! grep -q '^marker' $F"
[ $fail = 0 ] && echo "ALL PASSED" || echo "SOME FAILED"; exit $fail
