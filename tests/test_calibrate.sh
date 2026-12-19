#!/bin/sh
# Tests pockette-calibrate (docs/CALIBRATION.md) against a fake sysfs and stand-in tools. Says nothing about a real R36S.
# usage: sh tests/test_calibrate.sh [shell]
SH=${1:-sh}
HERE=$(cd "$(dirname "$0")" && pwd); OV="$HERE/../image/br2-external/board/r36s/overlay"
W=$(mktemp -d "${TMPDIR:-/tmp}/pk-cali.XXXXXX") || exit 1; trap 'rm -rf "$W"' EXIT
fail=0; ok() { echo "ok   $1"; }; bad() { echo "FAIL $1"; fail=1; }
chk() { if eval "$2"; then ok "$1"; else bad "$1"; fi; }
B=$W/bin; R=$W/root
C=$R/sys/devices/system/cpu/cpu0/cpufreq; BAT=$R/sys/class/power_supply/battery; BL=$R/sys/class/backlight/bl
mkdir -p "$B" "$R/sys/devices/system/cpu/cpufreq" "$R/run/pockette" "$R/etc" "$R/boot" "$R/proc" "$R/dev" "$C" "$BAT" "$BL" "$R/sys/class/thermal/thermal_zone0"
echo u-test > "$R/run/pockette/unit-id"; echo "100.00 50.00" > "$R/proc/uptime"
echo "600000 1008000 1296000" > "$C/scaling_available_frequencies"; echo "1416000 1512000" > "$C/scaling_boost_frequencies"
echo 0 > "$R/sys/devices/system/cpu/cpufreq/boost"; echo schedutil > "$C/scaling_governor"; echo "schedutil performance" > "$C/scaling_available_governors"
echo 600000 > "$C/scaling_min_freq"; echo 600000 > "$C/cpuinfo_min_freq"; echo 1296000 > "$C/scaling_max_freq"; echo 1296000 > "$C/scaling_cur_freq"
echo Battery > "$BAT/type"; echo Discharging > "$BAT/status"; echo 90 > "$BAT/capacity"; echo 500000 > "$BAT/current_avg"; echo 4000000 > "$BAT/voltage_avg"
echo 200 > "$BL/brightness"; echo 255 > "$BL/max_brightness"; echo 50000 > "$R/sys/class/thermal/thermal_zone0/temp"
# aplay stand-in: underruns at the lowest clock only
cat > "$B/aplay" <<M
#!/bin/sh
[ "\$(cat "$C/scaling_max_freq")" = 600000 ] && echo "underrun!!! (at least 1.000 ms long)" >&2
exit 0
M
chmod +x "$B/aplay"
run() { PATH="$B:$PATH" PK_ROOT="$R" PK_LIB="$OV/usr/lib/pockette" PK_CAL_SECS=0 PK_CAL_TICK=0 PK_CAL_MB=1 PK_CAL_DISK_MB=1 $SH "$OV/usr/bin/pockette-calibrate" "$@"; }
UNIT=$R/boot/pockette-units/u-test

echo "# the full run"
f=$(run full 2> "$W/err"); rc=$?
chk "it ends well and names its report" "[ $rc = 0 ] && [ -r \"$f\" ] && [ \"\$(tail -n 1 $f)\" = end ]"
chk "power: 0.5 A at 4 V is 2.00 W" "grep -q 'idle: 2.00 W' $f"
chk "every clock up to 1416, none over-volted" "grep -q '^1416 ' $f && ! grep -q '1512' $f"
chk "the floor is the first clock from which sound stays clean" "grep -q 'clean sound under load: 1008 MHz\$' $f && grep -qx floor_mhz=1008 $UNIT/calibration.conf && grep -qx max_mhz=1416 $UNIT/calibration.conf"
chk "clocks, governor, brightness and boost are as before" "[ \$(cat $C/scaling_min_freq) = 600000 ] && [ \$(cat $C/scaling_max_freq) = 1296000 ] && [ \$(cat $C/scaling_governor) = schedutil ] && [ \$(cat $BL/brightness) = 200 ] && [ \$(cat $R/sys/devices/system/cpu/cpufreq/boost) = 0 ]"
chk "nothing is applied by itself" "[ ! -e $R/boot/pockette/calibration.conf ]"

