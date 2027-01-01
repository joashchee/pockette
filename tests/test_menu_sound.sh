#!/bin/sh
# Tests pockette-sound, pockette-hotplug, the toast, pockette-menu, the sound check and pockette-report against a FAKE codec, jack, input devices
# and sysfs on a computer. The fake codec copies the one thing the real driver does that matters here: it switches the speaker's charge pump
# off (AHP_CP 0x09) when the route moves to the speaker and on (0x11) when it moves to the headphones.
# Says nothing about a real R36S (nothing here has run on a unit). usage: sh tests/test_menu_sound.sh [shell]   (default: sh; try dash and bash)
SH=${1:-sh}
HERE=$(cd "$(dirname "$0")" && pwd); OV="$HERE/../image/br2-external/board/r36s/overlay"
W=$(mktemp -d "${TMPDIR:-/tmp}/pk-menu.XXXXXX") || exit 1
cleanup() { pkill -f "$W/bin/" 2>/dev/null; pkill -f "tail -f -n 0 $W" 2>/dev/null; rm -rf "$W"; }
trap cleanup EXIT
fail=0; ok() { echo "ok   $1"; }; bad() { echo "FAIL $1"; fail=1; }
chk() { if eval "$2"; then ok "$1"; else bad "$1"; fi; }

R=$W/root; D=$W/codec; B=$W/bin; mkdir -p "$R/proc/asound/card0" "$R/proc/bus/input" "$R/sys/class/power_supply" "$R/run" "$R/boot" "$R/dev/input" "$D" "$B"
mkdir -p "$R/usr/bin"; for f in playfont hydrolik; do : > "$R/usr/bin/$f"; chmod +x "$R/usr/bin/$f"; done   # both in the image, so their items show
mkdir -p "$R/boot/pockette"; : > "$R/boot/pockette/developer"   # the development items in their places (docs/UI.md)
echo "0 [rk817_int]: rk817 - rockchip,rk817-codec" > "$R/proc/asound/cards"; echo "123.45 0" > "$R/proc/uptime"
cat > "$R/proc/bus/input/devices" <<'EOT'
I: Bus=0019 Vendor=0001 Product=0001 Version=0100
N: Name="gpio-keys-vol"
H: Handlers=kbd event0
B: EV=3

I: Bus=0019 Vendor=0000 Product=0000 Version=0000
N: Name="r36s_Gamepad"
H: Handlers=js0 event1
B: EV=20000b

I: Bus=0000 Vendor=0000 Product=0000 Version=0000
N: Name="rockchip,rk817-codec Headphones Jack"
H: Handlers=event2
B: PROP=0
B: EV=21
B: SW=4
EOT
echo SPK_DEFAULTS > /dev/null
echo off > "$D/jack"; echo 0 > "$D/jack_in"; echo HP > "$D/mux"; echo 125 > "$D/vol"; echo 0x09 > "$D/reg3f"; echo 60 > "$D/usbvol"
mkdir -p "$R/sys/class/power_supply/battery"; echo Battery > "$R/sys/class/power_supply/battery/type"; echo 83 > "$R/sys/class/power_supply/battery/capacity"; echo Discharging > "$R/sys/class/power_supply/battery/status"
: > "$D/ev.event0"; : > "$D/ev.event1"; : > "$D/ev.event2"

cat > "$B/amixer" <<'EOT'
#!/bin/sh
D=$FAKE
C=0
while [ "${1#-}" != "$1" ]; do if [ "$1" = -c ]; then C=$2; shift; fi; shift; done
if [ "$C" = 1 ]; then   # the fake USB card: a playback volume 0..200 (set in percent), unless usb_novol
  case $1 in
    controls) echo "numid=2,iface=MIXER,name='PCM Playback Switch'"; [ -e $D/usb_novol ] || echo "numid=3,iface=MIXER,name='PCM Playback Volume'" ;;
    cget) echo "numid=3,iface=MIXER,name='PCM Playback Volume'"; echo "  ; type=INTEGER,access=rw---R--,values=2,min=0,max=200,step=0"; echo "  : values=$(cat $D/usbvol),$(cat $D/usbvol)" ;;
    cset) p=${3%\%}; echo $((p * 2)) > $D/usbvol ;;
  esac
  exit 0
fi
case $1 in
  scontrols) echo "Simple mixer control 'Master',0" ;;
  cget) case $2 in
    *"Headphones Jack"*) echo "numid=9,iface=CARD,name='Headphones Jack'"; echo "  ; type=BOOLEAN,access=r-------,values=1"; echo "  : values=$(cat $D/jack)" ;;
    *"Playback Mux"*) echo "numid=5,iface=MIXER,name='Playback Mux'"; echo "  ; type=ENUMERATED,access=rw---R--,values=1,items=2"; echo "  ; Item #0 'HP'"; echo "  ; Item #1 'SPK'"
                      m=$(cat $D/mux); [ "$m" = HP ] && i=0 || i=1; echo "  : values=$i" ;;
    *"Master Playback Volume"*) echo "numid=6,iface=MIXER,name='Master Playback Volume'"; echo "  ; type=INTEGER,access=rw---R--,values=2,min=0,max=255,step=0"; echo "  : values=$(cat $D/vol),$(cat $D/vol)" ;;
    *) exit 1 ;; esac ;;
  cset) case $2 in
    *"Playback Mux"*) [ -e $D/stuck ] && exit 0
                      echo "$3" > $D/mux
                      if [ "$3" = SPK ]; then echo 0x09 > $D/reg3f; else echo 0x11 > $D/reg3f; fi ;;   # the driver clears the pump on the speaker route
    *"Master Playback Volume"*) echo "${3%%,*}" > $D/vol ;; esac ;;
