#!/bin/sh
# The built-in Wi-Fi radio told to let go of the USB-C port (docs/USB-DETECT.md): the request pockette-radio-detach sends (its ioctl caught, not
# sent), and pockette-hotplug and the search with a fake USB bus: the radio leaves, refuses, is kept, or a device was there since power on.
# Says nothing about a real radio. usage: sh tests/test_radio_detach.sh [shell]
SH=${1:-sh}
OV=$(cd "$(dirname "$0")/.." && pwd)/image/br2-external/board/r36s/overlay
command -v python3 >/dev/null || { echo "SKIP no python3"; exit 0; }
W=$(mktemp -d "${TMPDIR:-/tmp}/pk-radio.XXXXXX") || exit 1; HP=
quit() { [ -z "$HP" ] || { kill "$HP" 2>/dev/null; wait "$HP" 2>/dev/null; }; HP=; }
trap 'quit; rm -rf "$W"' EXIT
fail=0; chk() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; fail=1; fi; }
R=$W/root; U=$R/sys/bus/usb/devices; B=$W/bin; DW=$R/sys/bus/platform/drivers/dwc2; EV=$R/run/pockette/events
mkdir -p "$B"
export PK_ROOT="$R" PK_LIB="$OV/usr/lib/pockette" PK_RADIO_WAIT=0.3

# 1. the tool: what it sends
cat > "$W/tool.py" <<'P'
import ctypes, importlib.machinery, importlib.util, io, contextlib, os, shutil, struct, sys
ov, root, how = sys.argv[1:4]
sys.dont_write_bytecode = True
l = importlib.machinery.SourceFileLoader("t", ov + "/usr/bin/pockette-radio-detach")
s = importlib.util.spec_from_loader("t", l); t = importlib.util.module_from_spec(s); l.exec_module(t)
dev = root + "/sys/bus/usb/devices/1-1"; calls = []
def ioctl(fd, request, arg):
    assert len(arg) == 24 and request >> 16 & 0x3fff == 24
    kind, req, value, index, length, timeout, data = struct.unpack("=BBHHHI4xQ", arg)
    calls.append((hex(request), hex(kind), hex(req), hex(value), index, length, ctypes.string_at(data, length).hex()))
    if how in ("held", "garbled") and len(calls) > 1 and not (how == "garbled" and len(calls) % 3 == 0): raise OSError(71, "Protocol error")
    if kind == 0xC0: ctypes.memset(data, 0x1f, length)
    elif how == "leaves": shutil.rmtree(dev)
    elif how == "replaced": open(dev + "/devnum", "w").write("9")
    elif how == "error": shutil.rmtree(dev); raise OSError(71, "Protocol error")
