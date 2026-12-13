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
for c in 0 1 2 3; do printf 'processor\t: %s\nFeatures\t: fp asimd crc32\nCPU part\t: 0xd04\n\n' $c; done > "$R/proc/cpuinfo"
printf 'MemTotal: 978596 kB\nMemAvailable: 978000 kB\n' > "$R/proc/meminfo"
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
# the fingerprint's sources: a kernel log with the panel ID, the PMIC's regmap, a GPIO table, a battery
printf '[    1.2] panel-r36s ff450000.dsi.0: r36s: panel id: da=38 db=21 dc=1f power=9c\n' > "$W/dmesg"
mkdir -p "$R/sys/kernel/debug/regmap/0-0020" "$R/sys/class/drm/card0-DSI-1"
printf '12: 03\n2f: 0f\n3d: e0\n4f: 00\n50: 11\ned: 81\nee: 70\n' > "$R/sys/kernel/debug/regmap/0-0020/registers"
printf 'gpiochip2: GPIOs 64-95, parent: platform/ff260000.gpio:\n gpio-86  (                    |Headphone detection ) in  hi IRQ ACTIVE LOW\n gpio-87  (                    ) in  lo\n' > "$R/sys/kernel/debug/gpio"
echo connected > "$R/sys/class/drm/card0-DSI-1/status"; echo 640x480 > "$R/sys/class/drm/card0-DSI-1/modes"
echo 4000000 > "$R/sys/class/power_supply/rk817-battery/charge_full_design"; echo 3380000 > "$R/sys/class/power_supply/rk817-battery/charge_full"
mkdir -p "$R/sys/bus/iio/devices/iio:device0"; echo ff288000.saradc > "$R/sys/bus/iio/devices/iio:device0/name"; echo 612 > "$R/sys/bus/iio/devices/iio:device0/in_voltage0_raw"
# a built-in USB device, and a device tree and command line carrying serial numbers
UD="$R/sys/bus/usb/devices/1-1"; mkdir -p "$UD/1-1:1.0" "$W/drv/rtl8xxxu"; ln -s "$W/drv/rtl8xxxu" "$UD/1-1:1.0/driver"
echo 0bda > "$UD/idVendor"; echo 8179 > "$UD/idProduct"; echo 00 > "$UD/bDeviceClass"; echo 480 > "$UD/speed"; echo Realtek > "$UD/manufacturer"; echo 802.11n > "$UD/product"; echo SECRETUSB > "$UD/serial"
echo "root=/dev/mmcblk0p2 androidboot.serialno=SECRET123 quiet" > "$R/proc/cmdline"
mkdir -p "$R/sys/firmware"; python3 - "$R/sys/firmware/fdt" <<'PY'
import struct, sys
strings = b""; body = b""
def pad(b): return b + bytes(-len(b) % 4)
def prop(name, val):
    global strings, body
    off = len(strings); strings += name + b"\0"; body += struct.pack(">3I", 3, len(val), off) + pad(val)
