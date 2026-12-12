#!/bin/sh
# Tests the date and time (pockette-clock, the menu's dialog) and the battery history (pockette-battery) against fakes. Says nothing about a
# real R36S: its RTC while off and what its fuel gauge reports are for a unit to show.
# usage: sh tests/test_clock_battery.sh   (SH=dash for dash)
HERE=$(cd "$(dirname "$0")" && pwd); REPO=$(cd "$HERE/.." && pwd); SH=${SH:-sh}
OV=$REPO/image/br2-external/board/r36s/overlay
W=$(mktemp -d "${TMPDIR:-/tmp}/pk-cb.XXXXXX") || exit 1; trap 'rm -rf "$W"' EXIT
fail=0; ok() { echo "ok   $1"; }; bad() { echo "FAIL $1"; fail=1; }
chk() { if eval "$2"; then ok "$1"; else bad "$1"; fi; }
R=$W/root; B=$W/bin; mkdir -p "$R/run/pockette" "$R/etc" "$R/boot/pockette" "$R/proc/sys/kernel/random" "$R/sys/class/rtc/rtc0" "$B"
echo "0.0.14 (dos)" > "$R/etc/pockette-version"; touch -t 202601010000 "$R/etc/pockette-version"
echo u-test > "$R/run/pockette/unit-id"; echo "100.00 50.00" > "$R/proc/uptime"
for c in pockette-cue hwclock; do printf '#!/bin/sh\necho "%s $*" >> "$PK_ROOT/calls"\n' "$c" > "$B/$c"; chmod +x "$B/$c"; done
# a fake date: +%s is the fake clock's time, -s @N sets it; anything else is the real date
cat > "$B/fdate" <<'EOT'
#!/bin/sh
case "$*" in
  +%s) cat "$PK_ROOT/now" ;;
  "-u -s @"*) echo "${3#@}" > "$PK_ROOT/now" ;;
  *) exec date "$@" ;;
esac
EOT
chmod +x "$B/fdate"
for c in pockette-clock pockette-battery; do cp "$OV/usr/bin/$c" "$B/"; chmod +x "$B/$c"; done
export PK_ROOT=$R PK_LIB=$OV/usr/lib/pockette PK_DATE="$B/fdate" PATH="$B:$PATH"
CK="$SH $B/pockette-clock"

echo "# pockette-clock"
echo 1000 > "$R/now"; $CK set "2026-12-12 10:30" 8
chk "10:30 at UTC+8 is 02:30 UTC (1797042600)" "[ \$(cat $R/now) = 1797042600 ]"
chk "the zone is saved, the time kept, the RTC written" "[ \$(cat $R/boot/pockette/timezone) = 8 ] && [ \$(cat $R/boot/pockette/clock.txt) = 1797042600 ] && grep -q 'hwclock -w -u' $R/calls"
$CK set "2028-02-29 00:00" 0
chk "a leap day: 2028-02-29 UTC is 1835395200" "[ \$(cat $R/now) = 1835395200 ]"
$CK set "2026-08-09 08:09" -5
chk "leading zeros are not octal, and a zone west of UTC adds" "[ \$(cat $R/now) = 1786280940 ]"
echo 1000 > "$R/now"
chk "no such day, hour, zone or form is refused, and the clock not touched" "! $CK set '2027-02-29 00:00' 0 2>/dev/null && ! $CK set '2026-01-01 24:00' 0 2>/dev/null && ! $CK set '2026-01-01 00:00' 15 2>/dev/null && ! $CK set 'tomorrow' 0 2>/dev/null && [ \$(cat $R/now) = 1000 ]"
z=$($SH -c '. "$PK_LIB/common.sh"; echo "$TZ"')
chk "TZ for every script, written POSIX's way round, the name three characters" "[ '$z' = '<-05>5' ]"
echo 8 > "$R/boot/pockette/timezone"; h=$($SH -c '. "$PK_LIB/common.sh"; date -r "$PK_ROOT/etc/pockette-version" +%z')
chk "and the date program reads it as UTC+8" "[ '$h' = +0800 ]"
rm -f "$R/sys/class/rtc/rtc0/since_epoch"; echo 1797042600 > "$R/boot/pockette/clock.txt"
echo 1800000000 > "$R/now"; $CK restore
chk "restore never moves the clock back" "[ \$(cat $R/now) = 1800000000 ]"
echo 1000 > "$R/now"; $CK restore
chk "a clock that starts old is brought to the newest: the saved time over the build's day" "[ \$(cat $R/now) = 1797042600 ] && grep -q 'saved on the card' $R/run/pockette/clock-restored"
echo 1797050000 > "$R/sys/class/rtc/rtc0/since_epoch"; echo 1000 > "$R/now"; $CK restore
chk "an RTC that kept counting wins" "[ \$(cat $R/now) = 1797050000 ] && grep -q 'the RTC' $R/run/pockette/clock-restored"
echo 1797060000 > "$R/now"; $CK save
chk "save keeps the time" "[ \$(cat $R/boot/pockette/clock.txt) = 1797060000 ]"

