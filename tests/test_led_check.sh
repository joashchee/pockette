#!/bin/sh
# Tests pockette-led-check and the report's leds section (docs/LED-CHECK.md) against a fake /sys/class/leds: each LED is switched off, on and blinking
# in turn, read back, and put back as it was; a LED the kernel refuses is a FAIL; no LEDs is said, not an error. Says nothing about a real R36S or
# what a person would see.
# usage: sh tests/test_led_check.sh [shell]
SH=${1:-sh}
HERE=$(cd "$(dirname "$0")" && pwd); REPO=$(cd "$HERE/.." && pwd); OV="$REPO/image/br2-external/board/r36s/overlay"
W=$(mktemp -d "${TMPDIR:-/tmp}/pk-led.XXXXXX") || exit 1; trap 'rm -rf "$W"' EXIT
fail=0; ok() { echo "ok   $1"; }; bad() { echo "FAIL $1"; fail=1; }
chk() { if eval "$2"; then ok "$1"; else bad "$1"; fi; }
R=$W/root; mkdir -p "$R/boot" "$R/run" "$R/proc" "$R/etc" "$W/out"; echo "100.00 50.00" > "$R/proc/uptime"; echo "0.0.16" > "$R/etc/pockette-version"
L=$R/sys/class/leds; mkdir -p "$L/led" "$L/mmc0::"
echo 1 > "$L/led/max_brightness"; echo 0 > "$L/led/brightness"; echo "[none] timer heartbeat" > "$L/led/trigger"
echo 255 > "$L/mmc0::/max_brightness"; echo 255 > "$L/mmc0::/brightness"; echo "none [mmc0] timer" > "$L/mmc0::/trigger"
export PK_ROOT="$R" PK_LIB="$OV/usr/lib/pockette" TMPDIR="$W"
lc() { $SH "$OV/usr/bin/pockette-led-check" "$@"; }

f=$(lc --out "$W/out" --hold 1 2>"$W/lc.log"); rc=$?
chk "led-check-1.txt written, exit 0" "[ \"$f\" = $W/out/led-check-1.txt ] && [ -r \"$f\" ] && [ $rc = 0 ] || { cat $W/lc.log; false; }"
chk "both LEDs listed with their start state" "grep -q '^led	INFO	start: brightness 0 of 1, trigger none' $f && grep -q '^mmc0::	INFO	start: brightness 255 of 255, trigger mmc0' $f"
chk "off, on and the blink are each passed for the plain LED" "grep -q '^led	PASS	off: written and read back' $f && grep -q '^led	PASS	on (1): written and read back' $f && grep -q '^led	PASS	blink: trigger timer set' $f"
chk "the on level is the LED's own maximum (255)" "grep -q '^mmc0::	PASS	on (255)' $f"
chk "every LED is put back as it was: level, trigger" "[ \"\$(cat $L/led/brightness)\" = 0 ] && [ \"\$(cat $L/led/trigger)\" = none ] && [ \"\$(cat $L/mmc0::/trigger)\" = mmc0 ]"
chk "the person is asked what they saw, for each LED" "[ \$(grep -c '	ASK	' $f) = 2 ]"
chk "no progress file left behind" "[ ! -e $R/run/pockette/led-check.progress ]"

# a LED that refuses a write (a read-only file) is a FAIL, and the check goes on
mkdir -p "$L/stuck"; echo 1 > "$L/stuck/max_brightness"; echo 1 > "$L/stuck/brightness"; echo "[none]" > "$L/stuck/trigger"; chmod a-w "$L/stuck/brightness" "$L/stuck/trigger"
f=$(lc --out "$W/out" --hold 1 2>/dev/null); rc=$?
if [ "$(id -u)" = 0 ]; then echo "skip: a refused write (running as root can write a read-only file)"; else
chk "a LED that refuses writes is a FAIL (the others still ran), exit status counts it" "grep -q '^stuck	FAIL	off:' $f && grep -q '^led	PASS	off' $f && [ $rc -ge 1 ]"; fi
chmod u+w "$L/stuck/brightness" "$L/stuck/trigger" 2>/dev/null; rm -rf "$L/stuck"

# the report names them
rep=$($SH "$OV/usr/bin/pockette-report" 2>/dev/null)
chk "the device report has a leds section with each LED" "printf '%s\n' \"\$rep\" | grep -q '^== leds ==' && printf '%s\n' \"\$rep\" | grep -q 'INFO led led: brightness 0 of 1, trigger none' && printf '%s\n' \"\$rep\" | grep -q 'INFO led mmc0::: brightness 255 of 255, trigger '"

