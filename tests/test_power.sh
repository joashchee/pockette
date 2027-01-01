#!/bin/sh
# Tests the menu's Sleep, the power off the card grow ends with (a warm restart hangs on the unit), the power key's watcher and the GPU clock hold (to try on the unit) against fakes. Says nothing about
# whether a real R36S sleeps, wakes or restarts.
# usage: sh tests/test_power.sh   (SH=dash for dash)
HERE=$(cd "$(dirname "$0")" && pwd); REPO=$(cd "$HERE/.." && pwd); SH=${SH:-sh}
OV=$REPO/image/br2-external/board/r36s/overlay
W=$(mktemp -d "${TMPDIR:-/tmp}/pk-pw.XXXXXX") || exit 1; trap 'rm -rf "$W"' EXIT
fail=0; ok() { echo "ok   $1"; }; bad() { echo "FAIL $1"; fail=1; }
chk() { if eval "$2"; then ok "$1"; else bad "$1"; fi; }
R=$W/root; B=$W/bin; mkdir -p "$R/run/pockette" "$R/etc" "$R/boot/pockette" "$R/sys/power" "$R/sys/class/rtc/rtc0" "$R/proc/bus/input" "$B"
echo "0.0.13 (dos)" > "$R/etc/pockette-version"; echo u-test > "$R/run/pockette/unit-id"; echo "100.00 50.00" > "$R/proc/uptime"
for c in pockette-cue pockette-sound reboot poweroff; do printf '#!/bin/sh\necho "%s $*" >> "$PK_ROOT/calls"\n' "$c" > "$B/$c"; chmod +x "$B/$c"; done
export PK_ROOT=$R PK_LIB=$OV/usr/lib/pockette PK_NAP=0.01 PATH="$B:$PATH"
menu() { printf '%s\n' "$@" eof > "$W/keys"; : > "$R/calls"; PK_KEYFILE="$W/keys" $SH "$OV/usr/bin/pockette-menu" > "$W/screen" 2>&1 < /dev/null; }
down() { i=0; while [ $i -lt "$1" ]; do echo down; i=$((i+1)); done; }
: > "$R/boot/pockette/developer"   # Settings is then the 7th item of the top menu (no PlayFont or Hydrolik here), Sleep the 3rd of Settings (docs/UI.md)
# do_restart alone, taken from the menu script
restart() { : > "$R/calls"; $SH -c 'R=$PK_ROOT; ui_stop() { :; }; nap() { :; }; eval "$(sed -n "/^do_restart()/,/^}/p" "$1")"; do_restart' x "$OV/usr/bin/pockette-menu" > "$W/screen" 2>&1; }
cp "$OV/usr/bin/pockette-sleep" "$B/"; chmod +x "$B/pockette-sleep"
echo "freeze mem" > "$R/sys/power/state"
menu $(down 6) a $(down 2) a a
chk "Sleep writes mem to the kernel, sets the sound up again on waking, and drops its guard" "[ \"\$(cat $R/sys/power/state)\" = mem ] && grep -q 'pockette-sound apply' $R/calls && [ ! -e $R/run/pockette/sleep-guard ]"
echo "freeze" > "$R/sys/power/state"
menu $(down 6) a $(down 2) a a
chk "a kernel with no suspend to RAM says so and writes nothing" "grep -q 'this kernel cannot' $W/screen && [ \"\$(cat $R/sys/power/state)\" = freeze ]"
: > "$R/sys/class/rtc/rtc0/wakealarm"
restart
chk "a restart is a power off: a warm reboot hangs on the unit" "grep -q '^poweroff' $R/calls && ! grep -q '^reboot' $R/calls"
: > "$R/boot/pockette/restart-by-alarm"
restart
chk "with restart-by-alarm: the clock chip is set 10 s ahead and the unit powered off" "[ \"\$(cat $R/sys/class/rtc/rtc0/wakealarm)\" = +10 ] && grep -q '^poweroff' $R/calls && ! grep -q '^reboot' $R/calls"
rm "$R/sys/class/rtc/rtc0/wakealarm"
restart
chk "and without a clock alarm it powers off" "grep -q '^poweroff' $R/calls && ! grep -q '^reboot' $R/calls"

# the power key: a short press sleeps, held two seconds it powers off
printf 'N: Name="rk805 pwrkey"\nH: Handlers=event3\n' > "$R/proc/bus/input/devices"
key() {   # key SECONDS_HELD: a fake press let go after that long; the watcher then left to act
  printf '#!/bin/sh\necho "Event: type 1 (EV_KEY), code 116 (KEY_POWER), value 1"\nsleep %s\necho "Event: type 1 (EV_KEY), code 116 (KEY_POWER), value 0"\nsleep 0.5\n' "$1" > "$B/evtest"; chmod +x "$B/evtest"
  : > "$R/calls"; PK_HOLD=1 $SH "$OV/etc/init.d/S90power"; sleep 2.5
}
echo "freeze mem" > "$R/sys/power/state"; key 0.2
chk "a short press sleeps, and does not power off" "[ \"\$(cat $R/sys/power/state)\" = mem ] && ! grep -q poweroff $R/calls && grep -q 'pockette-sound apply' $R/calls"
echo "freeze mem" > "$R/sys/power/state"; key 1.6
chk "held, it powers off and does not sleep" "grep -q poweroff $R/calls && [ \"\$(cat $R/sys/power/state)\" = 'freeze mem' ]"
: > "$R/run/pockette/sleep-guard"; key 0.2
chk "the press that wakes the unit does nothing" "! grep -q poweroff $R/calls && [ \"\$(cat $R/sys/power/state)\" = 'freeze mem' ]"
rm "$R/run/pockette/sleep-guard"
echo "freeze" > "$R/sys/power/state"; key 0.2
chk "a kernel that cannot sleep: a short press powers off" "grep -q poweroff $R/calls"

# the GPU clock held, only when asked
G=$R/sys/class/devfreq/ff400000.gpu; mkdir -p "$G"; echo simple_ondemand > "$G/governor"
gpu() { $SH -c '. "$PK_LIB/common.sh"; . "$PK_LIB/clock.sh"; pk_gpu_hold; echo "rc=$? during=$(cat "$1/governor")"; pk_gpu_release; echo "after=$(cat "$1/governor")"' x "$G"; }
r=$(gpu); chk "without the file the GPU is left alone" "echo '$r' | grep -q 'rc=1 during=simple_ondemand'"
: > "$R/boot/pockette/gpu-performance"
r=$(gpu | tr '\n' ' '); chk "with it: performance for the game, then back" "echo '$r' | grep -q 'rc=0 during=performance after=simple_ondemand'"
[ $fail = 0 ] && echo "ALL PASSED" || echo "SOME FAILED"; exit $fail
