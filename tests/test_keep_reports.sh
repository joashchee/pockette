#!/bin/sh
# tools/keep-reports.sh against a made-up card. usage: sh tests/test_keep_reports.sh
HERE=$(cd "$(dirname "$0")" && pwd); W=$(mktemp -d "${TMPDIR:-/tmp}/pk-keep.XXXXXX") || exit 1; trap 'rm -rf "$W"' EXIT
bad=0; chk() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; bad=1; fi; }
run() { sh "$HERE/../tools/keep-reports.sh" "$W/boot" "$W/keep" > "$W/out" 2>&1; }
chk "no card: says so and fails" '! run'
mkdir -p "$W/boot/pockette-units/u-1111/dos check"; echo one > "$W/boot/pockette-units/u-1111/device-report-1.txt"; echo a > "$W/boot/pockette-units/u-1111/dos check/x y.txt"
chk "a unit's files are kept, subfolders and spaces too" 'run && [ -f "$W/keep/u-1111/device-report-1.txt" ] && [ -f "$W/keep/u-1111/dos check/x y.txt" ]'
chk "a second run changes nothing" 'run && grep -q "0 new, 0 changed" "$W/out"'
echo two > "$W/boot/pockette-units/u-1111/device-report-1.txt"
chk "a changed file keeps the old copy" 'run && grep -q two "$W/keep/u-1111/device-report-1.txt" && grep -q one "$W/keep/u-1111/"device-report-1.txt.before-*'
rm "$W/boot/pockette-units/u-1111/device-report-1.txt"
chk "a file gone from the card stays kept" 'run && [ -f "$W/keep/u-1111/device-report-1.txt" ]'
mkdir -p "$W/boot/stock-card/u-1111/ScreenFiles/Panel 4"; echo dtb > "$W/boot/stock-card/u-1111/ScreenFiles/Panel 4/a.dtb"
chk "files copied from the original card are kept too" 'run && [ -f "$W/keep/stock-card/u-1111/ScreenFiles/Panel 4/a.dtb" ]'
mkdir -p "$W/vols/DATA/pockette-units/u-2222" "$W/vols/DATA/Hydrolik"; echo '{"id": "abcd1234", "made": "x"}' > "$W/vols/DATA/.r3i6nos-card"
echo r > "$W/vols/DATA/pockette-units/u-2222/bench-1.txt"; echo h > "$W/vols/DATA/Hydrolik/r36s-report.txt"; echo s > "$W/vols/DATA/Hydrolik/settings.txt"
run() { sh "$HERE/../tools/keep-reports.sh" "$W/vols/DATA" "$W/keep" > "$W/out" 2>&1; }
chk "a data card: the unit's results and the apps' reports, not their other files" 'run && [ -f "$W/keep/u-2222/bench-1.txt" ] && [ -f "$W/keep/apps/abcd1234/Hydrolik/r36s-report.txt" ] && [ ! -e "$W/keep/apps/abcd1234/Hydrolik/settings.txt" ]'
exit $bad
