#!/bin/sh
# Tests pockette-usb-detect (docs/USB-DETECT.md) against a fake /sys, /proc and dwc2: the list of what is wired to what, the search with its
# port restarts, and that nothing is written to the power chip on a board without the radio. Says nothing about a real R36S.
# usage: sh tests/test_usb_detect.sh [shell]
SH=${1:-sh}
HERE=$(cd "$(dirname "$0")" && pwd); OV="$HERE/../image/br2-external/board/r36s/overlay"
W=$(mktemp -d "${TMPDIR:-/tmp}/pk-usbd.XXXXXX") || exit 1
trap 'rm -rf "$W"' EXIT
fail=0; chk() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; fail=1; fi; }

R=$W/root; B=$W/bin; U=$R/sys/bus/usb/devices; DW=$R/sys/bus/platform/drivers/dwc2; SC=$R/sys/module/usbcore/parameters/old_scheme_first
mkdir -p "$R/run/pockette" "$R/proc/asound" "$R/boot" "$U" "$B" "$DW" "${SC%/*}"; echo "100.00 0" > "$R/proc/uptime"
printf '#!/bin/sh\necho "$*" >> "%s/i2cset.calls"\n' "$W" > "$B/i2cset"
printf '#!/bin/sh\necho "$*" >> "%s/sound.calls"\n' "$W" > "$B/pockette-sound"
printf '#!/bin/sh\ncat "%s/dmesg" 2>/dev/null\n' "$W" > "$B/fakedmesg"
printf '#!/bin/sh\necho "2: eth0    inet 192.0.2.7/24 brd"\n' > "$B/fakeip"
chmod +x "$B"/*
export PK_ROOT="$R" PK_LIB="$OV/usr/lib/pockette" PATH="$B:$PATH" PK_DMESG="$B/fakedmesg" PK_IP="$B/fakeip" PK_NAP=0.05 PK_USBC_PAUSE=0.05
ud() { $SH "$OV/usr/bin/pockette-usb-detect" "$@"; }
dev() { mkdir -p "$U/$1"; echo "$2" > "$U/$1/idVendor"; echo "$3" > "$U/$1/idProduct"; echo "$4" > "$U/$1/product"; echo 480 > "$U/$1/speed"; }
headset() { dev 1-1 3302 3bc2 "USB-C Digital Audio"; mkdir -p "$U/1-1/1-1:1.0/sound/card1" "$R/proc/asound/card1/pcm0p" "$R/proc/asound/card1/pcm0c"; echo Audio > "$R/proc/asound/card1/id"; : > "$R/proc/asound/card1/usbid"; }
reset() { rm -rf "$U"/* "$R/proc/asound/card1" "$W/i2cset.calls" "$W/sound.calls" "$W/dmesg" "$W/kernel.log" "$W/out" "$R/boot/pockette/wifi-radio" "$R/run/pockette/usbc-turn"; echo N > "$SC"; rm -rf "$DW"/*; mkdir -p "$DW/ff300000.usb"; : > "$DW/unbind"; : > "$DW/bind"; }
# the fake kernel: follows unbind and bind; at the bind number $2 it runs $3
kernel() {
  _b=0
  while kill -0 "$1" 2>/dev/null; do
    if [ "$(cat "$DW/unbind" 2>/dev/null)" = ff300000.usb ]; then : > "$DW/unbind"; rmdir "$DW/ff300000.usb"; fi
    if [ "$(cat "$DW/bind" 2>/dev/null)" = ff300000.usb ]; then : > "$DW/bind"; mkdir -p "$DW/ff300000.usb"; _b=$((_b+1)); echo "bind $(cat "$SC")" >> "$W/kernel.log"; [ "$_b" = "$2" ] && $3; fi
    sleep 0.02
  done
}

# 1. the list: nothing
reset; f=$(ud --list)
chk "nothing plugged in is said" "printf '%s' \"\$f\" | grep -q '^Nothing is detected'"

# 2. the list: a headset, a keyboard, a network adapter, a stick, the radio
reset; headset
dev 1-2 046d c31c "Keyboard K120"; mkdir -p "$U/1-2/1-2:1.0/0003:046D:C31C.0001/input/input5"; echo "Logitech Keyboard" > "$U/1-2/1-2:1.0/0003:046D:C31C.0001/input/input5/name"
dev 1-3 0bda 8153 "USB 10/100/1000 LAN"; mkdir -p "$U/1-3/1-3:1.0/net/eth0"
dev 1-4 0781 5567 "Cruzer"; mkdir -p "$U/1-4/1-4:1.0/host0/target0:0:0/0:0:0:0/block/sda"
dev 1-5 1234 0001 "Mystery"; mkdir -p "$U/1-5/1-5:1.0"
dev 1-6 0bda 8179 "802.11n WLAN NIC"
printf 'out=usb:Audio\n' > "$R/run/pockette/sound-state"
ud --list > "$W/list"
chk "the radio is not counted" "grep -q '^Detected: 5' $W/list && grep -q '^Built-in Wi-Fi radio (1-6): on the bus, not used' $W/list"
chk "headset: its card plays and records, and the sound goes there" "grep -q \"Sound card 1 'Audio': plays and records\" $W/list && grep -q \"Pockette's sound plays here\" $W/list && grep -q '^Sound now plays on: USB card Audio' $W/list || { cat $W/list; false; }"
chk "keyboard, network with its address, storage, unknown device" "grep -q 'Keys or pointer: Logitech Keyboard' $W/list && grep -q 'Network eth0: 192.0.2.7' $W/list && grep -q 'Storage sda' $W/list && grep -q 'No driver' $W/list"
rm -f "$R/run/pockette/sound-state"

# 3. search with the device there: no restart
reset; headset
f=$(ud --search --wait 1 --out "$W/out"); rc=$?
chk "already there: exit 0, not restarted, sound routed" "[ $rc = 0 ] && grep -q '^result: found after 0 restart' $f && [ -z \"\$(cat $DW/bind)\" ] && grep -q apply $W/sound.calls"
chk "no lock or progress left" "[ ! -e $R/run/pockette/usbc-manual ] && [ ! -e $R/run/pockette/usb-detect.progress ]"

# 4. no radio: comes at the second restart; nothing written to the power chip, no old scheme
reset
ud --search --wait 1 --tries 4 --out "$W/out" > "$W/o" & sp=$!; kernel $sp 2 headset & kp=$!; wait $sp; rc=$?; wait $kp; f=$(cat "$W/o")
chk "comes at the second restart" "[ $rc = 0 ] && grep -q '^result: found after 2 restart' $f || { cat $f; false; }"
chk "no radio: controller restarts only" "[ ! -e $W/i2cset.calls ] && [ \"\$(cat $SC)\" = N ]"

# 5. a radio board (seen by the kernel): a plain restart first, then the OTG switch and the old scheme, in turns
reset; echo "usb 1-1: New USB device found, idVendor=0bda, idProduct=8179, bcdDevice= 0.00" > "$W/dmesg"
ud --search --wait 1 --tries 4 --out "$W/out" > "$W/o" & sp=$!; kernel $sp 3 headset & kp=$!; wait $sp; rc=$?; wait $kp
chk "radio board: plain, full, plain" "[ $rc = 0 ] && [ \"\$(tr '\n' ' ' < $W/kernel.log)\" = 'bind 0 bind 1 bind 0 ' ] && [ \$(grep -c '0xb4 0x44' $W/i2cset.calls) = 1 ] || { cat $W/kernel.log; false; }"

# 5b. the radio seen once is remembered: a later boot with a device in the port from the start never shows it
reset; dev 1-1 0bda 8179 "radio"; ud --list > /dev/null; rm -rf "$U"/*; headset; ud --search --wait 1 --out "$W/out" > /dev/null; rm -rf "$U"/* "$R/proc/asound/card1"; rm -f "$W/i2cset.calls"
ud --search --wait 1 --tries 2 --out "$W/out" > "$W/o" & sp=$!; kernel $sp 2 headset & kp=$!; wait $sp; rc=$?; wait $kp
chk "radio remembered: OTG switch and old scheme with no sign of it" "[ $rc = 0 ] && grep -q '0xb4 0x44' $W/i2cset.calls && [ \"\$(cat $SC)\" = 1 ]"
# 5c. another unit's mark does not count
reset; mkdir -p "$R/boot/pockette"; echo u-00000000 > "$R/boot/pockette/wifi-radio"
ud --search --wait 1 --tries 2 --out "$W/out" > "$W/o" & sp=$!; kernel $sp 1 headset & kp=$!; wait $sp; rc=$?; wait $kp
chk "another unit's radio mark: plain restarts" "[ $rc = 0 ] && [ ! -e $W/i2cset.calls ]"

# 6. nothing ever comes
reset
ud --search --wait 1 --tries 2 --out "$W/out" > "$W/o" & sp=$!; kernel $sp 0 true & kp=$!; wait $sp; rc=$?; wait $kp; f=$(cat "$W/o")
chk "nothing: exit 1 after 2 restarts" "[ $rc = 1 ] && grep -q '^result: nothing after 2 restart' $f && [ \$(grep -c bind $W/kernel.log) = 2 ]"

# 7. stopped by the person
reset
ud --search --wait 30 --tries 5 --out "$W/out" > "$W/o" & sp=$!; sleep 0.5; : > "$R/run/pockette/usb-detect.stop"; wait $sp; rc=$?; f=$(cat "$W/o")
chk "stop: ends at once, nothing restarted" "[ $rc = 1 ] && grep -q '^result: stopped by you' $f && [ -z \"\$(cat $DW/bind)\" ]"

chk "refuses a bad --tries and no mode" "! ud --search --tries x 2>/dev/null && ! ud 2>/dev/null"
chk "both menus offer it" "grep -q '\"USB devices\") run_usb_devices' $OV/usr/bin/pockette-menu && grep -q 'run(\"USB devices\")' $OV/usr/share/pockette/menu/model.lua"

# 8. the dialog through the menu: open, A, A (start), then back
reset; headset; { printf 'a\na\n'; for i in 1 2 3 4 5 6; do echo '!sleep 1.2'; done; printf 'b\neof\n'; } > "$W/keys"
cp "$OV/usr/bin/pockette-usb-detect" "$B/"; printf '#!/bin/sh\n:\n' > "$B/pockette-cue"; chmod +x "$B/pockette-cue"
PK_KEYFILE="$W/keys" $SH "$OV/usr/bin/pockette-menu" --item "USB devices" > "$W/menu.out" 2>&1 < /dev/null; rc=$?
chk "dialog: lists, searches and shows the result" "[ $rc = 0 ] && grep -q 'USB-C Digital Audio' $W/menu.out && grep -q 'Search: found after 0' $W/menu.out && grep -q 'A search' $W/menu.out && grep -q 'Why: on R36S boards with built-in Wi-Fi' $W/menu.out || { tail -n 30 $W/menu.out; false; }"

# 9. the top bar's marks
reset; headset; dev 1-2 046d c31c "Keyboard"; mkdir -p "$U/1-2/1-2:1.0/input/input5"; dev 1-3 1234 0001 "Mystery"; dev 1-6 0bda 8179 "radio"
printf 'jack=in\n' > "$R/run/pockette/sound-state"; printf 'DATA_AT=/roms2\n' > "$R/run/pockette/cards"
conn() { $SH -c '. "$PK_LIB/common.sh"; . "$PK_LIB/connected.sh"; pk_connected_save; cat "$RUN/connected"'; }
chk "marks: jack, USB sound, keys, storage, other; not the radio" "[ \"\$(conn)\" = 'jack usbaudio keys storage usb' ] || { conn; false; }"
bar=$($SH -c '. "$PK_LIB/common.sh"; . "$PK_LIB/ui.sh"; COLS=64; T_SHOW=0; T_DIRTY=1; toast_draw' 2>/dev/null)
chk "console bar: the marks at the right end" "printf '%s' \"\$bar\" | grep -q '1;58H.*\342\210\251\342\231\253\342\211\241\342\226\240\342\227\231' 2>/dev/null || printf '%s' \"\$bar\" | grep -qF \"\$(printf '\342\210\251\342\231\253\342\211\241\342\226\240\342\227\231')\""
rm -f "$R/run/pockette/sound-state" "$R/run/pockette/cards"; reset
chk "marks: nothing connected is an empty line" "[ -z \"\$(conn)\" ]"
exit $fail