t.fcntl.ioctl = ioctl
sys.argv = ["t", dev]
rc = t.main(); print("rc", rc); print("calls", calls)
P
bus() { rm -rf "$R"; mkdir -p "$R/dev/bus/usb/001" "$U"; : > "$R/dev/bus/usb/001/002"; }
radio() { mkdir -p "$U/1-1/1-1:1.0"; echo 0bda > "$U/1-1/idVendor"; echo "${1:-8179}" > "$U/1-1/idProduct"; echo 1 > "$U/1-1/busnum"; echo 2 > "$U/1-1/devnum"; echo 00 > "$U/1-1/bDeviceClass"; }
tool() { python3 "$W/tool.py" "$OV" "$R" "$1" > "$W/t" 2>&1; }
bus; radio; tool leaves
chk "reads REG_SYS_FUNC, then writes 0x03 to it, by the 64-bit usbfs request" "grep -qF \"calls [('0xc0185500', '0xc0', '0x5', '0x2', 0, 1, '00'), ('0xc0185500', '0x40', '0x5', '0x2', 0, 1, '03')]\" $W/t || { cat $W/t; false; }"
chk "the radio left: 0" "grep -q '^rc 0' $W/t && grep -q 'was 0x1f' $W/t"
bus; radio; tool stays; chk "it stayed: 1" "grep -q '^rc 1' $W/t && grep -q 'still on the bus' $W/t"
bus; radio; tool error; chk "gone before it answered: 0 all the same" "grep -q '^rc 0' $W/t && grep -q 'Protocol error' $W/t"
bus; radio; tool held; chk "told, then silent, its place still taken by a device in the port: 3" "grep -q '^rc 3' $W/t && grep -q 'answers no more' $W/t || { cat $W/t; false; }"
bus; radio; tool garbled; chk "it still answers now and then: 1, and it is told again" "grep -q '^rc 1' $W/t && [ \$(grep -o \"'0x40'\" $W/t | wc -l) -gt 1 ] || { cat $W/t; false; }"
bus; radio; tool replaced; chk "another device in its place at once: 0" "grep -q '^rc 0' $W/t"
bus; radio 0179; tool leaves; chk "the other board's ID too" "grep -q '^rc 0' $W/t"
bus; radio 8153; tool leaves; chk "any other device: nothing sent" "grep -q '^rc 2' $W/t && grep -q 'calls \[\]' $W/t"
bus; radio; mkdir "$U/1-1/1-1:1.0/driver"; tool leaves; chk "a driver has it: nothing sent" "grep -q '^rc 2' $W/t && grep -q 'calls \[\]' $W/t"
bus; tool leaves; chk "not there any more: 0" "grep -q '^rc 0' $W/t"

