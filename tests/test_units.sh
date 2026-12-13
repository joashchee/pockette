#!/bin/sh
# Tests pockette-unit (unit.sh) against a fake /sys and BOOT: the ID from the OTP is stable and hashed, a missing or blank OTP falls back to
# a card-bound ID, two units on one card get two folders and two index lines. Says nothing about a real R36S (docs/UNITS.md).
# usage: sh tests/test_units.sh [shell]
SH=${1:-sh}
HERE=$(cd "$(dirname "$0")" && pwd); OV="$HERE/../image/br2-external/board/r36s/overlay"
W=$(mktemp -d "${TMPDIR:-/tmp}/pk-units.XXXXXX") || exit 1; trap 'rm -rf "$W"' EXIT
fail=0; ok() { echo "ok   $1"; }; bad() { echo "FAIL $1"; fail=1; }
R=$W/root; mkdir -p "$R/boot" "$R/run" "$R/proc/sys/kernel/random" "$R/sys/block/mmcblk0/device"
printf 'MemTotal:         978596 kB\n' > "$R/proc/meminfo"; echo 0123456789abcdef0123456789abcdef > "$R/sys/block/mmcblk0/device/cid"
echo 11111111-2222-3333-4444-555555555555 > "$R/proc/sys/kernel/random/uuid"
otp() {   # otp DIR BYTES-AS-HEX: a fake OTP of 64 bytes with cpu_id at 7
  mkdir -p "$R/sys/bus/nvmem/devices/$1"; python3 -c "import sys;b=bytearray(64);c=bytes.fromhex(sys.argv[1]);b[7:7+len(c)]=c;b[23]=0x2a;b[30]=0x05;open(sys.argv[2],'wb').write(b)" "$2" "$R/sys/bus/nvmem/devices/$1/nvmem"
}
u() { rm -f "$R/run/pockette/unit-id" "$R/run/pockette/unit-src"; PK_ROOT="$R" PK_LIB="$OV/usr/lib/pockette" $SH "$OV/usr/bin/pockette-unit" "$@"; }
otp rockchip-otp0 a1b2c3d4e5f60718293a4b5c6d7e8f90
a=$(u id); b=$(u id)
case $a in u-[0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f]) ok "OTP gives a u- ID ($a)";; *) bad "OTP ID looks wrong: $a";; esac
[ "$a" = "$b" ] && ok "the ID is stable" || bad "the ID changed: $a $b"
[ "$(u source)" = otp ] && ok "source is otp" || bad "source"
u register; d=$R/boot/pockette-units/$a
[ -r "$d/unit.txt" ] && grep -q "^unit: $a$" "$d/unit.txt" && grep -q '^cpu-leakage: 2a$' "$d/unit.txt" && grep -q '^performance: 05$' "$d/unit.txt" && ok "unit.txt with the grading cells" || bad "unit.txt"
grep -q 'a1b2c3d4' "$d/unit.txt" "$R/boot/pockette-units/index.tsv" && bad "the raw cpu_id is written" || ok "the raw cpu_id is never written"
u register; grep -q '^boots: 2$' "$d/unit.txt" && ok "boots counted" || bad "boots: $(grep boots "$d/unit.txt")"
grep -q '^sd-card: s-' "$d/unit.txt" && ok "the SD card's hash" || bad "sd card"
# a second unit with the same card
rm -rf "$R/sys/bus/nvmem/devices/rockchip-otp0"; otp rockchip-otp0 ffeeddccbbaa99887766554433221100
c=$(u id); u register
[ "$c" != "$a" ] && [ -d "$R/boot/pockette-units/$c" ] && ok "a second unit gets its own folder ($c)" || bad "second unit"
[ "$(wc -l < "$R/boot/pockette-units/index.tsv")" -eq 3 ] && ok "index.tsv: a header and two units" || bad "index: $(cat "$R/boot/pockette-units/index.tsv")"
# no OTP, then a blank OTP: bound to the card, and stable
rm -rf "$R/sys/bus/nvmem/devices/rockchip-otp0"
e=$(u id); f=$(u id)
case $e in c-????????) ok "no OTP gives a card ID ($e)";; *) bad "card ID: $e";; esac
[ "$e" = "$f" ] && [ "$(u source)" = card ] && ok "the card ID is stable and says card" || bad "card ID unstable"
otp rockchip-otp0 00000000000000000000000000000000
[ "$(u id)" = "$e" ] && ok "a blank OTP falls back to the card ID" || bad "blank OTP"
[ "$(u dir)" = "$R/boot/pockette-units/$e" ] && ok "dir is the unit's folder" || bad "dir: $(u dir)"
# the genuine check at boot, and the fingerprint from the last report
otp rockchip-otp0 a1b2c3d4e5f60718293a4b5c6d7e8f90
for c in 0 1 2 3; do printf 'processor\t: %s\nCPU part\t: 0xd04\n\n' $c; done > "$R/proc/cpuinfo"
g=$(u id); printf 'fingerprint: fp-12345678\npanel-id: da=38 db=21 dc=1f power=9c\ngenuine: yes\n' > "$R/boot/pockette-units/$g/fingerprint.txt"
u register
[ ! -e "$R/run/pockette/clone-suspect" ] && grep -q '^genuine: yes$' "$R/boot/pockette-units/$g/unit.txt" && ok "genuine: no clone flag" || bad "genuine flagged"
grep -q '^fingerprint: fp-12345678$' "$R/boot/pockette-units/$g/unit.txt" && grep -q 'fp-12345678' "$R/boot/pockette-units/index.tsv" && ok "the fingerprint reaches unit.txt and the index" || bad "fingerprint in unit.txt/index"
m() { printf 'MemTotal:         %s kB\n' "$1" > "$R/proc/meminfo"; u register; }
m 1949844; [ ! -e "$R/run/pockette/clone-suspect" ] && ok "a 2 GB unit is genuine" || bad "2 GB flagged: $(cat "$R/run/pockette/clone-suspect")"
for k in 500000 1500000 4000000; do m $k; grep -q "memory($k kB)" "$R/run/pockette/clone-suspect" 2>/dev/null && ok "$k kB is not an R36S size" || bad "$k kB not flagged"; done
m 978596
printf 'processor\t: 0\nCPU part\t: 0xc07\n\nprocessor\t: 1\nCPU part\t: 0xc07\n' > "$R/proc/cpuinfo"
u register
[ -e "$R/run/pockette/clone-suspect" ] && grep -q '^genuine: no: cpu(0/2' "$R/boot/pockette-units/$g/unit.txt" && ok "another CPU: clone suspect set and said" || bad "clone suspect ($(cat "$R/run/pockette/clone-suspect" 2>/dev/null))"
[ $fail = 0 ] && echo "ALL PASSED" || echo "SOME FAILED"; exit $fail
