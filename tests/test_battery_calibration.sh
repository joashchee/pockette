#!/bin/sh
# Tests the battery's capacity calibration (usr/lib/pockette/gauge.sh, pockette-battery calib) and the low-battery dot (ui.sh) against fakes.
# Says nothing about which figures the real RK817 gauge gives: that is for a unit (Settings > Battery > Gauge readings).
# usage: sh tests/test_battery_calibration.sh   (SH=dash for dash)
HERE=$(cd "$(dirname "$0")" && pwd); REPO=$(cd "$HERE/.." && pwd); SH=${SH:-sh}
OV=$REPO/image/br2-external/board/r36s/overlay
W=$(mktemp -d "${TMPDIR:-/tmp}/pk-cal.XXXXXX") || exit 1; trap 'rm -rf "$W"' EXIT
fail=0; ok() { echo "ok   $1"; }; bad() { echo "FAIL $1"; fail=1; }
chk() { if eval "$2"; then ok "$1"; else bad "$1"; fi; }
R=$W/root; B=$W/bin; mkdir -p "$R/run/pockette" "$R/etc" "$R/boot" "$R/proc/sys/kernel/random" "$B"
echo u-test > "$R/run/pockette/unit-id"; echo "100.00 50.00" > "$R/proc/uptime"; echo aaaaaaaa-bbbb > "$R/proc/sys/kernel/random/boot_id"
BAT=$R/sys/class/power_supply/battery; mkdir -p "$BAT"; echo Battery > "$BAT/type"; echo Discharging > "$BAT/status"
cp "$OV/usr/bin/pockette-battery" "$B/"; chmod +x "$B/pockette-battery"
export PK_ROOT=$R PK_LIB=$OV/usr/lib/pockette PATH="$B:$PATH"
CAL=$R/boot/pockette-units/u-test/battery-calibration.tsv

echo "# the windows"
# a driver: the gauge polled every 4 s at the current given, the charge falling one percent every 300 s (so 1200 µA... see below)
poll() {   # poll PCT STATUS CURRENT_UA SECONDS_SINCE_BOOT
  echo "$4.00 0" > "$R/proc/uptime"; echo "$4" > "$R/cs.sec"
  $SH -c '. "$PK_LIB/common.sh"; . "$PK_LIB/gauge.sh"; [ -r "$PK_ROOT/gstate" ] && . "$PK_ROOT/gstate"; pk_gauge_poll "$1" "$2" "$3"; { echo "G_P0=$G_P0"; echo "G_Q=$G_Q"; echo "G_T0=$G_T0"; echo "G_PREV=$G_PREV"; echo "G_LASTCS=$G_LASTCS"; } > "$PK_ROOT/gstate"' x "$1" "$2" "$3"
}
rm -f "$R/gstate"
# 2000 mA drain, 1 % every 100 s: 2000 mA for 100 s = 55.6 mAh per percent: a 5555 mAh battery
t=100; p=90
poll $p Discharging 2000000 $t
while [ $p -gt 68 ]; do i=0; while [ $i -lt 25 ]; do t=$((t+4)); poll $p Discharging 2000000 $t; i=$((i+1)); done; p=$((p-1)); poll $p Discharging 2000000 $((t+1)); t=$((t+1)); done
chk "ten percent of unbroken discharge writes a window, and two windows two lines" "[ \$(wc -l < $CAL) = 2 ]"
l=$(head -n 1 $CAL)
chk "its capacity is the current added up over the fall: 2000 mA for 1000 s over 10 % is about 5555 mAh, at a mean draw of 2000 mA" "[ \$(echo \"\$l\" | awk -F'\t' '{print \$8}') -ge 5400 ] && [ \$(echo \"\$l\" | awk -F'\t' '{print \$8}') -le 5700 ] && [ \$(echo \"\$l\" | awk -F'\t' '{print \$9}') -ge 1950 ]"
echo "# what breaks a window"
fall() {   # fall FROM TO [STATUS]: the charge falls a percent at a time, a look every 4 s, 100 s a percent, from the clock t
  _q=$1; while [ $_q -gt $2 ]; do _i=0; while [ $_i -lt 24 ]; do t=$((t+4)); poll $_q ${3:-Discharging} 2000000 $t; _i=$((_i+1)); done; _q=$((_q-1)); t=$((t+4)); poll $_q ${3:-Discharging} 2000000 $t; done
}
rm -f "$CAL" "$R/gstate"; t=100; poll 90 Discharging 2000000 $t
fall 90 85; fall 85 84 Charging; fall 84 74
chk "a charger in the middle throws the window away: what follows is too short" "[ ! -s $CAL ]"
rm -f "$CAL" "$R/gstate"; t=100; poll 90 Discharging 2000000 $t; fall 90 79
chk "an unbroken ten percent (from the first change) does write one" "[ \$(wc -l < $CAL) = 1 ]"
rm -f "$CAL" "$R/gstate"; t=100; poll 90 Discharging 2000000 $t; fall 90 86; t=$((t+9000)); poll 85 Discharging 2000000 $t; fall 85 79
chk "a long stall (sleep, a freeze) starts it again" "[ ! -s $CAL ]"
rm -f "$CAL" "$R/gstate"; t=100; poll 90 Discharging 2000000 $t; : > "$R/run/pockette/sleep-guard"; fall 90 85; rm "$R/run/pockette/sleep-guard"; fall 85 79
chk "going to sleep starts it again" "[ ! -s $CAL ]"
rm -f "$CAL" "$R/gstate"; t=100; poll 90 Discharging "" $t
_q=90; while [ $_q -gt 79 ]; do _i=0; while [ $_i -lt 25 ]; do t=$((t+4)); poll $_q Discharging "" $t; _i=$((_i+1)); done; _q=$((_q-1)); done
chk "a gauge with no current reading measures nothing" "[ ! -s $CAL ]"

