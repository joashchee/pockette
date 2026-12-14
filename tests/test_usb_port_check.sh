#!/bin/sh
# Tests pockette-usb-port-check (docs/USB-PORT-CHECK.md) against a fake power chip (i2cget/i2cset on PATH) and a fake /sys/bus/usb: the radio
# leaves the bus when LDO9 goes off and a device on the USB-C port appears, LDO9 is put back, and nothing is switched on a board without the
# radio or where LDO9 is already off. Says nothing about a real R36S: whether LDO9 feeds the radio is what the check is for.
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
export PK_ROOT="$R" PK_LIB="$OV/usr/lib/pockette" TMPDIR="$W" FAKE="$D" PATH="$B:$PATH" PK_CUES="$W/cues"
pc() { $SH "$OV/usr/bin/pockette-usb-port-check" --out "$W/out" --wait 1 "$@"; }
reset() { rm -rf "$U" "$R/proc/asound/card1" "$D"/*; mkdir -p "$U"; dev usb1 1d6b 0002 "DWC OTG Controller"; echo 0x0b > "$D/regb4"; echo 0x0c > "$D/regdc"; }

# 1. no radio: nothing is written to the power chip
reset
f=$(pc 2>"$W/e1"); rc=$?
chk "no radio: report written, exit 0" "[ -r \"$f\" ] && [ $rc = 0 ] || { cat $W/e1; false; }"
chk "no radio: says so and writes nothing to the power chip" "grep -q '^verdict	INFO	no built-in Wi-Fi radio' $f && [ ! -e $D/writes ]"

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
chk "steps: asked to start, about the tone and whether to keep it off" "[ \"\$(tr '\n' ' ' < $W/asks.log)\" = 'start heard keep ' ] || { cat $W/asks.log $W/steps.err; false; }"
chk "steps: you heard it, and the radio is left off at your choice" "grep -q '^sound	PASS	you heard the tone' $f && grep -q '^restore	INFO	left off at your choice' $f && [ \"\$(cat $D/regb4)\" = 0x0a ] && [ ! -d $U/1-1 ]"

# 7. step by step, B at the start: nothing switched
reset; dev 1-1 0bda 8179 "802.11n WLAN NIC"
responder_b() { while kill -0 "$1" 2>/dev/null; do [ -e "$R/run/pockette/usb-port-check.ask" ] && { rm -f "$R/run/pockette/usb-port-check.ask"; echo b > "$R/run/pockette/usb-port-check.answer"; }; sleep 0.1; done; }
pc --steps > "$W/steps.out" 2>/dev/null & sp=$!; responder_b $sp & rp=$!; wait $sp; wait $rp 2>/dev/null; f=$(cat "$W/steps.out")
chk "steps, B at the start: stopped, nothing written" "grep -q '^verdict	INFO	stopped by you' $f && [ ! -e $D/writes ]"

chk "refuses a bad --wait" "! $SH $OV/usr/bin/pockette-usb-port-check --wait abc 2>/dev/null && ! $SH $OV/usr/bin/pockette-usb-port-check --wait 0 2>/dev/null"
chk "the menu offers it in the Developer group only" "grep -q '\"USB port check\") run_usb_port_check' $OV/usr/bin/pockette-menu && grep -q 'run(\"USB port check\")' $OV/usr/share/pockette/menu/model.lua"
exit $fail