# 2. pockette-hotplug with a stand-in tool
for f in pockette-sound pockette-cards pockette-battery evtest i2cset; do printf '#!/bin/sh\nexit 0\n' > "$B/$f"; done
printf '#!/bin/sh\necho "$1" >> "%s/tool.calls"\n[ -e "%s/refuse" ] && exit 1\n[ -e "%s/held" ] && exit 3\nrm -rf "$1"; exit 0\n' "$W" "$W" "$W" > "$B/pockette-radio-detach"
chmod +x "$B"/*; export PATH="$B:$PATH" PK_POLL=0.3 PK_USBPOLL=5 PK_USBC_PAUSE=0.02 PK_USBC_TRIES=0 PK_USBC_AFTER=30 PK_USBC_RETRY=20 PK_USBC_BOOT=60 PK_TICK_CS=999999 PK_SAVE_CS=999999
fresh() { quit; bus; rm -f "$W/tool.calls" "$W/refuse" "$W/held"; mkdir -p "$R/run/pockette" "$R/boot/pockette" "$R/proc/asound" "$R/sys/class/power_supply" "$R/sys/block" "$DW/ff300000.usb"; : > "$DW/unbind"; : > "$DW/bind"; echo u-test > "$R/run/pockette/unit-id"; }
start() { ( while :; do python3 -c 'import time; print("%.2f 0" % (time.time() % 100000))' > "$R/proc/uptime.n" && mv "$R/proc/uptime.n" "$R/proc/uptime"; sleep 0.1; done ) 2>/dev/null & CP=$!; sleep 0.3
          $SH "$OV/usr/bin/pockette-hotplug" run > "$W/hp.log" 2>&1 & HP=$!; }
dbg() { ls "$R/run/pockette"; cat "$EV" "$W/hp.log" "$R/run/pockette/usbc.log" "$W/tool.calls" 2>/dev/null; }
stop() { quit; kill "$CP" 2>/dev/null; wait "$CP" 2>/dev/null; }
restarts() { grep -c 'plain restart\|OTG switch\|== retry' "$R/run/pockette/usbc.log" 2>/dev/null; }
headset() { mkdir -p "$U/1-1/1-1:1.0"; echo 3302 > "$U/1-1/idVendor"; echo 3bc2 > "$U/1-1/idProduct"; echo 00 > "$U/1-1/bDeviceClass"; echo Keys > "$U/1-1/product"; echo 03 > "$U/1-1/1-1:1.0/bInterfaceClass"; }
fresh; radio; start; sleep 2.5
chk "the radio at the start: told once, gone, nothing said, the port not restarted" "[ \$(wc -l < $W/tool.calls) = 1 ] && [ ! -e $U/1-1 ] && [ -e $R/run/pockette/radio-detached ] && ! grep -q 'Wi-Fi\|USB' $EV && [ ! -s $DW/bind ] || { cat $EV $W/hp.log $R/run/pockette/usbc.log; false; }"
headset; sleep 1.5
chk "a device plugged in then, at the radio's own place, is seen" "grep -q 'info.USB connected: Keys' $EV"
rm -rf "$U/1-1"; sleep 1.5
chk "and taken out: the empty port is left alone" "grep -q 'info.USB removed: Keys' $EV && [ ! -s $DW/bind ]"
stop
fresh; : > "$R/boot/pockette/keep-radio"; radio; start; sleep 1.5
chk "keep-radio on BOOT: not told" "[ ! -e $W/tool.calls ] && [ -e $U/1-1 ] && [ ! -e $R/run/pockette/radio-detached ]"
stop
fresh; : > "$W/refuse"; radio; start; sleep 1.5; rm -rf "$U/1-1"; sleep 2
chk "a radio that refuses: as before, its leaving restarts the port" "[ -s $W/tool.calls ] && grep -q 'info.Wi-Fi radio off' $EV && grep -q 'info.Starting the USB-C device' $EV"
stop
fresh; echo u-test > "$R/boot/pockette/wifi-radio"; start; sleep 3
chk "a unit with the radio, nothing on the bus since the start: the port is restarted" "grep -q 'nothing on the bus since the start' $R/run/pockette/usbc.log && grep -q ff300000.usb $DW/bind || { dbg; false; }"
mkdir -p "$DW/ff300000.usb"; radio; sleep 2; n=$(wc -l < "$R/run/pockette/usbc.log")
chk "the radio that comes is told, and the device can" "[ -e $R/run/pockette/radio-detached ] && [ ! -e $U/1-1/devnum ] || { dbg; false; }"
headset; sleep 1.5; rm -rf "$U/1-1"; : > "$DW/bind"; sleep 2.5
chk "once it came, no more restarts" "[ ! -s $DW/bind ] && [ ! -e $R/run/pockette/usbc-restarted ]"
stop
# a wake: the headset in the port since power on is lost, and the radio comes in its place but cannot leave it (the headset holds the lines)
fresh; : > "$W/held"; echo u-test > "$R/boot/pockette/wifi-radio"; headset; start; sleep 1.5; rm -rf "$U/1-1"; sleep 0.8; radio
( n=0; while [ $n -lt 100 ]; do [ -e "$R/run/pockette/radio-detached" ] && [ -s "$DW/bind" ] && { rm -rf "$U/1-1"; headset; break; }; sleep 0.05; n=$((n+1)); done ) & WP=$!
sleep 3; wait $WP
chk "after a wake: the radio told while a headset holds the port: restarted once, and the headset is back" "[ \$(wc -l < $W/tool.calls) = 1 ] && [ \$(grep -c 'old_scheme_first on\|OTG switch' $R/run/pockette/usbc.log) -ge 1 ] && grep -q 'info.USB connected: Keys' $EV || { dbg; false; }"
rm -rf "$U/1-1"; : > "$DW/bind"; sleep 2
chk "and an empty port is only an empty port from then on" "[ ! -s $DW/bind ] || { dbg; false; }"
stop
fresh; start; sleep 2.5; chk "a unit without the radio: an empty port is left alone" "[ ! -s $DW/bind ]"; stop

# with a switch for the port's 5 V: a device in the port from power on, which spoils the bus while it has power
POW=$R/sys/devices/platform/usb-c-power/state; export PK_USBC_CLEAR=60 PK_USBC_OFF=0.1 PK_USBC_CLEAR_NAP=0.1
power() { mkdir -p "${POW%/*}"; printf '%s' "${1:-enabled}" > "$POW"; : > "$W/power.log"; }
# the port's other side: with the 5 V off the radio comes (not if $1 is noradio); with it on again and the radio gone, the headset does
port() { ( while :; do v=$(cat "$POW" 2>/dev/null); [ "$v" = "$l" ] || { echo "$v" >> "$W/power.log"; l=$v; }
             if [ "$v" = disabled ]; then [ "$1" = noradio ] || [ -e "$R/run/pockette/radio-detached" ] || [ -e "$U/1-1" ] || radio
             elif [ -e "$R/run/pockette/radio-detached" ] && [ ! -e "$U/1-1" ]; then headset; fi; sleep 0.05; done ) 2>/dev/null & SP=$!; }
unport() { kill "$SP" 2>/dev/null; wait "$SP" 2>/dev/null; }
fresh; power; echo u-test > "$R/boot/pockette/wifi-radio"; port; start; sleep 4
chk "a device in the port since power on: its 5 V off, the radio told, 5 V on, and it comes" "grep -q 'info.USB connected: Keys' $EV && [ \$(wc -l < $W/tool.calls) = 1 ] && [ \"\$(cat $POW)\" = enabled ] && grep -q disabled $W/power.log || { dbg; false; }"
chk "nothing said about the radio, one restart in all" "! grep -q 'Wi-Fi' $EV && [ \$(grep -c 'controller bound\|did not bind' $R/run/pockette/usbc.log) = 1 ] || { dbg; false; }"
unport; stop
fresh; power; echo u-test > "$R/boot/pockette/wifi-radio"; port noradio; start; sleep 5
chk "no radio shows up: the 5 V is on again, and the port restarted as before" "[ \"\$(cat $POW)\" = enabled ] && grep -q 'did not show up' $R/run/pockette/usbc.log && grep -q '== retry' $R/run/pockette/usbc.log || { dbg; false; }"
unport; stop
fresh; power; echo u-test > "$R/boot/pockette/wifi-radio"; : > "$R/boot/pockette/keep-radio"; port; start; sleep 2.5
chk "keep-radio: the 5 V is never switched" "! grep -q disabled $W/power.log || { dbg; false; }"
unport; stop
fresh; power disabled; start; sleep 1; chk "5 V left off by something killed: on again at the start" "[ \"\$(cat $POW)\" = enabled ]"; stop
fresh; power; start; sleep 2.5; chk "a unit without the radio: the 5 V is left alone" "[ ! -e $R/run/pockette/usbc.log ] || ! grep -q '5 V' $R/run/pockette/usbc.log"; stop

# 3. the search (Tools > USB devices)
fresh; radio; printf '#!/bin/sh\nexit 0\n' > "$B/fakedmesg"; chmod +x "$B/fakedmesg"; echo "1.00 0" > "$R/proc/uptime"
PK_DMESG=$B/fakedmesg PK_NAP=0.05 $SH "$OV/usr/bin/pockette-usb-detect" --search --tries 0 --wait 1 --out "$W/out" > /dev/null
chk "the search tells a radio it finds, and its report says so" "[ -s $W/tool.calls ] && grep -q 'told to let go of the port (until a restart)' $W/out/usb-detect-1.txt"
fresh; power; echo u-test > "$R/boot/pockette/wifi-radio"; port; echo "1.00 0" > "$R/proc/uptime"
PK_DMESG=$B/fakedmesg PK_NAP=0.05 $SH "$OV/usr/bin/pockette-usb-detect" --search --tries 3 --wait 1 --out "$W/out2" > /dev/null
chk "the search clears the port on its first restart" "grep -q '^result: found after 1 restart' $W/out2/usb-detect-1.txt && [ \"\$(cat $POW)\" = enabled ] || { cat $W/out2/*; false; }"
unport
[ $fail = 0 ] && echo "ALL PASSED" || { echo "SOME FAILED"; exit 1; }