echo "# use, boot, stop using"
run apply; chk "apply raises the lowest clock" "[ \$(cat $C/scaling_min_freq) = 1008000 ]"
echo 600000 > "$C/scaling_min_freq"; run boot; chk "and boot does it again" "[ \$(cat $C/scaling_min_freq) = 1008000 ]"
echo 600000 > "$C/scaling_min_freq"; echo u-other > "$R/run/pockette/unit-id"; run boot
chk "another unit's card changes nothing" "[ \$(cat $C/scaling_min_freq) = 600000 ]"; echo u-test > "$R/run/pockette/unit-id"
run apply; run unapply; chk "unapply puts the lowest clock back" "[ ! -e $R/boot/pockette/calibration.conf ] && [ \$(cat $C/scaling_min_freq) = 600000 ]"

echo "# refusals"
echo 10 > "$BAT/capacity"; chk "a nearly empty battery: no full run" "! run full >/dev/null 2>&1"
echo Charging > "$BAT/status"; chk "no run-down on the charger" "! run rundown >/dev/null 2>&1"
echo Discharging > "$BAT/status"; echo 3700000 > "$BAT/voltage_avg"; chk "nor from a battery that is not full" "! run rundown >/dev/null 2>&1"

echo "# the run-down and its curve"
echo 100 > "$BAT/capacity"; echo 3400000 > "$BAT/voltage_avg"; echo 99 > "$BAT/capacity"
PK_POWEROFF="touch $W/off" run rundown >/dev/null 2>&1; chk "a gauge that says nearly full but 3.40 V ends it and powers off (too few samples: no curve)" "[ ! -e $UNIT/battery-curve.tsv ]"
# 101 samples, 100 s apart, 1 A, falling 4.10 V to 3.40 V
awk 'BEGIN { for (k = 0; k <= 100; k++) printf "%d %d 1000000 50 40000\n", k * 100, 4100000 - k * 7000 }' > "$UNIT/battery-rundown.tsv"
run curve > "$W/curve.out" 2>&1
chk "a whole discharge: complete, 2777 mAh" "grep -q 'complete, 2777 mAh from 4.10 V to 3.40 V' $W/curve.out"
chk "half the charge is at the middle voltage" "awk '\$1 == 50 { exit !(\$2 >= 3743 && \$2 <= 3757) }' $UNIT/battery-curve.tsv"
echo 3750000 > "$BAT/voltage_avg"
s=$(PATH="$B:$PATH" PK_ROOT="$R" PK_LIB="$OV/usr/lib/pockette" $SH "$OV/usr/bin/pockette-battery" status)
chk "Battery status shows the charge by the curve" "echo \"\$s\" | grep -qE 'Calibrated  +(49|50|51) % by'"
chk "the results page has the report and the curve" "run results | grep -q 'battery curve (percent' && run results | grep -q '^In use: no'"
echo "# the menu: with sounds, or silently"
printf '#!/bin/sh\necho "$1" >> "%s/cues"\n' "$W" > "$B/pockette-cue"
printf '#!/bin/sh\necho "$1" >> "%s/runs"; sleep 0.3\n' "$W" > "$B/pockette-calibrate"
chmod +x "$B/pockette-cue" "$B/pockette-calibrate"
menu() { rm -f "$W/cues" "$W/runs"; printf '%s\n' "$@" eof > "$W/keys"
  PATH="$B:$PATH" PK_ROOT="$R" PK_LIB="$OV/usr/lib/pockette" PK_KEYFILE="$W/keys" PK_NAP=0.01 $SH "$OV/usr/bin/pockette-menu" --item "Full calibration" > "$W/screen" 2>&1 < /dev/null; }
menu x '!sleep 2' t+1 b b
chk "X runs it with no sound at all" "grep -qx full $W/runs && [ ! -e $W/cues ] && grep -q 'Calibrating silently' $W/screen"
menu a '!sleep 2' t+1 b b
chk "A runs it with the sounds" "grep -qx full $W/runs && [ -s $W/cues ]"
[ $fail = 0 ] && echo "ALL PASSED" || echo "SOME FAILED"; exit $fail
