#!/bin/sh
# Where reports go (docs/UNITS.md): the data card when one is open, else BOOT; what is on BOOT is copied across. usage: sh tests/test_report_place.sh [shell]
SH=${1:-sh}
HERE=$(cd "$(dirname "$0")" && pwd); OV="$HERE/../image/br2-external/board/r36s/overlay"
W=$(mktemp -d "${TMPDIR:-/tmp}/pk-place.XXXXXX") || exit 1; trap 'rm -rf "$W"' EXIT
fail=0; ok() { echo "ok   $1"; }; bad() { echo "FAIL $1"; fail=1; }
R=$W/root; mkdir -p "$R/run/pockette" "$R/boot" "$R/roms2"
state() { printf 'DATA_AT=%s\nDATA_STATE=%s\n' "$1" "$2" > "$R/run/pockette/cards"; }
sh_() { PK_ROOT="$R" PK_LIB="$OV/usr/lib/pockette" $SH -c '. "$PK_LIB/common.sh"; '"$1"; }
state "" none; B=$(sh_ pk_unit_dir)
case $B in "$R"/boot/pockette-units/*) ok "no data card: BOOT" ;; *) bad "no data card: $B" ;; esac
state /roms2 open; D=$(sh_ pk_unit_dir)
case $D in "$R"/roms2/pockette-units/*) ok "data card open: the data card" ;; *) bad "data card: $D" ;; esac
[ "$(sh_ pk_unit_boot_dir)" = "$B" ] && ok "state stays on BOOT" || bad "boot dir"
echo early > "$B/first-boot.txt"; mkdir -p "$B/dos runs"; echo a > "$B/dos runs/x y.log"; echo card > "$D/bench-1.txt"; sleep 2; echo boot > "$B/bench-1.txt"
sh_ pk_unit_harvest
[ "$(cat "$D/first-boot.txt")" = early ] && [ -f "$D/dos runs/x y.log" ] && ok "BOOT's files are copied, spaces too" || bad "harvest"
[ "$(cat "$D/bench-1.txt")" = boot ] && grep -q card "$D"/bench-1.txt.before-* && ok "another run of the same name: both kept" || bad "clash"
n=$(find "$D" -type f | wc -l); sh_ pk_unit_harvest; [ "$(find "$D" -type f | wc -l)" = "$n" ] && ok "a second copy changes nothing" || bad "again"
exit $fail
