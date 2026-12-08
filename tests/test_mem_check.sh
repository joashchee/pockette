#!/bin/sh
# Tests pockette-mem-check (docs/MEMORY-CLOCK.md) against a fake root: a fake devfreq "dmc" device, a fake memtester that passes or
# reports errors, the file it writes and its exit status, the size cut to the free memory, the refusal without memtester, and a kernel
# without the DMC driver. Says nothing about a real R36S (whether the DDR moves to 528 MHz or holds there).
# usage: sh tests/test_mem_check.sh [shell]
SH=${1:-sh}
HERE=$(cd "$(dirname "$0")" && pwd); REPO=$(cd "$HERE/.." && pwd); OV="$REPO/image/br2-external/board/r36s/overlay"
W=$(mktemp -d "${TMPDIR:-/tmp}/pk-mem.XXXXXX") || exit 1; trap 'rm -rf "$W"' EXIT
fail=0; ok() { echo "ok   $1"; }; bad() { echo "FAIL $1"; fail=1; }
chk() { if eval "$2"; then ok "$1"; else bad "$1"; fi; }
R=$W/root; B=$W/bin; mkdir -p "$R/boot" "$R/run" "$R/proc" "$R/etc" "$B" "$W/out" "$R/sys/class/devfreq/dmc" "$R/sys/class/thermal/thermal_zone0"
echo "100.00 50.00" > "$R/proc/uptime"; echo "0.0.10 (dos)" > "$R/etc/pockette-version"; echo 45000 > "$R/sys/class/thermal/thermal_zone0/temp"
printf 'MemTotal:         919232 kB\nMemAvailable:     800000 kB\n' > "$R/proc/meminfo"
D=$R/sys/class/devfreq/dmc; echo 528000000 > "$D/cur_freq"; echo performance > "$D/governor"; echo "528000000 666000000" > "$D/available_frequencies"; echo 528000000 > "$D/max_freq"; echo dmc > "$D/name"
cat > "$B/memtester" <<EOF
#!/bin/sh
echo "memtester \$*" >> "$W/memtester.calls"
echo "  Stuck Address       : ok"
if [ -e "$W/bad" ]; then echo "  Random Value        : FAILURE: 0x1 != 0x3 at offset 0x10."; exit 4; fi
echo "  Random Value        : ok"
EOF
printf '#!/bin/sh\necho "[    2.1] px30-dmc dmc: DDR at 528 MHz (was 332)"\n' > "$B/dmesg"
chmod +x "$B"/*
export PATH="$OV/usr/bin:$B:$PATH" PK_ROOT="$R" PK_LIB="$OV/usr/lib/pockette" PK_MEM_COPY_MB=8
mc() { $SH "$OV/usr/bin/pockette-mem-check" "$@"; }

f=$(mc --out "$W/out" 2>"$W/e1"); rc=$?
chk "a passing run: mem-check-1.txt, exit 0" "[ $rc -eq 0 ] && [ \"$f\" = $W/out/mem-check-1.txt ]"
chk "the DDR clock from the dmc device, with what it offers" "grep -q '^ddr clock: 528 MHz (governor performance, offered 528000000 666000000' $f"
chk "memtester ran on 128 MB once, and the verdict says so" "grep -q '^memtester 128M 1\$' $W/memtester.calls && grep -q '^memtester: PASS, 128 MB, 1 loop' $f"
chk "a copy speed and the driver's kernel lines" "grep -q '^copy speed: ' $f && grep -q 'px30-dmc dmc: DDR at 528 MHz' $f"
chk "memtester's own output kept beside it" "grep -q 'Random Value' $W/out/mem-check-1-memtester.txt"
: > "$W/bad"; f2=$(mc --out "$W/out" 2>/dev/null); rc=$?; rm -f "$W/bad"
chk "memory errors: a FAIL, the failure listed, exit not 0" "[ $rc -ne 0 ] && grep -q '^memtester: FAIL memory errors (exit 4)' $f2 && grep -q 'FAILURE: 0x1 != 0x3' $f2"
printf 'MemAvailable:     150000 kB\n' > "$R/proc/meminfo"; : > "$W/memtester.calls"
mc --out "$W/out" >/dev/null 2>"$W/e2"
chk "little memory free: the size cut to what is free less 64 MB" "grep -q '^memtester 82M 1\$' $W/memtester.calls && grep -q 'only 146 MB free' $W/e2"
rm -rf "$D"; f3=$(mc --out "$W/out" --mb 16 2>/dev/null)
chk "no DMC driver: said so, the check still runs" "grep -q '^ddr clock: no DDR clock driver' $f3 && grep -q '^memtester: PASS, 16 MB' $f3"
rm -f "$B/memtester"
chk "no memtester: refused, saying where it is" "! mc --out $W/out 2>$W/e3 && grep -q 'not in this image' $W/e3"

[ $fail = 0 ] && echo "all passed ($SH)" || echo "SOME FAILED ($SH)"
exit $fail
