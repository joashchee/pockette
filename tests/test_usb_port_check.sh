#!/bin/sh
# Tests pockette-usb-port-check (docs/USB-PORT-CHECK.md) against a fake power chip (i2cget/i2cset on PATH) and a fake /sys/bus/usb: the radio
# leaves the bus when LDO9 goes off and a device on the USB-C port appears, LDO9 is put back, and nothing is switched on a board without the
# radio or where LDO9 is already off; a device in the USB-C port that takes the bus from the radio by itself (as on u-2c9ef08c, 2026-12-14)
# is found before anything is switched, also when the check starts with it plugged in. The stock card's controller restart (old scheme, dwc2 unbound and bound) runs against a fake kernel. Says nothing about a real R36S: whether LDO9 feeds the radio is what the check is for.
# usage: sh tests/test_usb_port_check.sh [shell]
SH=${1:-sh}
HERE=$(cd "$(dirname "$0")" && pwd); REPO=$(cd "$HERE/.." && pwd); OV="$REPO/image/br2-external/board/r36s/overlay"
W=$(mktemp -d "${TMPDIR:-/tmp}/pk-usbport.XXXXXX") || exit 1; trap 'rm -rf "$W"' EXIT
fail=0; ok() { echo "ok   $1"; }; bad() { echo "FAIL $1"; fail=1; }
chk() { if eval "$2"; then ok "$1"; else bad "$1"; fi; }
R=$W/root; D=$W/pmic; B=$W/bin; U=$R/sys/bus/usb/devices
mkdir -p "$R/boot" "$R/run/pockette" "$R/proc/asound/card0" "$R/etc" "$D" "$B" "$W/out"
echo "100.00 50.00" > "$R/proc/uptime"; echo "0.0.17" > "$R/etc/pockette-version"; echo rockchiprk817co > "$R/proc/asound/card0/id"
dev() {   # dev NAME VID PID PRODUCT
  mkdir -p "$U/$1"; echo "$2" > "$U/$1/idVendor"; echo "$3" > "$U/$1/idProduct"; echo "$4" > "$U/$1/product"; echo 480 > "$U/$1/speed"
}
# the fake chip: 0xb4 holds the enable bits; a write honours the write-enable nibble as the RK817 does. On LDO9 off the radio leaves the bus and,
# if $D/plugged says so, the USB-C device (a sound card) appears; on LDO9 on the radio is back and the device goes ($D/both keeps it).
cat > "$B/i2cget" <<'EOT'
#!/bin/sh
for a; do last=$a; done
[ -f "$FAKE/reg${last#0x}" ] && cat "$FAKE/reg${last#0x}" || echo 0x00
EOT
cat > "$B/i2cset" <<'EOT'
#!/bin/sh
for a; do l1=$l2; l2=$a; done
[ -e "$FAKE/refuse" ] && exit 1
old=$(cat "$FAKE/reg${l1#0x}" 2>/dev/null || echo 0x00); m=$(( (l2 >> 4) & 15 ))
new=$(( (old & ~m & 15) | (l2 & m) )); printf '0x%02x\n' "$new" > "$FAKE/reg${l1#0x}"
echo "${l1} ${l2}" >> "$FAKE/writes"
U=$PK_ROOT/sys/bus/usb/devices
if [ "${l1}" = 0xb4 ] && [ -e "$FAKE/otgdev" ] && [ $(( new & 4 )) = 4 ]; then
  mkdir -p "$U/1-1.x"; echo 0d8c > "$U/1-1.x/idVendor"; echo 0014 > "$U/1-1.x/idProduct"; echo "USB Audio Device" > "$U/1-1.x/product"; echo 12 > "$U/1-1.x/speed"
  mkdir -p "$PK_ROOT/proc/asound/card1"; echo Device > "$PK_ROOT/proc/asound/card1/id"
fi
[ "${l1}" = 0xb4 ] && [ -e "$FAKE/feeds" ] || exit 0
U=$PK_ROOT/sys/bus/usb/devices
if [ $(( new & 1 )) = 0 ]; then
  rm -rf "$U/1-1"
  [ -e "$FAKE/plugged" ] && { mkdir -p "$U/1-1.x"; echo 0d8c > "$U/1-1.x/idVendor"; echo 0014 > "$U/1-1.x/idProduct"; echo "USB Audio Device" > "$U/1-1.x/product"; echo 12 > "$U/1-1.x/speed"
    mkdir -p "$PK_ROOT/proc/asound/card1"; echo Device > "$PK_ROOT/proc/asound/card1/id"; }