echo "# what the pages say"
rm -f "$CAL"; printf '1\taaaaaaaa\t1\t90\t80\t1000\t5555000000\t5555\t2000\n1\taaaaaaaa\t2\t80\t70\t1000\t5000000000\t5000\t1800\n1\taaaaaaaa\t3\t70\t60\t1000\t5400000000\t5400\t1900\n' > "$CAL"
echo 3500000 > "$BAT/charge_full"; echo 4000000 > "$BAT/charge_full_design"; echo 70 > "$BAT/capacity"; echo 1900000 > "$BAT/current_now"; echo 3900000 > "$BAT/voltage_avg"
s=$($SH $B/pockette-battery status)
chk "status: the measured capacity is the middle one, with the gauge's own figure beside it" "echo \"\$s\" | grep -q 'Measured  *5400 mAh (middle of 3' && echo \"\$s\" | grep -q 'The gauge says  *3500 mAh full, 4000 mAh when new'"
chk "status: the current, and the time left at the recent draw" "echo \"\$s\" | grep -q 'Current  *1900 mA' && echo \"\$s\" | grep -q 'Draw  *1900 mA lately; about 1 h 59 min left' && echo \"\$s\" | grep -q '3.90 V'"
c=$($SH $B/pockette-battery calibration)
chk "the measurements page lists them, newest first" "[ \"\$(echo \"\$c\" | sed -n 3p | awk '{print \$1}')\" = 70 ] && echo \"\$c\" | grep -q '5555 mAh'"
g=$($SH $B/pockette-battery gauge)
chk "the gauge page lists every attribute the board offers" "echo \"\$g\" | grep -q 'current_now  *1900000' && echo \"\$g\" | grep -q 'voltage_avg'"
$SH $B/pockette-battery clear; chk "clear takes the measurements too" "[ ! -e $CAL ] && $SH $B/pockette-battery status | grep -q 'not measured yet'"

echo "# the low-battery dot"
cp "$OV/usr/bin/pockette-menu" "$B/"
printf '#!/bin/sh\n:\n' > "$B/pockette-cue"; chmod +x "$B/pockette-cue"
dotrun() {   # dotrun PCT: the menu idles two seconds of fake time at that charge
  echo "$1" > "$BAT/capacity"; echo Discharging > "$BAT/status"
  printf 't+100\nt+100\nt+100\nt+100\nt+100\nt+100\nt+100\nt+100\nt+100\nt+100\neof\n' > "$W/keys"
  PK_KEYFILE="$W/keys" PK_NAP=0.01 $SH "$B/pockette-menu" > "$W/screen" 2>&1 < /dev/null
}
dotrun 15
n=$(grep -c "$(printf '\033\\[91;40m')" "$W/screen")
chk "at 15 % the red dot is drawn at the top left" "grep -q \"$(printf '\033')\\[1;1H$(printf '\033')\\[91;40m\" $W/screen"
chk "and blinks: it is also taken away again" "grep -q \"$(printf '\033')\\[1;1H$(printf '\033')\\[97;44m $(printf '\033')\" $W/screen"
dotrun 25
chk "at 25 % there is no dot" "! grep -q '91;40m' $W/screen"
dotrun 20
chk "at exactly 20 % there is none (under 20)" "! grep -q '91;40m' $W/screen"
echo Charging > "$BAT/status"; echo 10 > "$BAT/capacity"; printf 't+100\nt+100\neof\n' > "$W/keys"; PK_KEYFILE="$W/keys" PK_NAP=0.01 $SH "$B/pockette-menu" > "$W/screen" 2>&1 < /dev/null
chk "under 20 % on the charger the dot still shows (the rule is the charge)" "grep -q '91;40m' $W/screen"
[ $fail = 0 ] && echo "ALL PASSED" || echo "SOME FAILED"; exit $fail
