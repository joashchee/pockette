#!/bin/sh
# Tests pockette-spike-report on a computer with a fake copy of the unit's /proc and /sys. Says nothing about a real R36S.
set -u
HERE=$(cd "$(dirname "$0")" && pwd); TOOL="$HERE/../tools/spike/pockette-spike-report"
W=$(mktemp -d "${TMPDIR:-/tmp}/pk-test.XXXXXX") || { echo "no temp dir"; exit 1; }; trap 'rm -rf "$W"' EXIT
fail=0; ok() { echo "ok   $1"; }; bad() { echo "FAIL $1"; fail=1; }
R="$W/root"
mkdir -p "$R/sys/class/power_supply/rk817-battery" "$R/proc/device-tree" "$R/proc/bus/input" "$R/proc/asound" "$R/sys/devices/system/cpu/cpu0/cpufreq" \
  "$R/sys/class/power_supply/battery" "$R/sys/class/thermal/thermal_zone0" "$R/sys/class/net/wlan0" "$R/flash" "$R/etc"
echo 123.45 0 > "$R/proc/uptime"; printf 'Game Console R36S\0' > "$R/proc/device-tree/model"
printf 'processor : 0\nFeatures : fp asimd crc32\nprocessor : 1\n' > "$R/proc/cpuinfo"
printf 'MemTotal: 1000 kB\nMemAvailable: 500 kB\n' > "$R/proc/meminfo"
echo "root=/dev/mmcblk0p2 quiet" > "$R/proc/cmdline"
mkdir -p "$R/run"; printf "1.0 1.2 S01base\n1.2 6.9 S05modules\n" > "$R/run/pockette-boot.log"; echo "SPK" > "$R/run/pockette-sound.log"
echo 600000 816000 1008000 1200000 1296000 > "$R/sys/devices/system/cpu/cpu0/cpufreq/scaling_available_frequencies"
echo schedutil > "$R/sys/devices/system/cpu/cpu0/cpufreq/scaling_governor"
echo 3625160 > "$R/sys/class/power_supply/rk817-battery/voltage_avg"; echo -1038708 > "$R/sys/class/power_supply/rk817-battery/current_avg"; echo 83 > "$R/sys/class/power_supply/rk817-battery/capacity"; echo Discharging > "$R/sys/class/power_supply/rk817-battery/status"
echo Battery > "$R/sys/class/power_supply/rk817-battery/type"
echo 41000 > "$R/sys/class/thermal/thermal_zone0/temp"; echo cpu-thermal > "$R/sys/class/thermal/thermal_zone0/type"
echo up > "$R/sys/class/net/wlan0/operstate"
printf 'N: Name="r36s_Gamepad"\nH: Handlers=event0 js0\n' > "$R/proc/bus/input/devices"
echo 'MyHomeWifi 192.168.1.20 aa:bb:cc:dd:ee:ff' > "$R/etc/should-never-appear"

mkdir -p "$R/sys/bus/nvmem/devices/rockchip-otp0"; python3 -c "import sys;b=bytearray(64);b[7:23]=bytes.fromhex('a1b2c3d4e5f60718293a4b5c6d7e8f90');b[23]=0x2a;b[30]=5;open(sys.argv[1],'wb').write(b)" "$R/sys/bus/nvmem/devices/rockchip-otp0/nvmem"
PK_NAP=0 PK_ROOT="$R" sh "$TOOL" --no-cue >/dev/null 2>&1
F="$R/flash/pockette-spike/report-boot1.txt"
[ -s "$F" ] && ok "report written to the boot partition" || bad "no report at $F"
[ "$(tail -1 "$F")" = end ] && ok "last line is end" || bad "last line is not end"
head -1 "$F" | grep -q '^# pockette spike report' && ok "header" || bad "header"
for s in boot system cpu "gpu display video" sound input battery thermal storage summary; do grep -q "^== $s ==" "$F" && ok "section $s" || bad "section $s"; done
grep -q 'INFO available frequencies (kHz): 600000' "$F" && ok "cpu table read" || bad "cpu table"
grep -q '^PASS unit id from OTP: u-[0-9a-f]\{8\} ' "$F" && ok "unit id from the OTP, hashed" || bad "unit id ($(grep 'unit id' "$F"))"
grep -q 'a1b2c3d4' "$F" && bad "the raw cpu_id is in the report" || ok "the raw cpu_id is not in the report"
grep -q '^INFO OTP cpu-leakage / performance cells: 2a / 05' "$F" && ok "the grading cells" || bad "grading cells"
grep -q '^== budget ==' "$F" && ok "section budget" || bad "section budget"
grep -q '^PASS budget: memory in use under 100 MB: 0 MB' "$F" && ok "budget: memory PASS" || bad "budget: memory"
grep -q '^FAIL budget: idle draw at or below 1.3 W: 3.77 W' "$F" && ok "budget: idle draw 3.77 W is a FAIL" || bad "budget: idle draw ($(grep 'idle draw' "$F"))"
grep -q '^SKIP budget: kernel start to the menu under 5 s: no S30firstrun' "$F" && ok "budget: no first-run line is a SKIP" || bad "budget: boot"
grep -q 'capacity 83' "$F" && ok "battery read" || bad "battery"
grep -q 'idle sample 0: .* uV=3625160 uA=-1038708 cap=83' "$F" && ok "battery found by type, voltage_avg and current_avg used" || bad "battery sample"
grep -q 'attributes: .*capacity=83' "$F" && ok "every power_supply attribute listed" || bad "attributes"
grep -q '^== idle processes ==' "$F" && ok "idle processes section" || bad "idle processes"
grep -q 'init script S05modules: start 1.2 s, end 6.9 s' "$F" && ok "init timing read" || bad "init timing"
grep -q 'pockette-sound log: SPK' "$F" && ok "sound log read" || bad "sound log"
grep -q 'wlan0:up' "$F" && ok "interface state only" || bad "interface"
! grep -q 'MyHomeWifi\|192\.168\|aa:bb:cc' "$F" && ok "no names or addresses" || bad "leaked personal data"
grep -q '^SKIP' "$F" && ok "SKIP lines say why" || bad "no SKIP"
grep -q '^step 14 of 14' "$R/flash/pockette-spike/progress.txt" && ok "progress reaches 14 of 14" || bad "progress"
BADL=$(grep -v -E '^(PASS|FAIL|INFO|SKIP) [^:]+: |^== .* ==$|^# |^end$|^(tool|boot|made|how|for): |^PASS [0-9]+  FAIL|^$' "$F" || true)
[ -z "$BADL" ] && ok "every line fits the grammar" || { bad "grammar: $BADL"; }
[ -s "$R/flash/pockette-spike/notes.txt" ] && ok "notes template" || bad "notes template"
PK_ROOT="$R" sh "$TOOL" --no-load --no-cue >/dev/null 2>&1
[ -s "$R/flash/pockette-spike/report-boot2.txt" ] && [ -s "$F" ] && ok "second boot is a new file, first kept" || bad "boot counter"
# a killed run leaves a .partial file with no end, and the first report intact
PK_ROOT="$R" sh "$TOOL" --no-cue >/dev/null 2>&1 & P=$!; sleep 2; kill "$P" 2>/dev/null; wait "$P" 2>/dev/null
sleep 1
P3="$R/flash/pockette-spike/report-boot3.txt.partial"
if [ -s "$P3" ] && ! grep -qx end "$P3"; then ok "killed run leaves a partial file without end"; else bad "partial file"; fi
exit $fail