else
  mkdir -p "$U/1-1"; echo 0bda > "$U/1-1/idVendor"; echo 8179 > "$U/1-1/idProduct"; echo "802.11n WLAN NIC" > "$U/1-1/product"; echo 480 > "$U/1-1/speed"
  [ -e "$FAKE/both" ] || { rm -rf "$U/1-1.x" "$PK_ROOT/proc/asound/card1"; }
fi
EOT
chmod +x "$B/i2cget" "$B/i2cset"
printf '#!/bin/sh\necho "[  101.0] usb 1-1: USB disconnect, device number 2"\necho "[  101.2] dwc2 ff300000.usb: fake kernel line"\n' > "$B/fakedmesg"; chmod +x "$B/fakedmesg"
export PK_ROOT="$R" PK_LIB="$OV/usr/lib/pockette" TMPDIR="$W" FAKE="$D" PATH="$B:$PATH" PK_CUES="$W/cues" PK_DMESG="$B/fakedmesg"
pc() { $SH "$OV/usr/bin/pockette-usb-port-check" --out "$W/out" --wait 1 "$@"; }
reset() { rm -rf "$U" "$R/proc/asound/card1" "$D"/* "$R/boot/pockette/wifi-radio"; mkdir -p "$U"; dev usb1 1d6b 0002 "DWC OTG Controller"; echo 0x0b > "$D/regb4"; echo 0x0c > "$D/regdc"; }

# 1. no radio: nothing is written to the power chip
reset
f=$(pc 2>"$W/e1"); rc=$?
chk "no radio: report written, exit 0" "[ -r \"$f\" ] && [ $rc = 0 ] || { cat $W/e1; false; }"
chk "no radio: says so and writes nothing to the power chip" "grep -q '^verdict	INFO	no built-in Wi-Fi radio on USB, with the USB-C port empty' $f && [ ! -e $D/writes ]"
chk "the report ends with the kernel's USB lines" "grep -q '^== the kernel.s USB lines' $f && grep -q 'USB disconnect, device number 2' $f"

# 2. the radio, LDO9 already off: not its supply, nothing written
reset; dev 1-1 0bda 8179 "802.11n WLAN NIC"; echo 0x0a > "$D/regb4"
f=$(pc 2>/dev/null)
chk "LDO9 off with the radio there: not its supply, nothing written" "grep -q 'LDO9 is off while the radio is on USB' $f && [ ! -e $D/writes ]"

# 3. LDO9 feeds the radio and a USB sound card waits on the port: found, then LDO9 back on and the radio back
reset; dev 1-1 0bda 8179 "802.11n WLAN NIC"; touch "$D/feeds" "$D/plugged"
f=$(pc 2>"$W/e3"); rc=$?
chk "start line names LDO9 on, its voltage and the radio" "grep -q '^start	INFO	LDO9 on (0xb4 0x0b, 0xdc 0x0c, 900 mV); radio at: 1-1' $f || { cat $f $W/e3; false; }"
chk "LDO9 off then on, only bit 0 touched (0x10, then 0x11)" "[ \"\$(cat $D/writes | tr '\n' ' ')\" = '0xb4 0x10 0xb4 0x11 ' ] && [ \"\$(cat $D/regb4)\" = 0x0b ]"
chk "the radio left the bus: LDO9 powers it" "grep -q '^radio	PASS	the radio left the bus' $f"
chk "the USB-C device seen with the radio off" "grep -q '^port	PASS	with the radio off the USB-C port works:.*0d8c:0014' $f"
chk "verdict: LDO9 powers the radio and the port works" "grep -q '^verdict	PASS	LDO9 powers the radio, and the USB-C port works' $f && grep -q '^verdict: LDO9 powers the radio' $f"
chk "LDO9 back on and the radio back" "grep -q '^restore	PASS	LDO9 on: written and read back' $f && grep -q '^restore	PASS	the radio came back' $f && [ -d $U/1-1 ]"
chk "one or the other: the device left when the radio came back" "grep -q '^back	INFO	with the radio back the USB-C device left the bus' $f"
chk "exit 0, no progress or ask file left" "[ $rc = 0 ] && [ ! -e $R/run/pockette/usb-port-check.progress ] && [ ! -e $R/run/pockette/usb-port-check.ask ]"

# 4. LDO9 is not the radio's supply: the radio stays, the verdict says so, LDO9 back on
reset; dev 1-1 0bda 8179 "802.11n WLAN NIC"
f=$(pc 2>/dev/null)
chk "radio stays: LDO9 is not its supply, put back on" "grep -q '^radio	INFO	the radio was still on the bus' $f && grep -q '^verdict	INFO	LDO9 does not switch the radio off' $f && [ \"\$(cat $D/regb4)\" = 0x0b ]"

# 5. the chip refuses the write: a FAIL, counted in the exit status
reset; dev 1-1 0bda 8179 "802.11n WLAN NIC"; touch "$D/refuse"
f=$(pc 2>/dev/null); rc=$?
chk "a refused write is a FAIL and the exit status counts it" "grep -q '^switch	FAIL	LDO9 off' $f && [ $rc -ge 1 ]"

# 6. step by step: a responder stands in for the menu; A at every stop leaves the radio off
reset; dev 1-1 0bda 8179 "802.11n WLAN NIC"; touch "$D/feeds" "$D/plugged"
responder() {
  while kill -0 "$1" 2>/dev/null; do
    if [ -e "$R/run/pockette/usb-port-check.ask" ]; then
      id=$(sed -n 1p "$R/run/pockette/usb-port-check.ask"); echo "$id" >> "$W/asks.log"; rm -f "$R/run/pockette/usb-port-check.ask"
      echo a > "$R/run/pockette/usb-port-check.answer"
    fi
    sleep 0.1
  done
}
: > "$W/asks.log"; pc --steps > "$W/steps.out" 2>"$W/steps.err" & sp=$!; responder $sp & rp=$!; wait $sp; rc=$?; wait $rp 2>/dev/null; f=$(cat "$W/steps.out")
chk "steps: asked to plug in, to start, about the tone and whether to keep it off" "[ \"\$(tr '\n' ' ' < $W/asks.log)\" = 'plug start heard keep ' ] || { cat $W/asks.log $W/steps.err; false; }"
chk "steps: you heard it, and the radio is left off at your choice" "grep -q '^sound	PASS	you heard the tone' $f && grep -q '^restore	INFO	left off at your choice' $f && [ \"\$(cat $D/regb4)\" = 0x0a ] && [ ! -d $U/1-1 ]"

# 7. step by step, B at the start: nothing switched
reset; dev 1-1 0bda 8179 "802.11n WLAN NIC"
responder_b() { while kill -0 "$1" 2>/dev/null; do [ -e "$R/run/pockette/usb-port-check.ask" ] && { rm -f "$R/run/pockette/usb-port-check.ask"; echo b > "$R/run/pockette/usb-port-check.answer"; }; sleep 0.1; done; }
pc --steps > "$W/steps.out" 2>/dev/null & sp=$!; responder_b $sp & rp=$!; wait $sp; wait $rp 2>/dev/null; f=$(cat "$W/steps.out")
chk "steps, B at the start: stopped, nothing written" "grep -q '^verdict	INFO	stopped by you' $f && [ ! -e $D/writes ]"

# 8. as on u-2c9ef08c: started with headphones in, so no radio; emptying the port brings it back, plugging in takes it away and the device comes
reset; dev 1-1.x 0d8c 0014 "USB Audio Device"
responder_port() {   # $2: whether the plugged-in device comes onto the bus
  while kill -0 "$1" 2>/dev/null; do
    if [ -e "$R/run/pockette/usb-port-check.ask" ]; then
      id=$(sed -n 1p "$R/run/pockette/usb-port-check.ask"); echo "$id" >> "$W/asks.log"; rm -f "$R/run/pockette/usb-port-check.ask"
      case $id in
        empty) rm -rf "$U/1-1.x"; dev 1-1 0bda 8179 "802.11n WLAN NIC" ;;
        plug) rm -rf "$U/1-1"; [ "$2" = comes ] && { dev 1-1.x 0d8c 0014 "USB Audio Device"; mkdir -p "$R/proc/asound/card1"; echo Device > "$R/proc/asound/card1/id"; } ;;
        replug) [ "$2" = on-replug ] && { dev 1-1.x 0d8c 0014 "USB Audio Device"; mkdir -p "$R/proc/asound/card1"; echo Device > "$R/proc/asound/card1/id"; } ;;
      esac
      if grep -qx "$id" "$W/answer-b" 2>/dev/null; then echo b; else echo a; fi > "$R/run/pockette/usb-port-check.answer"
    fi
    sleep 0.1
  done
}
: > "$W/answer-b"
: > "$W/asks.log"; pc --steps > "$W/steps.out" 2>"$W/steps.err" & sp=$!; responder_port $sp comes & rp=$!; wait $sp; rc=$?; wait $rp 2>/dev/null; f=$(cat "$W/steps.out")
chk "port taken: asked to empty the port, plug in, then the tone" "[ \"\$(tr '\n' ' ' < $W/asks.log)\" = 'empty plug heard ' ] || { cat $W/asks.log $W/steps.err; false; }"
chk "port taken: the radio came back with the port empty, left when plugged in" "grep -q '^empty	PASS	the radio came onto the bus (at 1-1)' $f && grep -q '^plug	PASS	the radio left the bus .* with nothing switched' $f"
chk "port taken: the device came, verdict says no switching is needed, nothing written" "grep -q '^port	PASS	the USB-C device came:.*0d8c:0014' $f && grep -q '^verdict	PASS	a device in the USB-C port takes the bus from the radio, and it works' $f && [ ! -e $D/writes ] && [ $rc = 0 ]"

# 9. the same, but the device never comes (what the headphones did on u-2c9ef08c), the OTG switch off (0x02, as read there): it is offered,
# switched on, nothing comes even so, and it is switched off again (B to keeping it)
reset; dev 1-1 0bda 8179 "802.11n WLAN NIC"; echo 0x02 > "$D/regb4"; echo otgkeep > "$W/answer-b"
: > "$W/asks.log"; pc --steps > "$W/steps.out" 2>"$W/steps.err" & sp=$!; responder_port $sp stays-away & rp=$!; wait $sp; wait $rp 2>/dev/null; f=$(cat "$W/steps.out")
chk "port taken, no device: asked to plug in, about the OTG switch, to plug in again" "[ \"\$(tr '\n' ' ' < $W/asks.log)\" = 'plug otg replug otgkeep ' ] || { cat $W/asks.log $W/steps.err; false; }"
chk "port taken, no device: the OTG switch read as off, switched on and back off (0x44, 0x40), the boost untouched" "grep -q '^otg	INFO	0xb4 0x02: the boost on, the OTG switch off' $f && [ \"\$(tr '\n' ' ' < $D/writes)\" = '0xb4 0x44 0xb4 0x40 ' ] && [ \"\$(cat $D/regb4)\" = 0x02 ]"
chk "port taken, no device: the verdict says so, with the kernel's lines" "grep -q '^otg	INFO	with the OTG switch on the device still did not come' $f && grep -q '^verdict	INFO	a device in the USB-C port takes the bus from the radio, but the device did not come' $f && grep -q 'USB disconnect' $f"

# 10. the OTG switch was what was missing: on, the headphones come, the tone is asked about, and it is kept on
reset; dev 1-1 0bda 8179 "802.11n WLAN NIC"; echo 0x02 > "$D/regb4"; touch "$D/otgdev"; : > "$W/answer-b"
: > "$W/asks.log"; pc --steps > "$W/steps.out" 2>"$W/steps.err" & sp=$!; responder_port $sp stays-away & rp=$!; wait $sp; wait $rp 2>/dev/null; f=$(cat "$W/steps.out")
chk "OTG switch on: the device comes, the tone, kept on" "[ \"\$(tr '\n' ' ' < $W/asks.log)\" = 'plug otg heard otgkeep ' ] && grep -q '^otg	PASS	with the OTG switch on the USB-C device came:.*0d8c:0014' $f && grep -q '^verdict	PASS	.*works after the OTG step' $f && grep -q '^otg	INFO	left on at your choice' $f && [ \"\$(cat $D/regb4)\" = 0x06 ] || { cat $W/asks.log $f; false; }"

# 11. the OTG switch changes nothing, but plugging in again does (the kernel had given up on the device)
reset; dev 1-1 0bda 8179 "802.11n WLAN NIC"; echo 0x02 > "$D/regb4"; : > "$W/answer-b"
: > "$W/asks.log"; pc --steps > "$W/steps.out" 2>"$W/steps.err" & sp=$!; responder_port $sp on-replug & rp=$!; wait $sp; wait $rp 2>/dev/null; f=$(cat "$W/steps.out")
chk "plugged in again: the device comes, the tone is asked about" "[ \"\$(tr '\n' ' ' < $W/asks.log)\" = 'plug otg replug heard otgkeep ' ] && grep -q '^replug	PASS	plugged in again, the USB-C device came:.*0d8c:0014' $f && grep -q '^verdict	PASS' $f || { cat $W/asks.log $f; false; }"

# 12. the stock card's step (read 2026-12-14): the OTG switch changes nothing and neither does plugging in again; restarting the USB
# controller (old scheme on, dwc2 unbound and bound) brings the headphones. A fake kernel acts on the unbind and bind files.
reset; dev 1-1 0bda 8179 "802.11n WLAN NIC"; echo 0x02 > "$D/regb4"; echo otgkeep > "$W/answer-b"
DW=$R/sys/bus/platform/drivers/dwc2; mkdir -p "$DW/ff300000.usb" "$R/sys/module/usbcore/parameters"; : > "$DW/unbind"; : > "$DW/bind"
echo N > "$R/sys/module/usbcore/parameters/old_scheme_first"
fake_kernel() {
  while kill -0 "$1" 2>/dev/null; do
    if [ "$(cat "$DW/unbind")" = ff300000.usb ]; then : > "$DW/unbind"; rmdir "$DW/ff300000.usb"; echo unbind >> "$W/kernel.log"; fi
    if [ "$(cat "$DW/bind")" = ff300000.usb ]; then : > "$DW/bind"; mkdir -p "$DW/ff300000.usb"; echo "bind $(cat "$R/sys/module/usbcore/parameters/old_scheme_first")" >> "$W/kernel.log"
      dev 1-1.x 0d8c 0014 "USB Audio Device"; mkdir -p "$R/proc/asound/card1"; echo Device > "$R/proc/asound/card1/id"; fi
    sleep 0.1
  done
}
: > "$W/asks.log"; : > "$W/kernel.log"; pc --steps > "$W/steps.out" 2>"$W/steps.err" & sp=$!; responder_port $sp stays-away & rp=$!; fake_kernel $sp & kp=$!
wait $sp; rc=$?; wait $rp $kp 2>/dev/null; f=$(cat "$W/steps.out")
chk "controller restart: asked after the OTG step, then the tone" "[ \"\$(tr '\n' ' ' < $W/asks.log)\" = 'plug otg replug otgkeep reset heard ' ] || { cat $W/asks.log $W/steps.err; false; }"
chk "controller restart: old scheme on before the unbind and bind" "[ \"\$(tr '\n' ' ' < $W/kernel.log)\" = 'unbind bind 1 ' ] && grep -q '^reset	PASS	usbcore old_scheme_first on' $f && grep -q '^reset	PASS	the USB controller bound again' $f"
chk "controller restart: the device came, the verdict names the restart" "grep -q '^reset	PASS	after the restart the USB-C device came:.*0d8c:0014' $f && grep -q '^verdict	PASS	.*once the USB controller is restarted' $f && [ $rc = 0 ] || { cat $f; false; }"

# 13. as on u-2c9ef08c's third run (2026-12-14): headphones plugged in before the check, the kernel gave up on the port, and emptied it the
# radio does not come back by itself. The check restarts the controller (no old scheme), the radio comes back, and the flow goes on.
reset; dev 1-1.x 0d8c 0014 "USB Audio Device"; echo 0x02 > "$D/regb4"; : > "$W/answer-b"
mkdir -p "$DW/ff300000.usb" "$R/sys/module/usbcore/parameters"; : > "$DW/unbind"; : > "$DW/bind"; echo N > "$R/sys/module/usbcore/parameters/old_scheme_first"
responder_given_up() {
  while kill -0 "$1" 2>/dev/null; do
    if [ -e "$R/run/pockette/usb-port-check.ask" ]; then
      id=$(sed -n 1p "$R/run/pockette/usb-port-check.ask"); echo "$id" >> "$W/asks.log"; rm -f "$R/run/pockette/usb-port-check.ask"
      case $id in
        empty) rm -rf "$U/1-1.x" ;;
        plug) rm -rf "$U/1-1"; dev 1-1.x 0d8c 0014 "USB Audio Device"; mkdir -p "$R/proc/asound/card1"; echo Device > "$R/proc/asound/card1/id" ;;
      esac
      if grep -qx "$id" "$W/answer-b" 2>/dev/null; then echo b; else echo a; fi > "$R/run/pockette/usb-port-check.answer"
    fi
    sleep 0.1
  done
}
fake_kernel_radio() {   # on bind, the radio is found again
  while kill -0 "$1" 2>/dev/null; do
    if [ "$(cat "$DW/unbind")" = ff300000.usb ]; then : > "$DW/unbind"; rmdir "$DW/ff300000.usb"; echo unbind >> "$W/kernel.log"; fi
    if [ "$(cat "$DW/bind")" = ff300000.usb ]; then : > "$DW/bind"; mkdir -p "$DW/ff300000.usb"; echo "bind $(cat "$R/sys/module/usbcore/parameters/old_scheme_first")" >> "$W/kernel.log"
      dev 1-1 0bda 8179 "802.11n WLAN NIC"; fi
    sleep 0.1
  done
}
: > "$W/asks.log"; : > "$W/kernel.log"; pc --steps > "$W/steps.out" 2>"$W/steps.err" & sp=$!; responder_given_up $sp & rp=$!; fake_kernel_radio $sp & kp=$!
wait $sp; rc=$?; wait $rp $kp 2>/dev/null; f=$(cat "$W/steps.out")
chk "port given up: asked to empty, to restart the controller, to plug in, then the tone" "[ \"\$(tr '\n' ' ' < $W/asks.log)\" = 'empty rescan plug heard ' ] || { cat $W/asks.log $W/steps.err $f; false; }"
chk "port given up: restarted without the old scheme, the radio came back" "[ \"\$(tr '\n' ' ' < $W/kernel.log)\" = 'unbind bind N ' ] && grep -q '^rescan	PASS	the radio came back (at 1-1)' $f"
chk "port given up: the flow went on, the device came, nothing written to the power chip" "grep -q '^verdict	PASS	a device in the USB-C port takes the bus from the radio, and it works' $f && [ ! -e $D/writes ] && [ $rc = 0 ] || { cat $f; false; }"

# 14. B to the controller restart: nothing restarted, and with the radio still away it says there is none
reset; mkdir -p "$DW/ff300000.usb"; : > "$DW/unbind"; : > "$DW/bind"; echo rescan > "$W/answer-b"
: > "$W/asks.log"; : > "$W/kernel.log"; pc --steps > "$W/steps.out" 2>"$W/steps.err" & sp=$!; responder_given_up $sp & rp=$!; fake_kernel_radio $sp & kp=$!
wait $sp; wait $rp $kp 2>/dev/null; f=$(cat "$W/steps.out")
chk "B to the restart: nothing restarted, no radio said" "[ ! -s $W/kernel.log ] && grep -q '^rescan	INFO	no controller restart' $f && grep -q '^verdict	INFO	no built-in Wi-Fi radio' $f || { cat $W/asks.log $f; false; }"
# 15. a radio seen before and not on the bus now: the check does not call it a board without one
reset; dev 1-1 0bda 8179 "802.11n WLAN NIC"; echo 0x0a > "$D/regb4"; pc >/dev/null 2>&1; rm -rf "$U/1-1"; f=$(pc 2>"$W/e15")
chk "a remembered radio is named, nothing written" "grep -q '^verdict	INFO	this unit has the built-in Wi-Fi radio (seen before)' $f && [ ! -e $D/writes ] || { cat $f $W/e15; false; }"
rm -rf "$R/sys/bus/platform" "$R/sys/module"

chk "refuses a bad --wait" "! $SH $OV/usr/bin/pockette-usb-port-check --wait abc 2>/dev/null && ! $SH $OV/usr/bin/pockette-usb-port-check --wait 0 2>/dev/null"
chk "the menu offers it in the Developer group only" "grep -q '\"USB port check\") run_usb_port_check' $OV/usr/bin/pockette-menu && grep -q 'run(\"USB port check\")' $OV/usr/share/pockette/menu/model.lua"
exit $fail