esac
exit 0
EOT
cat > "$B/i2cget" <<'EOT'
#!/bin/sh
for a; do last=$a; done
[ -f "$FAKE/reg${last#0x}" ] && cat "$FAKE/reg${last#0x}" || echo 0x00
EOT
cat > "$B/i2cset" <<'EOT'
#!/bin/sh
for a; do l1=$l2; l2=$a; done; echo "$l2" > "$FAKE/reg${l1#0x}"
EOT
cat > "$B/evtest" <<'EOT'
#!/bin/sh
if [ "$1" = --query ]; then n=${2##*/}; [ "$(cat $FAKE/jack_in)" = 1 ] && exit 10; exit 0; fi
n=${1##*/}
echo "Input device name: fake"; echo "    Event code 2 (SW_HEADPHONE_INSERT) state 0"
exec tail -f -n 0 "$FAKE/ev.$n"
EOT
export SC_RATES=none   # the sound check's rate step has its own test (test_sound_rate.sh)
cat > "$B/aplay" <<'EOT'
#!/bin/sh
# counts the plays; a play can switch the jack or move the volume, as a person's hands would while it plays
c=$(cat $FAKE/plays 2>/dev/null || echo 0); c=$((c+1)); echo $c > $FAKE/plays; echo "$*" >> $FAKE/aplay.log
[ -e $FAKE/hook.$c ] && sh $FAKE/hook.$c
exit 0
EOT
printf '#!/bin/sh\nexit 0\n' > "$B/pockette-cue"
chmod +x "$B"/*
for f in pockette-sound pockette-hotplug pockette-menu pockette-sound-check pockette-report; do cp "$OV/usr/bin/$f" "$B/$f"; chmod +x "$B/$f"; done
printf '#!/bin/sh\necho "$*" >> "%s/i2cset.calls"\n' "$W" > "$W/i2cset-otg"; chmod +x "$W/i2cset-otg"   # the USB-C restart's OTG switch (usbc.sh)
export POCKETTE_ROUTE=jack POCKETTE_VOLUME=170 FAKE=$D PATH="$B:$PATH" PK_ROOT=$R PK_LIB="$OV/usr/lib/pockette" PK_NAP=0 PK_SETTLE=0.01 PK_WAIT=1 PK_CUES="$W/cues" PK_BOUNCE=0.05 PK_POLL=1 PK_USBPOLL=0.3 PK_USBC_TRIES=0 PK_USBC_PAUSE=0 PK_USBC_AFTER=0 PK_I2CSET=$W/i2cset-otg
python3 "$OV/../gen-cues.py" "$W/cues" >/dev/null 2>&1

# ---------------------------------------------------------------- pockette-sound
echo "# pockette-sound"
$SH "$B/pockette-sound" apply > "$W/o.txt" 2>&1; rc=$?
chk "apply on the speaker: exit 0" "[ $rc -eq 0 ]"
chk "apply: mux SPK" "[ \"\$(cat $D/mux)\" = SPK ]"
chk "apply: the driver cleared the pump and apply took it back (0x09 -> 0x11)" "[ \"\$(cat $D/reg3f)\" = 0x11 ] && grep -q '0x09 -> 0x11' $W/o.txt"
chk "apply: the default volume 170" "[ \"\$(cat $D/vol)\" = 170 ]"
chk "apply: state file says ok=1 route=SPK" "grep -q '^ok=1' $R/run/pockette/sound-state && grep -q '^route=SPK' $R/run/pockette/sound-state"
echo on > "$D/jack"; echo 1 > "$D/jack_in"
$SH "$B/pockette-sound" apply > "$W/o.txt" 2>&1; rc=$?
chk "apply with headphones in: HP and exit 0" "[ $rc -eq 0 ] && [ \"\$(cat $D/mux)\" = HP ]"
echo off > "$D/jack"; echo 0 > "$D/jack_in"
$SH "$B/pockette-sound" apply >/dev/null 2>&1
chk "HP back to SPK: the pump is on again (the toggle bug)" "[ \"\$(cat $D/reg3f)\" = 0x11 ] && [ \"\$(cat $D/mux)\" = SPK ]"
touch "$D/stuck"; echo on > "$D/jack"
$SH "$B/pockette-sound" apply > "$W/o.txt" 2>&1; rc=$?
chk "a route that does not stick: exit 1 and says so" "[ $rc -eq 1 ] && grep -q 'DID NOT STICK' $W/o.txt && grep -q '^ok=0' $R/run/pockette/sound-state"
rm -f "$D/stuck"; echo off > "$D/jack"; $SH "$B/pockette-sound" apply >/dev/null 2>&1
echo 170 > "$D/vol"
p=$($SH "$B/pockette-sound" volume up); chk "volume up: 180 is 94 percent of the 190 cap" "[ '$p' = 94 ] && [ \"\$(cat $D/vol)\" = 180 ]"
for i in 1 2 3; do p=$($SH "$B/pockette-sound" volume up); done
chk "volume stops at the cap of 190 (100 percent)" "[ '$p' = 100 ] && [ \"\$(cat $D/vol)\" = 190 ]"
echo 5 > "$D/vol"; p=$($SH "$B/pockette-sound" volume down); chk "volume floors at 0" "[ '$p' = 0 ] && [ \"\$(cat $D/vol)\" = 0 ]"
echo 120 > "$D/vol"; $SH "$B/pockette-sound" volume save; chk "volume saved on the boot drive" "[ \"\$(cat $R/boot/pockette-volume)\" = 120 ]"
$SH "$B/pockette-sound" apply >/dev/null 2>&1; chk "the saved volume comes back at boot" "[ \"\$(cat $D/vol)\" = 120 ]"
rm -f "$R/boot/pockette-volume"
echo on > "$D/jack"; echo 0 > "$D/jack_in"; $SH "$B/pockette-sound" status > "$W/s.txt" 2>&1
chk "status: names a jack whose two readings disagree" "grep -q 'jack DISAGREE' $W/s.txt"
chk "status: jack device and key device found" "grep -q 'device event2' $W/s.txt && grep -q 'volume keys: event0' $W/s.txt"
chk "status: the pump register and the route" "grep -q 'pump AHP_CP 0x3f' $W/s.txt && grep -q '^route: ' $W/s.txt"
echo off > "$D/jack"; echo 0 > "$D/jack_in"; $SH "$B/pockette-sound" apply >/dev/null 2>&1

# ---------------------------------------------------------------- cues
echo "# the default policy: HP always"
( unset POCKETTE_ROUTE; echo off > "$D/jack"; echo 0x09 > "$D/reg3f"; echo SPK > "$D/mux"; $SH "$B/pockette-sound" apply > "$W/o.txt" 2>&1; rc=$?
  [ $rc -eq 0 ] && [ "$(cat $D/mux)" = HP ] && grep -q '^route=HP' $R/run/pockette/sound-state && ! grep -q 'pump 0x09 ->' "$W/o.txt" ) && ok "default: HP even with nothing in the jack, no pump write" || bad "default policy"
( unset POCKETTE_ROUTE; echo SPK > "$R/boot/pockette-route"; $SH "$B/pockette-sound" apply >/dev/null 2>&1; [ "$(cat $D/mux)" = SPK ] ) && ok "boot-drive file pockette-route picks SPK" || bad "pockette-route file"
rm -f "$R/boot/pockette-route"; echo off > "$D/jack"; $SH "$B/pockette-sound" apply >/dev/null 2>&1
echo "# cues"
python3 - "$W/cues" <<'EOT' && ok "tone files: left only, right only, both, soft" || bad "tone files"
import sys, wave, struct
d = sys.argv[1]
def read(n):
    w = wave.open(d + "/" + n + ".wav"); assert w.getnchannels() == 2
    f = struct.unpack("<%dh" % (w.getnframes() * 2), w.readframes(w.getnframes())); return f[0::2], f[1::2]
l, r = read("tone-left"); assert max(map(abs, l)) > 1000 and max(map(abs, r)) == 0
l, r = read("tone-right"); assert max(map(abs, r)) > 1000 and max(map(abs, l)) == 0
l, r = read("tone-both"); assert max(map(abs, l)) == max(map(abs, r)) > 1000 and max(map(abs, l)) < 0.4 * 32767
EOT

# ---------------------------------------------------------------- the hotplug daemon
echo "# pockette-hotplug"
mkdir -p "$R/sys/class/power_supply/dc"; echo Mains > "$R/sys/class/power_supply/dc/type"; echo 0 > "$R/sys/class/power_supply/dc/online"
echo 30 > "$R/sys/class/power_supply/battery/capacity"
rm -f "$R/run/pockette/events"
$SH "$B/pockette-hotplug" run > "$W/hp.log" 2>&1 &
HP=$!
sleep 2
EVF=$R/run/pockette/events
evline() { echo "Event: time 1.5, type $2 ($3), code $4 ($5), value $6" >> "$D/ev.$1"; }
echo on > "$D/jack"; echo 1 > "$D/jack_in"; evline event2 5 EV_SW 2 SW_HEADPHONE_INSERT 1
sleep 2
chk "jack in: toast event" "grep -q 'info.Headphones connected' $EVF"
chk "jack in: the route followed (HP)" "[ \"\$(cat $D/mux)\" = HP ]"
echo off > "$D/jack"; echo 0 > "$D/jack_in"; evline event2 5 EV_SW 2 SW_HEADPHONE_INSERT 0
sleep 2
chk "jack out: toast event" "grep -q 'info.Headphones removed' $EVF"
chk "jack out: the speaker route AND its charge pump are back" "[ \"\$(cat $D/mux)\" = SPK ] && [ \"\$(cat $D/reg3f)\" = 0x11 ]"
n1=$(grep -c Headphones "$EVF"); evline event2 5 EV_SW 2 SW_HEADPHONE_INSERT 0; sleep 1
chk "an event that changes nothing says nothing" "[ \"\$(grep -c Headphones $EVF)\" = $n1 ]"
echo on > "$D/jack"; echo 0 > "$D/jack_in"; evline event2 5 EV_SW 2 SW_HEADPHONE_INSERT 1; sleep 2
chk "the card and the input disagree: an error event names it" "grep -q 'error.Headphone detect disagrees' $EVF"
echo off > "$D/jack"; evline event2 5 EV_SW 2 SW_HEADPHONE_INSERT 0; sleep 2
touch "$D/stuck"; echo on > "$D/jack"; echo 1 > "$D/jack_in"; evline event2 5 EV_SW 2 SW_HEADPHONE_INSERT 1; sleep 2
chk "a route that does not stick is an error event" "grep -q 'error.Sound route did not stick' $EVF"
rm -f "$D/stuck"; echo off > "$D/jack"; echo 0 > "$D/jack_in"; evline event2 5 EV_SW 2 SW_HEADPHONE_INSERT 0; sleep 2
echo 170 > "$D/vol"; : > "$R/boot/x"
evline event0 1 EV_KEY 115 KEY_VOLUMEUP 1; evline event0 1 EV_KEY 115 KEY_VOLUMEUP 2; evline event0 1 EV_KEY 115 KEY_VOLUMEUP 0; evline event0 1 EV_KEY 114 KEY_VOLUMEDOWN 1
sleep 2.5
chk "volume keys: the level moved (170 +10 +10 -10 = 180)" "[ \"\$(cat $D/vol)\" = 180 ]"
chk "volume keys: ONE toast for the burst, with the final level" "[ \"\$(grep -c 'Volume ' $EVF)\" = 1 ] && grep -q 'info.Volume 94%' $EVF"
chk "volume saved when the keys rest" "[ \"\$(cat $R/boot/pockette-volume)\" = 180 ]"
echo 1 > "$R/sys/class/power_supply/dc/online"; sleep 4
chk "DC power connected" "grep -q 'info.DC power connected' $EVF"
echo 12 > "$R/sys/class/power_supply/battery/capacity"; sleep 3
chk "battery low is told once" "[ \"\$(grep -c 'Battery low' $EVF)\" = 1 ]"
echo 4 > "$R/sys/class/power_supply/battery/capacity"; sleep 3
chk "battery critical is an error event" "grep -q 'error.Battery critically low' $EVF"
chk "the events file has tab-separated rising numbers" "awk -F'\t' 'NF==3 && \$1+0 >= p {p=\$1+0; next} {exit 1}' $EVF"
echo "# other USB devices"
U=$R/sys/bus/usb/devices; mkdir -p "$U/1-1/1-1:1.0" "$U/1-2/1-2:1.0" "$U/1-3"
echo 046d > "$U/1-1/idVendor"; echo 00 > "$U/1-1/bDeviceClass"; echo "USB Keyboard" > "$U/1-1/product"; echo 03 > "$U/1-1/1-1:1.0/bInterfaceClass"
echo 0d8c > "$U/1-2/idVendor"; echo 00 > "$U/1-2/bDeviceClass"; echo "Headset" > "$U/1-2/product"; echo 01 > "$U/1-2/1-2:1.0/bInterfaceClass"
echo 1d6b > "$U/1-3/idVendor"; echo 09 > "$U/1-3/bDeviceClass"; echo "Hub" > "$U/1-3/product"
sleep 5
chk "a keyboard plugged in is named" "grep -q 'info.USB connected: USB Keyboard' $EVF"
chk "a hub and a sound card are left to themselves" "! grep -q 'USB connected: Hub' $EVF && ! grep -q 'USB connected: Headset' $EVF"
rm -rf "$U/1-1" "$U/1-2" "$U/1-3"; sleep 5
chk "and told when it goes" "grep -q 'info.USB removed: USB Keyboard' $EVF && [ \"\$(grep -c 'USB removed' $EVF)\" = 1 ]"
# the built-in Wi-Fi radio leaving the bus (a USB-C device took it) and coming back: told in words a person knows
DW=$R/sys/bus/platform/drivers/dwc2; mkdir -p "$DW/ff300000.usb"; : > "$DW/unbind"; : > "$DW/bind"
mkdir -p "$R/sys/module/usbcore/parameters"; echo N > "$R/sys/module/usbcore/parameters/old_scheme_first"
mkdir -p "$U/1-4/1-4:1.0"; echo 0bda > "$U/1-4/idVendor"; echo 8179 > "$U/1-4/idProduct"; echo 00 > "$U/1-4/bDeviceClass"; echo "802.11n WLAN NIC" > "$U/1-4/product"; echo ff > "$U/1-4/1-4:1.0/bInterfaceClass"; sleep 5
rm -rf "$U/1-4"; sleep 5
chk "the Wi-Fi radio: back and off, by name, never its chip's name" "grep -q 'info.Wi-Fi radio back' $EVF && grep -q 'info.Wi-Fi radio off: a USB-C device has the USB bus' $EVF && ! grep -q 'WLAN NIC' $EVF"
chk "the radio gone and nothing in its place: the USB port restarts once, plain first (usbc.sh)" "grep -q 'info.Starting the USB-C device' $EVF && ! grep -qs '0xb4 0x44' $W/i2cset.calls && [ \"\$(cat $R/sys/module/usbcore/parameters/old_scheme_first)\" = 0 ] && grep -q ff300000.usb $DW/bind && [ \$(grep -c 'Starting the USB-C device' $EVF) = 1 ]"
echo "# USB headphones, plugged and unplugged while pockette-hotplug runs"
rm -f "$D/usb_novol"; rm -rf "$R/proc/asound/card1"; sleep 1
mkdir -p "$R/proc/asound/card1/pcm0p"; echo "0d8c:0014" > "$R/proc/asound/card1/usbid"; echo Headset > "$R/proc/asound/card1/id"; sleep 2
chk "hotplug: plugging in is a toast and the route follows" "grep -q 'info.USB audio connected (Headset)' $EVF && grep -q pockette_usb $R/run/pockette/asound-out.conf"
touch "$D/usb_novol"; echo 170 > "$D/vol"
evline event0 1 EV_KEY 115 KEY_VOLUMEUP 1; for _i in 1 2 3 4 5 6 7 8 9 10 11 12; do grep -q "no volume control" "$EVF" && break; sleep 1; done
chk "hotplug: a volume key on a USB card with no volume control says so" "grep -q 'info.These USB headphones have no volume control' $EVF && [ \"\$(cat $D/vol)\" = 170 ]"
rm -f "$D/usb_novol"
rm -rf "$R/proc/asound/card1"; sleep 2
chk "hotplug: unplugging is a toast and the route goes back" "grep -q 'info.USB audio removed' $EVF && grep -q pockette_mono $R/run/pockette/asound-out.conf"
n=$(grep -c 'USB audio' "$EVF"); sleep 1.5
chk "hotplug: nothing changing says nothing" "[ \"\$(grep -c 'USB audio' $EVF)\" = $n ]"
mkdir -p "$R/proc/asound/card1/pcm0p"; echo "0d8c:0014" > "$R/proc/asound/card1/usbid"; echo Headset > "$R/proc/asound/card1/id"; rm -rf "$R/proc/asound/card1"; sleep 1.5
chk "hotplug: a card that comes and goes within a look is not announced twice" "[ \"\$(grep -c 'USB audio' $EVF)\" -le $((n + 2)) ]"
$SH "$B/pockette-hotplug" status 2>/dev/null | grep -q '^usb audio: none' && ok "hotplug status names the USB state" || bad "hotplug status usb line"
rm -rf "$R/proc/asound/card1"
chk "hotplug status runs" "$SH $B/pockette-hotplug status | grep -q '^jack: card'"
kill $HP 2>/dev/null; pkill -f "$W/bin/" 2>/dev/null; pkill -f "tail -f -n 0 $W" 2>/dev/null; sleep 0.3

# ---------------------------------------------------------------- the toast
echo "# toast (feature parity with r3i6nos_toast)"
cat > "$W/toast_test.sh" <<'EOT'
PK_KEYFILE=/dev/null; . "$PK_LIB/common.sh"; . "$PK_LIB/ui.sh"
EV=$RUN/events; : > "$EV"; FAKE_NOW=1000
ev() { printf '%s\t%s\t%s\n' "$1" "$2" "$3" >> "$EV"; }
ev 1 info "old history"
toast_init; toast_poll
[ "$T_SHOW" = 0 ] || { echo "history was shown"; exit 1; }
ev 10 info "Headphones connected"; toast_poll
[ "$T_SHOW" = 1 ] && [ "$T_ERR" = 0 ] && [ "$T_TEXT" = "Headphones connected" ] || { echo "no flash"; exit 1; }
FAKE_NOW=1299; toast_poll; [ "$T_SHOW" = 1 ] || { echo "gone early"; exit 1; }
FAKE_NOW=1300; toast_poll; [ "$T_SHOW" = 0 ] || { echo "stayed past 3 s"; exit 1; }
ev 11 info "one"; ev 12 info "two"; toast_poll
[ "$T_TEXT" = one ] || { echo "queue order: $T_TEXT"; exit 1; }
FAKE_NOW=1600; toast_poll; [ "$T_TEXT" = two ] || { echo "second change: $T_TEXT"; exit 1; }
ev 13 error "Route did not stick"; toast_poll
[ "$T_ERR" = 1 ] && [ "$T_TEXT" = "Route did not stick" ] || { echo "an error does not wait for a flash to end"; exit 1; }
FAKE_NOW=9000; toast_poll; [ "$T_SHOW" = 1 ] || { echo "an error timed out"; exit 1; }
toast_key || { echo "the key did not clear the error"; exit 1; }
[ "$T_SHOW" = 0 ] || { echo "still shown"; exit 1; }
toast_key && { echo "a key was used up with no error shown"; exit 1; }
ev 14 info "Volume 90%"; toast_poll; [ "$VOLP" = 90 ] || { echo "VOLP $VOLP"; exit 1; }
toast_key && { echo "a change toast consumed a key"; exit 1; }
for i in 20 21 22 23 24 25 26 27 28 29 30 31; do ev $i info "c$i"; done; FAKE_NOW=20000; toast_poll
[ "$QIN" -le 8 ] || { echo "queue over 8: $QIN"; exit 1; }
echo fine
EOT
rm -f "$R/run/pockette/events"; r=$($SH "$W/toast_test.sh" 2>&1); [ "$r" = fine ] && ok "toast: history, 3 s, queue, errors stay, key used up, volume level, queue cap" || bad "toast: $r"
r=$(PK_KEYFILE=/dev/null $SH -c '. "$PK_LIB/common.sh"; . "$PK_LIB/ui.sh"; T_SHOW=1; T_ERR=1; T_TEXT="Headphone detect disagrees"; toast_draw' | od -c | tr -d ' \n'); 
case $r in *"[97;41m"*) ok "toast: an error is drawn white on red";; *) bad "toast colours";; esac
r=$(PK_KEYFILE=/dev/null $SH -c '. "$PK_LIB/common.sh"; . "$PK_LIB/ui.sh"; T_SHOW=1; T_ERR=0; T_TEXT="Headphones connected"; toast_draw' | cat -v)
case $r in *"[30;102m"*"Headphones connected"*) ok "toast: a change is drawn black on light green";; *) bad "toast change colours: $r";; esac

# ---------------------------------------------------------------- the menu and the sound check
echo "# menu"
printf 'down
down
down
down
down
a
down
down
down
down
down
down
down
down
a
down
b
b
eof
' > "$W/keys1"
echo off > "$D/jack"; echo 0 > "$D/jack_in"
PK_KEYFILE="$W/keys1" $SH "$B/pockette-menu" > "$W/menu.out" 2>&1 < /dev/null; rc=$?
chk "menu: runs and leaves at the end of the keys" "[ $rc -eq 0 ]"
chk "menu: lists its groups and items" "grep -q 'Games' $W/menu.out && grep -q 'Sound check' $W/menu.out && grep -q 'Power off' $W/menu.out"
chk "menu: Sound status shows the route and the pump" "grep -q 'pump AHP_CP' $W/menu.out"
chk "menu: the bar says the output" "grep -q 'out: ' $W/menu.out"
printf 'down
down
down
down
down
down
a
down
a
b
b
eof
' > "$W/keys2"
PK_KEYFILE="$W/keys2" $SH "$B/pockette-menu" > "$W/menu2.out" 2>&1 < /dev/null
chk "menu: Device report is shown (first page)" "grep -q '== system ==' $W/menu2.out && grep -q 'pockette device report' $W/menu2.out"
# the pad test (docs/PONG.md): a stand-in pockette-pong writes a result to --out and prints its path, as the real one does
cat > "$B/pockette-pong" <<'EOT'
#!/bin/sh
[ "$1" = --out ] && d=$2 && printf '# pockette pong 1\nINFO fb: fake\n\n== summary ==\nINFO controls pressed: 3 of 19: A x1\nend\n' > "$d/pong-1.txt" && echo "$d/pong-1.txt"
EOT
chmod +x "$B/pockette-pong"
printf 'down
down
down
down
down
down
a
down
a
a
b
b
eof
' > "$W/keys3"
PK_KEYFILE="$W/keys3" $SH "$B/pockette-menu" > "$W/menu3.out" 2>&1 < /dev/null
chk "menu: Pad test runs pockette-pong and shows its summary" "grep -q 'Pad test (Pong)' $W/menu3.out && grep -q 'controls pressed: 3 of 19' $W/menu3.out && grep -q 'Saved: .*pockette-units/' $W/menu3.out"
printf 'down
down
down
down
down
down
a
down
a
b
b
eof
' > "$W/keys4"
rm -f "$R"/boot/pockette-units/*/pong-1.txt
PK_KEYFILE="$W/keys4" $SH "$B/pockette-menu" > "$W/menu4.out" 2>&1 < /dev/null
chk "menu: Pad test, B goes back without starting the game" "grep -q 'A = start' $W/menu4.out && ! ls $R/boot/pockette-units/*/pong-1.txt >/dev/null 2>&1"
rm -f "$B/pockette-pong"
# NTT-Files, DOS and Settings > Data card (docs/NTTFILES.md, DATA-CARD.md): without their programs each says so and the menu goes on
printf 'down\na\na\ndown\ndown\na\na\ndown\ndown\ndown\na\na\ndown\ndown\ndown\ndown\ndown\ndown\ndown\ndown\na\ndown\na\na\na\nb\nb\nb\neof\n' > "$W/keys5"
PK_KEYFILE="$W/keys5" $SH "$B/pockette-menu" > "$W/menu5.out" 2>&1 < /dev/null
chk "menu: NTT-Files and DOS are top items, and say when the image lacks them" "grep -q 'NTT-Files: not in this image' $W/menu5.out && grep -q 'DOS: not in this image' $W/menu5.out"
chk "menu: PlayFont is a top item where it is, and says when its starter is missing" "grep -q 'PlayFont: not in this image' $W/menu5.out"
mv "$R/usr/bin/playfont" "$R/usr/bin/hydrolik" "$W/"; printf 'eof\n' > "$W/keys5b"
PK_KEYFILE="$W/keys5b" $SH "$B/pockette-menu" > "$W/menu5b.out" 2>&1 < /dev/null; mv "$W/playfont" "$W/hydrolik" "$R/usr/bin/"
chk "menu: no item for PlayFont or Hydrolik where they are not (a release's image)" "grep -q 'NTT-Files' $W/menu5b.out && grep -q 'PlayFont' $W/menu5.out && ! grep -q 'PlayFont\|Hydrolik' $W/menu5b.out"
chk "menu: Settings > Data card > status" "grep -q 'Eject data card' $W/menu5.out && grep -q 'The cards have not been looked at' $W/menu5.out"
# first boot (docs/BOOT-CARD.md): a nearly empty EASYROMS is grown by itself, once; one with files on it is not
printf '#!/bin/sh\necho reboot >> "%s/reboot.calls"\n' "$W" > "$B/reboot"; chmod +x "$B/reboot"
printf '#!/bin/sh\necho poweroff >> "%s/poweroff.calls"\n' "$W" > "$B/poweroff"; chmod +x "$B/poweroff"
fake_card() { printf '#!/bin/sh\n[ "$1" = plan ] && { echo CAN=yes; echo NOW_MB=5120; echo NEW_MB=110592; echo USED_MB=%s; exit 0; }\necho "$*" >> "%s/grow.calls"\n' "$1" "$W" > "$B/pockette-bootcard"; chmod +x "$B/pockette-bootcard"; }
# On a console "stty size" answers: the menu's arguments must survive it (on the unit, --prepare ran the whole text menu)
printf '#!/bin/sh\necho "30 80"\n' > "$B/stty"; chmod +x "$B/stty"; printf 'eof\n' > "$W/keys8"
PK_KEYFILE="$W/keys8" $SH "$B/pockette-menu" --prepare > "$W/menu8.out" 2>&1 < /dev/null
chk "--prepare returns without drawing the menu, with a console's size known" '! grep -q "Checks and reports" "$W/menu8.out"'
rm -f "$B/stty"
boot_menu() { printf 'eof\n' > "$W/keys7"; PK_KEYFILE="$W/keys7" $SH "$B/pockette-menu" > "$W/menu7.out" 2>&1 < /dev/null; }
rm -f "$R/boot/pockette/grow-first-boot-done" "$W/grow.calls"
fake_card 3; boot_menu
chk "first boot: an empty EASYROMS is grown without asking, then a power off (a warm restart hangs)" "grep -q 'grow --yes' $W/grow.calls && [ -s $W/poweroff.calls ] && [ ! -s $W/reboot.calls ] && grep -q 'MAKING ROOM FOR YOUR GAMES' $W/menu7.out && grep -q 'TURN IT ON WITH THE POWER BUTTON' $W/menu7.out && grep -q 'F I R S T   S T A R T' $W/menu7.out"
rm -f "$W/grow.calls"; boot_menu
chk "the next boot does not grow again" "[ ! -e $W/grow.calls ]"
rm -f "$R/boot/pockette/grow-first-boot-done"; fake_card 900; boot_menu
chk "first boot with files on EASYROMS: left alone" "[ ! -e $W/grow.calls ]"
rm -f "$R/boot/pockette/grow-first-boot-done"; fake_card ''; boot_menu
chk "first boot with EASYROMS not open: left alone" "[ ! -e $W/grow.calls ]"
rm -f "$W/reboot.calls" "$B/reboot" "$W/poweroff.calls" "$B/poweroff"
# Settings > Boot card (docs/BOOT-CARD.md): asks first, and B leaves the card alone
printf '#!/bin/sh\n[ "$1" = plan ] && { echo CAN=yes; echo NOW_MB=5120; echo NEW_MB=110592; echo USED_MB=900; exit 0; }\necho "$*" >> "%s/grow.calls"\n' "$W" > "$B/pockette-bootcard"; chmod +x "$B/pockette-bootcard"
printf 'up\nup\nup\na\nup\na\na\nb\nb\nb\neof\n' > "$W/keys6"
PK_KEYFILE="$W/keys6" $SH "$B/pockette-menu" > "$W/menu6.out" 2>&1 < /dev/null
chk "menu: Settings > Boot card says the sizes, and B grows nothing" "grep -q 'After: 108 GB' $W/menu6.out && [ ! -e $W/grow.calls ]"
rm -f "$B/pockette-bootcard"
chk "menu: the report was saved on the boot drive, with PASS lines for the sound" "grep -q 'PASS route follows the jack' $R/boot/pockette-units/*/device-report-1.txt"

echo "# sound check"
rm -f "$D/plays" "$R/boot/pockette-volume"; echo off > "$D/jack"; echo 0 > "$D/jack_in"; echo 170 > "$D/vol"; $SH "$B/pockette-sound" apply >/dev/null 2>&1
# "!cmd" lines in the key file change the fake world between presses: the volume key, the jack plugged in, then out
{ printf 'a\na\na\n'; printf '!echo 190 > %s/vol\nx\n' "$D"; printf '!echo on > %s/jack; echo 1 > %s/jack_in\nx\n' "$D" "$D"
  printf 'a\na\na\nb\n'; printf '!echo off > %s/jack; echo 0 > %s/jack_in\nx\n' "$D" "$D"; printf 'a\neof\n'; } > "$W/keys3"
PK_KEYFILE="$W/keys3" $SH "$B/pockette-sound-check" > "$W/sc.out" 2>&1 < /dev/null
SC=$(ls $R/boot/pockette-units/*/sound-check-*.txt 2>/dev/null | head -n 1)
[ -n "$PK_SHOW" ] && cat "$SC"
chk "sound check: wrote a report and ended it with 'end'" "[ -n '$SC' ] && [ \"\$(tail -n 1 $SC)\" = end ]"
chk "sound check: speaker route PASS and charge pump PASS at start" "grep -q 'PASS route at start' $SC && grep -q 'PASS charge pump at start' $SC"
chk "sound check: left and both heard, the right tone recorded as INFO (left-only speaker)" "[ \"\$(grep -cE 'PASS heard speaker (left|both):' $SC)\" = 2 ] && grep -q 'INFO speaker right' $SC && ! grep -q 'FAIL heard speaker right' $SC"
chk "sound check: the volume keys step is seen" "grep -q 'PASS volume keys: Master 170 -> 190' $SC"
chk "sound check: no daemon, so the route after plugging FAILS and says so" "grep -q 'FAIL route after in by the daemon' $SC && grep -q 'FAIL hotplug daemon' $SC"
chk "sound check: a hand-run apply is tried and is the clue" "grep -q 'PASS route after in and a hand-run apply' $SC && grep -q 'INFO clue' $SC"
chk "sound check: the missing toast is a FAIL" "grep -q 'FAIL toast in' $SC"
chk "sound check: the speaker after the toggle gets its pump checked" "grep -q 'charge pump after out' $SC"
chk "sound check: registers recorded at each step" "[ \"\$(grep -c 'INFO registers' $SC)\" -ge 4 ]"
chk "sound check: pop answered B is a PASS" "grep -q 'PASS pop on plug in' $SC"
chk "sound check: the tones were played in the right order" "[ \"\$(sed -n 1p $D/aplay.log | grep -c left)\" = 1 ]"
echo "# sound check with a jack whose detect never fires"
rm -f "$R/boot/pockette-volume"; echo off > "$D/jack"; echo 0 > "$D/jack_in"; echo 120 > "$D/vol"; rm -f "$R"/boot/pockette-units/*/sound-check-*.txt
{ printf 'a\na\na\n'; printf '!echo 160 > %s/vol\nx\n' "$D"; printf 'a\na\na\na\nb\n'; printf 'a\na\neof\n'; } > "$W/keysm"
PK_KEYFILE="$W/keysm" $SH "$B/pockette-sound-check" > "$W/scm.out" 2>&1 < /dev/null
SM=$(ls $R/boot/pockette-units/*/sound-check-*.txt | head -n 1)
chk "manual check: raises a low volume for the check and says so" "grep -q 'INFO volume: raised from 120 to 150' $SM"
chk "manual check: the volume is put back" "[ \"\$(cat $D/vol)\" = 120 ]"
chk "manual check: A with no detect is a FAIL that names the pin, and the steps go on" "grep -q 'FAIL jack detect in' $SM && grep -q 'PASS heard headphones left' $SM && grep -q 'PASS speaker silent with headphones' $SM"
chk "manual check: the unplug step runs after a manual plug" "grep -q 'PASS heard speaker after the toggle both' $SM"
echo "# output test and jack watch"
rm -f "$R/boot/pockette-volume"; echo off > "$D/jack"; echo 0 > "$D/jack_in"; echo 170 > "$D/vol"; $SH "$B/pockette-sound" apply >/dev/null 2>&1; : > "$D/aplay.log"
printf 'b\na\neof\n' > "$W/keys4"
PK_KEYFILE="$W/keys4" $SH "$B/pockette-menu" >/dev/null 2>&1 < /dev/null   # (menu item 1 is not chosen; the keys just end it)
cat > "$W/ot.sh" <<'EOT'
PK_KEYFILE=$1; . "$PK_LIB/common.sh"; . "$PK_LIB/ui.sh"; . "$PK_LIB/soundcheck.sh"; keys_start; toast_init; sc_output_test SPK; echo "rc=$?"; echo "$SC_OUT" > "$RUN/ot.path"
EOT
printf 'b\na\neof\n' > "$W/keys5"; $SH "$W/ot.sh" "$W/keys5" > "$W/ot.out" 2>&1; OT=$(cat $R/run/pockette/ot.path)
chk "output test: stops at the first level heard (170 no, 185 yes)" "grep -q 'PASS SPK audible: heard at Master 185' $OT"
chk "output test: the volume is put back" "[ \"\$(cat $D/vol)\" = 170 ]"
chk "output test: registers at each level, the file ends" "[ \"\$(grep -c 'INFO registers at' $OT)\" = 2 ] && [ \"\$(tail -n 1 $OT)\" = end ]"
chk "output test: the loud tone was the one played" "grep -q 'tone-loud' $D/aplay.log"
printf 'b\nb\nb\nb\nb\nb\nb\neof\n' > "$W/keys6"; $SH "$W/ot.sh" "$W/keys6" > "$W/ot2.out" 2>&1; OT=$(cat $R/run/pockette/ot.path)
chk "output test: nothing heard is a FAIL that says up to 215" "grep -q 'FAIL SPK audible: nothing heard up to Master 215' $OT"
cat > "$W/jw.sh" <<'EOT'
PK_KEYFILE=$1; . "$PK_LIB/common.sh"; . "$PK_LIB/ui.sh"; . "$PK_LIB/soundcheck.sh"; keys_start; toast_init; sc_jackwatch; echo "$SC_OUT" > "$RUN/jw.path"
EOT
printf 'x\n!echo on > %s/jack; echo 1 > %s/jack_in\nx\ny\nb\n' "$D" "$D" > "$W/keys7"; $SH "$W/jw.sh" "$W/keys7" > "$W/jw.out" 2>&1; JW=$(cat $R/run/pockette/jw.path)
chk "jack watch: logs a line for the first state and each change" "[ \"\$(grep -c 'INFO t=' $JW)\" -ge 3 ] && grep -q 'card in' $JW && grep -q 'mux HP' $JW"
echo off > "$D/jack"; echo 0 > "$D/jack_in"; $SH "$B/pockette-sound" apply >/dev/null 2>&1
$SH "$B/pockette-sound" force HP >/dev/null 2>&1; chk "force HP ignores the jack" "[ \"\$(cat $D/mux)\" = HP ] && grep -q '^forced=HP' $R/run/pockette/sound-state"
$SH "$B/pockette-sound" force auto >/dev/null 2>&1; chk "force auto follows the jack again, pump back" "[ \"\$(cat $D/mux)\" = SPK ] && [ \"\$(cat $D/reg3f)\" = 0x11 ] && grep -q '^forced=no' $R/run/pockette/sound-state"
cat > "$W/lab.sh" <<'EOT'
PK_KEYFILE=$1; . "$PK_LIB/common.sh"; . "$PK_LIB/ui.sh"; . "$PK_LIB/soundcheck.sh"; keys_start; toast_init; "$2"; echo "$SC_OUT" > "$RUN/lab.path"
EOT
echo off > "$D/jack"; echo 0 > "$D/jack_in"; echo 0xe0 > "$D/block3d"; echo 0xe0 > "$D/reg3d"; echo 0x03 > "$D/reg2f"; echo 0xb0 > "$D/reg38"
printf 'b\nb\na\neof\n' > "$W/keys8"; $SH "$W/lab.sh" "$W/keys8" sc_speaker_lab > "$W/lab.out" 2>&1; LAB=$(cat $R/run/pockette/lab.path)
chk "speaker lab: steps in order, stops at the first one heard (step 2)" "grep -q 'PASS the speaker sounds: step 2' $LAB && [ \"\$(grep -c 'FAIL not yet at step' $LAB)\" = 2 ]"
[ -n "$PK_SHOW" ] && cat "$LAB" && cat "$W/lab.out"
chk "speaker lab: wrote the stock registers while playing" "grep -q 'regs step 2.*0x2f=0x00.*0x3d=0x80' $LAB"
chk "speaker lab: the registers are put back" "[ \"\$(cat $D/reg3d)\" = 0xe0 ] && [ \"\$(cat $D/reg2f)\" = 0x03 ] && [ \"\$(cat $D/reg38)\" = 0xb0 ]"
mkdir -p "$R/sys/kernel/debug/regmap"; printf ' gpio-85 (                    ) in  lo\n gpio-86 (                    |Headphone detection  ) in  hi IRQ ACTIVE LOW\n gpio-87 (                    ) out hi\n' > "$R/sys/kernel/debug/gpio"
printf '!sed -i.bak "s/gpio-86\\(.*\\) in  hi/gpio-86\\1 in  lo/" %s/sys/kernel/debug/gpio\na\n!sed -i.bak "s/gpio-86\\(.*\\) in  lo/gpio-86\\1 in  hi/" %s/sys/kernel/debug/gpio\na\neof\n' "$R" "$R" > "$W/keys9"
$SH "$W/lab.sh" "$W/keys9" sc_pinscan > "$W/ps.out" 2>&1; PS=$(cat $R/run/pockette/lab.path)
chk "pin scan: names the line that moved in and back out" "grep -q 'INFO in: .*gpio-86.*lo' $PS && grep -q 'INFO out: .*gpio-86.*hi' $PS && ! grep -q 'gpio-85' $PS"
printf 'b\na\neof\n' > "$W/keysc"; echo HP > "$D/mux"; echo 0x04 > "$D/reg2f"; $SH "$W/lab.sh" "$W/keysc" sc_channel_lab > "$W/cl.out" 2>&1; CL=$(cat $R/run/pockette/lab.path)
chk "right earphone lab: right-only tone, heard at step 1 (0x2f=0x00)" "grep -q 'PASS the right earphone sounds: step 1' $CL && grep -q 'tone-right-long' $D/aplay.log && [ \"\$(cat $D/reg2f)\" = 0x04 ]"
echo "# output mode (mono mix for the left-only speaker)"
rm -f "$R/boot/pockette-output" "$R/run/pockette/asound-out.conf"
chk "mode: mono by default" "[ \"\$($SH $B/pockette-sound mode)\" = mono ]"
$SH "$B/pockette-sound" apply >/dev/null 2>&1
chk "boot writes the ALSA override for the mode" "grep -q 'pockette_mono' $R/run/pockette/asound-out.conf"
$SH "$B/pockette-sound" mode stereo; chk "mode stereo: saved on the boot drive and the override rewritten" "[ \"\$(cat $R/boot/pockette-output)\" = stereo ] && grep -q 'pockette_stereo' $R/run/pockette/asound-out.conf && [ \"\$($SH $B/pockette-sound mode)\" = stereo ]"
$SH "$B/pockette-sound" mode mono >/dev/null; rm -f "$R/boot/pockette-output"
echo "# USB headphones (a USB sound card that can play takes the default device and the volume keys)"
rm -f "$R/boot/pockette-usb-audio" "$R/boot/pockette-volume-usb"; echo 125 > "$D/vol"; echo off > "$D/jack"; echo 0 > "$D/jack_in"
$SH "$B/pockette-sound" apply >/dev/null 2>&1
chk "no USB card: the board's own output (mono mix), status says none" "grep -q 'pockette_mono' $R/run/pockette/asound-out.conf && ! grep -q pockette_usb $R/run/pockette/asound-out.conf && $SH $B/pockette-sound status | grep -q '^usb audio: none (policy auto)'"
mkdir -p "$R/proc/asound/card2/pcm0c"; echo "046d:0a03" > "$R/proc/asound/card2/usbid"; echo Mic > "$R/proc/asound/card2/id"
$SH "$B/pockette-sound" apply >/dev/null 2>&1
chk "a USB card with only a microphone is not an output" "grep -q 'pockette_mono' $R/run/pockette/asound-out.conf && ! grep -q pockette_usb $R/run/pockette/asound-out.conf"
rm -rf "$R/proc/asound/card2"
mkdir -p "$R/proc/asound/card1/pcm0p" "$R/proc/asound/card1/pcm0c"; echo "0d8c:0014" > "$R/proc/asound/card1/usbid"; echo Headset > "$R/proc/asound/card1/id"
$SH "$B/pockette-sound" apply > "$W/o.txt" 2>&1; rc=$?
chk "plugged in: the default device goes to the USB card (hw:CARD=Headset,DEV=0), no second plug" "[ $rc -eq 0 ] && grep -q 'pcm.pockette_usb \"hw:CARD=Headset,DEV=0\"' $R/run/pockette/asound-out.conf && grep -q 'pcm.!pockette_out \"pockette_usb\"' $R/run/pockette/asound-out.conf && ! grep -q plug $R/run/pockette/asound-out.conf"
chk "plugged in: the soft first level (about half the cap: 38 percent of the device, shown as 51)" "[ \"\$(cat $D/usbvol)\" = 76 ] && grep -q '^out=usb:Headset' $R/run/pockette/sound-state && grep -q '^usbvol=51' $R/run/pockette/sound-state && grep -q 'output usb:Headset at level 51' $W/o.txt"
chk "plugged in: the board's own codec volume is not touched by the USB level" "[ \"\$(cat $D/vol)\" = 125 ] || [ \"\$(cat $D/vol)\" = 170 ]"
$SH "$B/pockette-sound" status > "$W/s.txt" 2>&1
chk "status: names the USB card, its control and its level" "grep -q \"^usb audio: card 1 (Headset), device 0, volume control 'PCM Playback Volume', level 51\" $W/s.txt"
p=$($SH "$B/pockette-sound" volume up); chk "USB volume up: one step (4 percent of the device: 42, shown as level 56)" "[ '$p' = 56 ] && [ \"\$(cat $D/usbvol)\" = 84 ]"
p=$($SH "$B/pockette-sound" volume get); chk "USB volume get reads back the same level" "[ '$p' = 56 ]"
for i in 1 2 3 4 5 6 7 8 9 10; do p=$($SH "$B/pockette-sound" volume up); done
chk "USB volume stops at the cap: level 100 is 75 percent of the device (150 of 200)" "[ '$p' = 100 ] && [ \"\$(cat $D/usbvol)\" = 150 ]"
for i in $(seq 1 25); do p=$($SH "$B/pockette-sound" volume down); done
chk "USB volume floors at 0" "[ '$p' = 0 ] && [ \"\$(cat $D/usbvol)\" = 0 ]"
$SH "$B/pockette-sound" volume up >/dev/null; $SH "$B/pockette-sound" volume up >/dev/null; $SH "$B/pockette-sound" volume save
chk "USB level saved on the boot drive, apart from the speaker's" "[ \"\$(cat $R/boot/pockette-volume-usb)\" = 11 ] && [ ! -e $R/boot/pockette-volume ]"
echo 0 > "$D/usbvol"; $SH "$B/pockette-sound" apply >/dev/null 2>&1
chk "the saved USB level comes back at boot (11 is 8 percent of the device: 16)" "[ \"\$(cat $D/usbvol)\" = 16 ]"
echo 4000 > "$R/boot/pockette-volume-usb"; $SH "$B/pockette-sound" apply >/dev/null 2>&1
chk "a saved level beyond the cap is held at the cap" "[ \"\$(cat $D/usbvol)\" = 150 ]"
echo none > "$R/boot/pockette-volume-usb"; rm -f "$R/boot/pockette-volume-usb"
echo "# USB audio hold (usbaudio.sh): the controller's interrupt off CPU0 and the clock held up while sound is on USB"
CF=$R/sys/devices/system/cpu/cpu0/cpufreq; mkdir -p "$CF" "$R/proc/irq/27" "$R/boot/pockette"
echo "408000 600000 816000 1008000 1200000 1296000" > "$CF/scaling_available_frequencies"; echo 408000 > "$CF/scaling_min_freq"; echo 1296000 > "$CF/scaling_max_freq"; echo 600000 > "$CF/scaling_cur_freq"
printf '           CPU0       CPU1       CPU2       CPU3\n 27:   1234567          0          0          0     GICv2  42 Level     ff300000.usb, ff300000.usb, usb1\n 28:         5          0          0          0     GICv2  43 Level     ff340000.usb\n' > "$R/proc/interrupts"
for c in 0 1 2 3; do for st in 0 1; do mkdir -p "$R/sys/devices/system/cpu/cpu$c/cpuidle/state$st"; echo 0 > "$R/sys/devices/system/cpu/cpu$c/cpuidle/state$st/disable"; done; done
IDL=$R/sys/devices/system/cpu/cpu3/cpuidle
echo f > "$R/proc/irq/27/smp_affinity"; rm -f "$R/boot/pockette/usb-audio-hold.txt" "$R/run/pockette/usb-audio-hold" "$R/run/pockette/usb-audio-hold.idle"
$SH "$B/pockette-sound" apply > "$W/o.txt" 2>&1
chk "USB sound: the dwc2 interrupt (27, not the EHCI's 28) goes to CPU3 and the clock floor to the top plain clock" "[ \"\$(cat $R/proc/irq/27/smp_affinity)\" = 8 ] && [ \"\$(cat $CF/scaling_min_freq)\" = 1296000 ] && grep -q 'usb audio hold: interrupt 27 on cpu mask 8, 1 deep idle state(s) off, clock at least 1296 MHz' $W/o.txt"
chk "USB sound: CPU3's deep sleep (state1) off, its WFI (state0) and the other cores' sleep left" "[ \"\$(cat $IDL/state1/disable)\" = 1 ] && [ \"\$(cat $IDL/state0/disable)\" = 0 ] && [ \"\$(cat $R/sys/devices/system/cpu/cpu0/cpuidle/state1/disable)\" = 0 ]"
$SH "$B/pockette-sound" apply >/dev/null 2>&1; echo 8 > "$R/proc/irq/27/smp_affinity"
chk "applied twice while held: what to put back is still the first state" "grep -qx '27 f 408000' $R/run/pockette/usb-audio-hold && [ \$(grep -c . $R/run/pockette/usb-audio-hold.idle) = 1 ]"
$SH "$B/pockette-sound" status > "$W/s.txt" 2>&1
chk "status: the hold, the interrupt's mask and the clock floor" "grep -q '^usb audio hold: yes (mode both), interrupt 27 on mask 8, deep idle off 1, clock min 1296 MHz' $W/s.txt"
mv "$R/proc/asound/card1" "$W/card1.away"; $SH "$B/pockette-sound" apply >/dev/null 2>&1
chk "USB card gone: the interrupt, the clock floor and CPU3's sleep are put back" "[ \"\$(cat $R/proc/irq/27/smp_affinity)\" = f ] && [ \"\$(cat $CF/scaling_min_freq)\" = 408000 ] && [ \"\$(cat $IDL/state1/disable)\" = 0 ] && [ ! -e $R/run/pockette/usb-audio-hold ] && [ ! -e $R/run/pockette/usb-audio-hold.idle ]"
mv "$W/card1.away" "$R/proc/asound/card1"
echo irq > "$R/boot/pockette/usb-audio-hold.txt"; $SH "$B/pockette-sound" apply >/dev/null 2>&1
chk "usb-audio-hold.txt irq: the interrupt moves and its core stays out of deep sleep, the clock is left" "[ \"\$(cat $R/proc/irq/27/smp_affinity)\" = 8 ] && [ \"\$(cat $IDL/state1/disable)\" = 1 ] && [ \"\$(cat $CF/scaling_min_freq)\" = 408000 ]"
echo sleep > "$R/boot/pockette/usb-audio-hold.txt"; $SH "$B/pockette-sound" apply >/dev/null 2>&1
chk "usb-audio-hold.txt sleep: the interrupt moved and the clock held, but CPU3 may sleep again" "[ \"\$(cat $R/proc/irq/27/smp_affinity)\" = 8 ] && [ \"\$(cat $IDL/state1/disable)\" = 0 ] && [ \"\$(cat $CF/scaling_min_freq)\" = 1296000 ]"
echo 1 > "$R/sys/devices/system/cpu/cpu3/cpuidle/state1/disable"; rm -f "$R/boot/pockette/usb-audio-hold.txt"; $SH "$B/pockette-sound" apply >/dev/null 2>&1; mv "$R/proc/asound/card1" "$W/card1.away"; $SH "$B/pockette-sound" apply >/dev/null 2>&1; mv "$W/card1.away" "$R/proc/asound/card1"
chk "a deep state someone else had switched off is left off" "[ \"\$(cat $IDL/state1/disable)\" = 1 ]"
echo 0 > "$IDL/state1/disable"
echo 1008 > "$R/boot/pockette/usb-audio-hold.txt"; $SH "$B/pockette-sound" apply >/dev/null 2>&1
chk "usb-audio-hold.txt 1008: the clock held at least 1008 MHz; put back to the first floor" "[ \"\$(cat $CF/scaling_min_freq)\" = 1008000 ] && grep -qx '27 f 408000' $R/run/pockette/usb-audio-hold"
echo off > "$R/boot/pockette/usb-audio-hold.txt"; $SH "$B/pockette-sound" apply > "$W/o.txt" 2>&1
chk "usb-audio-hold.txt off: everything put back, to compare by ear" "[ \"\$(cat $R/proc/irq/27/smp_affinity)\" = f ] && [ \"\$(cat $CF/scaling_min_freq)\" = 408000 ] && [ \"\$(cat $IDL/state1/disable)\" = 0 ] && grep -q 'usb audio hold: off' $W/o.txt"
rm -rf "$R/boot/pockette/usb-audio-hold.txt" "$R/proc/irq" "$R/proc/interrupts" "$R/sys/devices/system/cpu"
echo off > "$R/boot/pockette-usb-audio"; $SH "$B/pockette-sound" apply >/dev/null 2>&1
chk "policy off (pockette-usb-audio): sound stays on the board with a USB card plugged in" "grep -q 'pockette_mono' $R/run/pockette/asound-out.conf && ! grep -q pockette_usb $R/run/pockette/asound-out.conf && [ \"\$($SH $B/pockette-sound usb)\" = off ]"
$SH "$B/pockette-sound" usb auto >/dev/null 2>&1
chk "usb auto: back on the USB card at once" "grep -q pockette_usb $R/run/pockette/asound-out.conf && [ \"\$(cat $R/boot/pockette-usb-audio)\" = auto ]"
rm -f "$R/boot/pockette-usb-audio"
touch "$D/usb_novol"; $SH "$B/pockette-sound" volume up > "$W/o.txt" 2>&1; rc=$?
chk "a USB card with no volume control: n/a, not a guess" "[ $rc -eq 1 ] && grep -q 'n/a' $W/o.txt"
$SH "$B/pockette-sound" apply >/dev/null 2>&1; chk "... and the route still goes there, level none" "grep -q pockette_usb $R/run/pockette/asound-out.conf && grep -q '^usbvol=none' $R/run/pockette/sound-state"
rm -f "$D/usb_novol"
rm -rf "$R/proc/asound/card1"; $SH "$B/pockette-sound" apply >/dev/null 2>&1
chk "unplugged: back to the board's output (the saved mode)" "grep -q 'pockette_mono' $R/run/pockette/asound-out.conf && ! grep -q pockette_usb $R/run/pockette/asound-out.conf && grep -q '^out=builtin' $R/run/pockette/sound-state"
p=$($SH "$B/pockette-sound" volume get); chk "unplugged: the volume keys are the codec's again ($(cat $D/vol) of 190)" "[ '$p' = $(( $(cat $D/vol) * 100 / 190 )) ]"
echo "# report"
$SH "$B/pockette-report" > "$W/rep.out" 2>&1
chk "report: sections and the end line" "grep -q '^== sound ==' $W/rep.out && grep -q '^== plugged ==' $W/rep.out && [ \"\$(tail -n 1 $W/rep.out)\" = end ]"
chk "report: the route against the jack is a check" "grep -q 'route follows the jack' $W/rep.out"
chk "report: the CPU's clocks line, without a cpufreq to read" "grep -q '^INFO cpu clocks: MHz; boost entries none; now ?, ? MHz at most, boost not offered; game clock the plain table' $W/rep.out"
mkdir -p "$R/media1"; printf "SYSTEM_AT=/media1\nDATA_AT=\n" > "$R/run/pockette/cards"
$SH "$B/pockette-report" > "$W/rep2.out" 2>&1
chk "report: a card's speed line (or a skip), and no file left behind" "grep -Eq '^(INFO|SKIP) speed /media1' $W/rep2.out && [ ! -e $R/media1/.pockette-speed ]"
rm -f "$R/run/pockette/cards"
echo mux > /dev/null; echo HP > "$D/mux"; $SH "$B/pockette-report" 2>&1 | grep -q 'FAIL route follows the jack' && ok "report: a route that does not follow the jack is a FAIL" || bad "report: wrong route not caught"
# the development switch shows in the bar
r=$(PK_KEYFILE=/dev/null $SH -c '. "$PK_LIB/common.sh"; . "$PK_LIB/ui.sh"; top_text')
case $r in *"SSH on"*) bad "bar: SSH on shown with no ssh-on file";; POCKETTE*) ok "bar: no SSH mark without ssh-on";; *) bad "bar: top_text ran";; esac
: > "$R/boot/ssh-on"
r=$(PK_KEYFILE=/dev/null $SH -c '. "$PK_LIB/common.sh"; . "$PK_LIB/ui.sh"; top_text')
case $r in *"SSH on") ok "bar: SSH on shown when the development switch is on";; *) bad "bar: SSH on not shown ($r)";; esac
rm -f "$R/boot/ssh-on"
[ $fail = 0 ] && echo "ALL PASSED" || echo "SOME FAILED"; exit $fail