body += struct.pack(">I", 1) + pad(b"\0")
prop(b"model", b"Game Console R36S\0"); prop(b"serial-number", b"SECRET123\0"); prop(b"local-mac-address", b"\xaa\xbb\xcc\xdd\xee\xff")
prop(b"bootargs", b"quiet androidboot.serialno=SECRET123 rw\0")
body += struct.pack(">2I", 2, 9)
open(sys.argv[1], "wb").write(struct.pack(">10I", 0xd00dfeed, 40 + len(body) + len(strings), 40, 40 + len(body), 40, 17, 16, 0, len(strings), len(body)) + body + strings)
PY
PK_DMESG="$W/dmesg" PK_NAP=0 PK_ROOT="$R" sh "$TOOL" --no-cue >/dev/null 2>&1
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
grep -q '^PASS fp genuine RK3326: 4 x Cortex-A35, 978596 kB, OTP readable' "$F" && ok "fp: genuine check" || bad "fp genuine ($(grep 'fp genuine' "$F"))"
grep -q '^INFO fp panel id: da=38 db=21 dc=1f power=9c' "$F" && ok "fp: panel id from the kernel log" || bad "fp panel id"
grep -q '^INFO fp display: card0-DSI-1 connected 640x480' "$F" && ok "fp: display" || bad "fp display"
grep -q '^INFO fp rk817 chip name / version (0xed / 0xee): 81 / 70' "$F" && ok "fp: rk817 id registers" || bad "fp rk817 ($(grep 'fp rk817' "$F"))"
D=$R/flash/pockette-spike
[ "$(wc -l < "$D/codec-boot1.txt")" -eq 4 ] && ok "fp: codec registers 0x12-0x4f saved, nothing outside" || bad "fp codec file: $(cat "$D/codec-boot1.txt")"
cmp -s "$D/gpio-boot1.txt" "$R/sys/kernel/debug/gpio" && grep -q '^INFO fp gpio: 2 lines, 1 claimed' "$F" && ok "fp: gpio snapshot" || bad "fp gpio"
grep -q '^INFO fp sdio (wi-fi):  none' "$F" && ok "fp: no sdio" || bad "fp sdio"
grep -q '^INFO fp board-revision adc: 612 raw on ff288000.saradc ch0' "$F" && ok "fp: board-revision ADC" || bad "fp adc ($(grep 'fp board' "$F"))"
grep -q '^INFO fp battery: design 4000000 uAh, full 3380000 uAh' "$F" && ok "fp: battery" || bad "fp battery"
h=$(sed -n 's/^INFO fp model hash: \(fp-[0-9a-f]\{8\}\) .*/\1/p' "$F")
[ -n "$h" ] && grep -q "^fingerprint: $h$" "$D/fingerprint.txt" && grep -q '^panel-id: da=38' "$D/fingerprint.txt" && grep -q '^genuine: yes' "$D/fingerprint.txt" && ok "fp: model hash and fingerprint.txt" || bad "fp hash or fingerprint.txt"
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
grep -q '^step 15 of 15' "$R/flash/pockette-spike/progress.txt" && ok "progress reaches 15 of 15" || bad "progress"
BADL=$(grep -v -E '^(PASS|FAIL|INFO|SKIP) [^:]+: |^== .* ==$|^# |^end$|^(tool|boot|made|how|for): |^PASS [0-9]+  FAIL|^$' "$F" || true)
[ -z "$BADL" ] && ok "every line fits the grammar" || { bad "grammar: $BADL"; }
grep -q "^board label" "$R/flash/pockette-spike/notes.txt" && ok "notes template asks for the board label" || bad "notes template"
PK_ROOT="$R" sh "$TOOL" --no-load --no-cue >/dev/null 2>&1
[ -s "$R/flash/pockette-spike/report-boot2.txt" ] && [ -s "$F" ] && ok "second boot is a new file, first kept" || bad "boot counter"
grep -q "^INFO usb 1-1: 0bda:8179 class 00, 480 Mb/s, maker 'Realtek', name '802.11n', drivers: rtl8xxxu" "$F" && ok "usb IDs, names and driver" || bad "usb ($(grep '^INFO usb' "$F"))"
T1="$D/running-fdt-boot1.dtb"
[ -s "$T1" ] && [ "$(wc -c < "$T1")" = "$(wc -c < "$R/sys/firmware/fdt")" ] && grep -aq 'Game Console R36S' "$T1" && ok "the running device tree is saved" || bad "device tree"
! grep -raq 'SECRET123\|SECRETUSB' "$R/flash" && [ "$(od -An -tx1 "$T1" | tr -d ' \n' | grep -c aabbccddeeff)" = 0 ] && ok "no serial number or MAC address in anything written" || bad "a serial or MAC is in: $(grep -ral 'SECRET' "$R/flash")"
[ "$(sh "$TOOL" --version)" = "$(sed -n 's/^tool: pockette-spike-report //p' "$F")" ] && ok "--version matches the report's tool line" || bad "--version"
printf 'MemTotal: 1949844 kB\nMemAvailable: 1900000 kB\n' > "$R/proc/meminfo"
PK_ROOT="$R" sh "$TOOL" --no-load --no-cue --out "$W/two" >/dev/null 2>&1
grep -q '^PASS fp genuine RK3326: .* 1949844 kB' "$W/two/report-boot1.txt" && ok "a 2 GB unit is genuine" || bad "2 GB ($(grep 'fp genuine' "$W/two/report-boot1.txt"))"
# a killed run leaves a .partial file with no end, and the first report intact
PK_ROOT="$R" sh "$TOOL" --no-cue >/dev/null 2>&1 & P=$!; sleep 2; kill "$P" 2>/dev/null; wait "$P" 2>/dev/null
sleep 1
P3="$R/flash/pockette-spike/report-boot3.txt.partial"
if [ -s "$P3" ] && ! grep -qx end "$P3"; then ok "killed run leaves a partial file without end"; else bad "partial file"; fi
exit $fail