echo "# the menu's dialog"
cp "$OV/usr/bin/pockette-menu" "$B/"; rm -f "$R/boot/pockette/timezone" "$R/boot/pockette/clock-asked"
menu() { printf '%s\n' "$@" eof > "$W/keys"; PK_KEYFILE="$W/keys" PK_ASK_DATE=1 PK_NAP=0.01 $SH "$B/pockette-menu" > "$W/screen" 2>&1 < /dev/null; }
echo 1797042600 > "$R/now"
menu left up up up up up up up up a
chk "the first start asks; the zone field, up eight times, A: set at UTC+8" "grep -q 'Set the date and time' $W/screen && [ \$(cat $R/boot/pockette/timezone) = 8 ]"
chk "and is not asked again" "[ -e $R/boot/pockette/clock-asked ] && menu b && ! grep -q 'Set the date and time' $W/screen"
rm -f "$R/boot/pockette/clock-asked" "$R/boot/pockette/timezone"; echo 5 > "$R/now"
menu b
chk "B is not now: nothing set, and remembered" "[ \$(cat $R/now) = 5 ] && [ ! -e $R/boot/pockette/timezone ] && [ -e $R/boot/pockette/clock-asked ]"

echo "# pockette-battery"
BAT=$R/sys/class/power_supply/battery; mkdir -p "$BAT"; echo Battery > "$BAT/type"; echo 90 > "$BAT/capacity"; echo Discharging > "$BAT/status"
echo 3912000 > "$BAT/voltage_now"; echo 2700000 > "$BAT/charge_full"; echo 3000000 > "$BAT/charge_full_design"; echo 312 > "$BAT/temp"
echo 11111111-2222 > "$R/proc/sys/kernel/random/boot_id"
BT="$SH $B/pockette-battery"
LOG=$R/boot/pockette-units/u-test/battery-history.tsv
at() { echo "$1.00 0.00" > "$R/proc/uptime"; echo "$2" > "$BAT/capacity"; shift 2; $BT sample "$@"; }
at 10 90 session
chk "a sample is r3i6nos's line (13 fields) and the current as a 14th, the voltage in mV" "[ \$(awk -F'\t' '{print NF}' $LOG) = 14 ] && grep -q \"	11111111	10	.*	session	-	90	Discharging	3912	2700000	3000000	312	-\" $LOG"
at 610 88 app-start "Doom"          # the menu: 600 s, 2 %
at 1510 83 tick                     # Doom: 900 s, 5 %
at 2410 78 app-end                  # Doom: 900 s, 5 %
at 2420 78 sleep
at 9620 76 wake                     # asleep: 7200 s, 2 %
s=$($BT status)
chk "the live reading and health" "echo \"\$s\" | grep -q 'Charge  *76 % (Discharging)' && echo \"\$s\" | grep -q '3.91 V' && echo \"\$s\" | grep -q '31.2 C' && echo \"\$s\" | grep -q 'Health  *90 %'"
chk "average drain and time left" "echo \"\$s\" | grep -q 'Average drain  *5.2 % an hour' && echo \"\$s\" | grep -q 'Time left'"
a=$($BT apps)
chk "use by app: the game 20 %/h, the sleep 1 %/h, the menu" "echo \"\$a\" | grep -q '^Doom  *30 min  *10%  *20.0 %/h' && echo \"\$a\" | grep -q '^(asleep)  *2 h 00 min  *2%  *1.0 %/h' && echo \"\$a\" | grep -q '^(menu)'"
echo 33333333-4444 > "$R/proc/sys/kernel/random/boot_id"; at 5 70 session
chk "a start with no shutdown before it is counted" "$BT status | grep -q 'Ended abruptly  *1 of 1'"
chk "history, newest first" "[ \"\$($BT history | sed -n 3p | awk '{print \$2}')\" = session ]"
echo Charging > "$BAT/status"; n=$(wc -l < "$LOG"); at 905 99 tick
chk "charging is recorded and counts as no drain" "[ \$(wc -l < $LOG) -gt $n ] && $BT status | grep -q 'Average drain  *5.2 %'"
i=0; while [ $i -lt 12 ]; do PK_BATTERY_KEEP=5 $BT sample tick; i=$((i+1)); done
echo x >/dev/null
$SH -c 'i=0; while [ $i -lt 600 ]; do printf "1\ta\t1\t1\ttick\t-\t50\tFull\t-\t-\t-\t-\t-\n"; i=$((i+1)); done' >> "$LOG"; PK_BATTERY_KEEP=5 $BT sample tick
chk "the log is trimmed to its newest lines" "[ \$(wc -l < $LOG) = 5 ]"
$BT clear; chk "clear empties it" "[ ! -e $LOG ] && $BT history | grep -q 'Nothing recorded'"
rm -rf "$BAT"; $BT sample tick; chk "no battery: nothing recorded, no error" "[ ! -e $LOG ]"
[ $fail = 0 ] && echo "ALL PASSED" || echo "SOME FAILED"; exit $fail