# step by step (--steps): the LED stays in each state until the person answers; a responder stands in for the menu
responder() {
  while kill -0 "$1" 2>/dev/null; do
    if [ -e "$R/run/pockette/led-check.ask" ]; then
      id=$(sed -n 1p "$R/run/pockette/led-check.ask"); cp "$R/run/pockette/led-check.ask" "$W/ask.$id"; echo "$id $(sed -n 2p "$R/run/pockette/led-check.ask")" >> "$W/asks.log"
      # what the LED was at the moment of the question (a fake sysfs file): the test answers only after reading it
      for l in led mmc0::; do echo "$id $l $(cat "$L/$l/brightness" 2>/dev/null) $(cat "$L/$l/trigger" 2>/dev/null)" >> "$W/state.log"; done
      rm -f "$R/run/pockette/led-check.ask"
      eval "a=\${ANS_$(echo $id | tr '-' '_'):-a}"; echo "$a" > "$R/run/pockette/led-check.answer"
    fi
    sleep 0.1
  done
}
run_steps() { : > "$W/asks.log"; : > "$W/state.log"; $SH "$OV/usr/bin/pockette-led-check" --steps --out "$W/outs" > "$W/steps.out" 2>"$W/steps.err" & sp=$!; responder $sp & rp=$!; wait $sp; rc=$?; wait $rp 2>/dev/null; sf=$(cat "$W/steps.out"); }
echo 0 > "$L/led/brightness"; echo "[none] timer heartbeat" > "$L/led/trigger"; echo 255 > "$L/mmc0::/brightness"; echo "none [mmc0] timer" > "$L/mmc0::/trigger"
mkdir -p "$L/led" "$L/mmc0::"; echo 1 > "$L/led/max_brightness"; echo 255 > "$L/mmc0::/max_brightness"
run_steps
chk "stops: start, then for each LED a go stop and one stop per state (off, on, blink)" "[ \"\$(cut -d' ' -f1 $W/asks.log | tr '\n' ' ')\" = 'start base-blue base-red led-1 led-1-off led-1-on led-1-blink led-2 led-2-off led-2-on led-2-blink ' ]"
chk "the question comes while the LED is in that state (held, not timed)" "grep -q '^led-1-off led 0 ' $W/state.log && grep -q '^led-1-on led 1 ' $W/state.log && grep -q '^led-2-off mmc0:: 0 ' $W/state.log"
chk "the other LED is switched off while one is tested" "grep -q '^led-1-on mmc0:: 0 ' $W/state.log && grep -q '^led-2-on led 0 ' $W/state.log"
chk "the baseline is asked first, before anything is changed, with the kernel's own states on the screen" "grep -q 'BLUE LED' $W/ask.base-blue && grep -q 'led: brightness 0' $W/ask.base-blue && grep -q 'RED LED' $W/ask.base-red && grep -q '^baseline	PASS	blue:' $sf && grep -q '^baseline	PASS	red:' $sf"
chk "the text says to look at the whole board, and what to answer" "grep -qi 'LOOK AT THE WHOLE BOARD' $W/ask.led-1-off && grep -q 'A = yes' $W/ask.led-1-off"
chk "the answers are results, not ASK lines: lit at ON and blinking pass, lit at OFF is noted" "grep -q '^led	PASS	lit at ON' $sf && grep -q '^led	PASS	blinking: you saw' $sf && grep -q '^led	INFO	lit at OFF' $sf && ! grep -q '	ASK	' $sf"
chk "LEDs are put back" "[ \"\$(cat $L/led/brightness)\" = 0 ] && [ \"\$(cat $L/mmc0::/brightness)\" = 255 ]"
ANS_led_1_off=a ANS_led_1_on=b ANS_led_2_on=x run_steps
chk "dark at ON is INFO (not fitted, hidden or active low), not sure is INFO" "grep -q '^led	INFO	dark at ON' $sf && grep -q '^mmc0::	INFO	you were not sure at ON' $sf"
chk "lit at OFF and dark at ON: the polarity is named (probably active low)" "grep -q '^led	INFO	polarity: lit at brightness 0 and dark at 1: this LED is probably ACTIVE LOW' $sf"
ANS_led_1_off=b ANS_led_1_on=a run_steps
chk "dark at OFF and lit at ON: as the board file says" "grep -q '^led	PASS	dark at OFF, as expected' $sf && grep -q '^led	INFO	polarity: dark at 0 and lit at 1, as the board file says' $sf"
ANS_led_1=b run_steps
chk "B at a LED skips it and goes on to the next" "grep -q '^led	INFO	skipped by you' $sf && ! grep -q '^led-1-off' $W/asks.log && grep -q '^led-2-off' $W/asks.log"
ANS_start=b run_steps
chk "B at the start cancels: one stop, nothing switched" "[ \"\$(cat $W/asks.log)\" = 'start go' ] && grep -q '^cancelled	INFO' $sf && ! grep -q 'PASS' $sf"
rm -f "$W"/ask.*
rm -rf "$L"/*

# none at all
rm -rf "$L"/*
f=$(lc --out "$W/out" --hold 1 2>/dev/null); rc=$?
chk "no LEDs: said, exit 0" "grep -q '^leds	INFO	no LED in /sys/class/leds' $f && [ $rc = 0 ]"
rep=$($SH "$OV/usr/bin/pockette-report" 2>/dev/null)
chk "and the report says so" "printf '%s\n' \"\$rep\" | grep -q 'INFO leds: none in /sys/class/leds'"
chk "refuses a bad --hold" "! $SH $OV/usr/bin/pockette-led-check --hold abc 2>/dev/null && ! $SH $OV/usr/bin/pockette-led-check --hold 0 2>/dev/null"
[ $fail = 0 ] && echo "ALL PASSED" || { echo "SOME FAILED"; exit 1; }
