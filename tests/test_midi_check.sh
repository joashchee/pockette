#!/bin/sh
# Tests pockette-midi-check (docs/MIDI-CHECK.md) against a fake root: a USB MIDI card in /proc/asound and a plain file as its rawmidi node
# (what the check writes comes back when it listens, so it stands for a device whose MIDI out is linked to its MIDI in), the real
# pockette-run-dos with a fake mididos that answers as MIDICHK.COM would. Also checks that the committed MIDICHK.COM is what nasm makes of
# its source. Says nothing about a real R36S, a real device or a real MPU-401.
# usage: sh tests/test_midi_check.sh [shell]
SH=${1:-sh}
HERE=$(cd "$(dirname "$0")" && pwd); REPO=$(cd "$HERE/.." && pwd); OV="$REPO/image/br2-external/board/r36s/overlay"
W=$(mktemp -d "${TMPDIR:-/tmp}/pk-midi.XXXXXX") || exit 1; trap 'rm -rf "$W"' EXIT
fail=0; ok() { echo "ok   $1"; }; bad() { echo "FAIL $1"; fail=1; }
chk() { if eval "$2"; then ok "$1"; else bad "$1"; fi; }
R=$W/root; B=$W/bin; mkdir -p "$R/proc/asound/card1/pcm0p" "$R/boot" "$R/run" "$R/proc/asound/card1" "$R/dev/snd" "$R/etc" "$R/usr/lib" "$R/usr/share/pockette/midi-check" "$R/sys/bus/usb/devices/1-1" "$B" "$W/out"
mkdir -p "$R/sys/devices/system/cpu/cpu0/cpufreq"; echo schedutil > "$R/sys/devices/system/cpu/cpu0/cpufreq/scaling_governor"
echo "snd_usb_audio 100 0 - Live 0x0
snd_rawmidi 100 1 - Live 0x0" > "$R/proc/modules"; echo "0.0.14 (out-dos)" > "$R/etc/pockette-version"; echo "100.00 50.00" > "$R/proc/uptime"
echo " 1 [FM1            ]: USB-Audio - FM-1
                      Acme FM-1 at usb-xhci-1" > "$R/proc/asound/cards"
echo 4c4a:c755 > "$R/proc/asound/card1/usbid"; echo FM1 > "$R/proc/asound/card1/id"
printf 'FM-1\n\nOutput 0\n  Tx bytes     : 0\nInput 0\n  Rx bytes     : 0\n' > "$R/proc/asound/card1/midi0"
echo 4c4a > "$R/sys/bus/usb/devices/1-1/idVendor"; echo c755 > "$R/sys/bus/usb/devices/1-1/idProduct"; echo "FM-1 Midi" > "$R/sys/bus/usb/devices/1-1/product"; echo "Jieli Technology" > "$R/sys/bus/usb/devices/1-1/manufacturer"
: > "$R/dev/snd/midiC1D0"
cp "$OV/usr/share/pockette/midi-check/MIDICHK.COM" "$R/usr/share/pockette/midi-check/"
printf '#!/bin/sh\nshift; exec "$@"\n' > "$B/timeout"
# the fake mididos: finds C: in its conf and writes what MIDICHK would, and the host report; FAKE_* choose what the "device" did
cat > "$W/mididos" <<'M'
#!/bin/sh
[ "$1" = --version ] && { echo "mididos 0.2.1 (fake)"; exit 0; }
c=$(sed -n 's/^mount c "\(.*\)"$/\1/p' "$1"); prog=$(sed -n '/^c:$/{n;p;}' "$1"); echo "program: $prog" >> "$FAKE/calls"
[ -r "$c/MIDICHK.COM" ] || exit 3
echo "sound=${FAKE_SOUND:-gus,sb16,opl,speaker,lpt,midi}" > "$MIDIDOS_HOST_REPORT"
[ "${FAKE_NORES:-0}" = 1 ] && { echo "mididos: no midi" >&2; exit 0; }
printf 'pockette midi check 1\r\nreset_ack=%s\r\nuart_ack=1\r\nout_bytes=35\r\nin_bytes=%s\r\nin_active_sensing=2\r\nin_irq=%s\r\nin_polled=%s\r\nin_first=90 3C 64\r\nend\r\n' "${FAKE_RESET:-1}" "${FAKE_IN:-3}" "${FAKE_IRQ:-3}" "${FAKE_POLL:-0}" > "$c/MIDIRES.TXT"
echo "mididos: MIDI output opened" >&2
M
chmod +x "$B/timeout" "$W/mididos"; mkdir -p "$W/fake"
export PATH="$OV/usr/bin:$B:$PATH" PK_ROOT="$R" PK_LIB="$OV/usr/lib/pockette" TMPDIR="$W" POCKETTE_MIDIDOS="$W/mididos" FAKE="$W/fake" POCKETTE_PLAYFONT="$W/none" PK_MIDICHK="$R/usr/share/pockette/midi-check/MIDICHK.COM"
mc() { $SH "$OV/usr/bin/pockette-midi-check" "$@"; }

f=$(mc --out "$W/out" --listen 1 2>"$W/mc.log"); rc=$?
chk "midi-check-1.txt written, exit 0" "[ \"$f\" = $W/out/midi-check-1.txt ] && [ -r \"$f\" ] && [ $rc = 0 ] || { cat $W/mc.log; false; }"
chk "the device is found: card, USB name and id, node" "grep -q '^device	PASS	card 1 \[FM1\] Jieli Technology FM-1 Midi (USB 4c4a:c755), rawmidi device 0: /dev/snd/midiC1D0' $f"
chk "the modules are reported" "grep -q '^kernel	PASS	snd_usb_audio is loaded' $f && grep -q '^rawmidi	PASS' $f"
chk "a USB card with playback and a MIDI port (the FM-1) is an instrument: sound is not sent to it" "grep -q '^routing	INFO	it has audio playback too, and a MIDI port: it is an instrument' $f && ! grep -q 'took this device' $f"
chk "the notes are written to the node: the GM reset first, 35 bytes, then the FM-1's 30" "grep -q '^linux-out	PASS	35 bytes' $f && grep -q '^linux-fm1	PASS	30 bytes' $f && grep -q '^linux-fm1-ask	ASK' $f && [ \$(wc -c < $R/dev/snd/midiC1D0 | tr -d ' ') = 30 ]"
chk "the FM-1 test ends with the DX7 transpose back to 0 and voice 001, and never the vendor update SysEx" "[ \"\$(tail -c 9 $R/dev/snd/midiC1D0 | od -An -tx1 | tr -s ' \\n' ' ' | sed 's/^ //; s/ \$//')\" = 'f7 c0 00' ] || [ \"\$(tail -c 3 $R/dev/snd/midiC1D0 | od -An -tx1 | tr -s ' \\n' ' ' | sed 's/^ //; s/ \$//')\" = 'c0 00' ]; ! od -An -tx1 $R/dev/snd/midiC1D0 | tr -d ' \\n' | grep -q -e 'f03559f7' -e 'f02224357ff7'"
chk "what came back in (a linked device) is counted" "grep -q '^linux-in	PASS	35 bytes in 1 s (first: f0 7e 7f 09 01 f7 c0 00 90 3c 64 90); 0 active sensing' $f"
chk "mididos found the device at start" "grep -q '^mididos-found	PASS' $f"
chk "reset and UART answered, the notes sent" "grep -q '^mpu-reset	PASS' $f && grep -q '^mpu-uart	PASS' $f && grep -q '^dos-out	INFO	35 bytes' $f"
chk "input by IRQ 9 passes with its first bytes" "grep -q '^dos-in	PASS	3 bytes came in by IRQ 9 (3 interrupts; first: 90 3C 64; 2 active sensing)' $f"
chk "MIDICHK ran as the program from the DOS folder" "grep -q '^program: MIDICHK 1\$' $W/fake/calls"
chk "the logs and the DOS result are kept" "[ -r $W/out/midi-check-1/MIDIRES.TXT ] && [ -r $W/out/midi-check-1/host-report.txt ] && [ -r $W/out/midi-check-1/mididos.log ]"
chk "mididos is the only DOS engine: no Staging line" "! grep -qi staging $f"
chk "the summary counts" "grep -q '^[0-9]* passed, 0 failed' $f && grep -q '^all the checks that could be made passed' $f"
chk "no progress file left behind" "[ ! -e $R/run/pockette/midi-check.progress ]"

: > "$R/dev/snd/midiC1D0"; export FAKE_IRQ=0 FAKE_POLL=3
f=$(mc --out "$W/out" --listen 1 --no-in 2>/dev/null); rc=$?
chk "data without IRQ 9 fails, and says polling found it" "grep -q '^dos-in	FAIL	3 bytes came in but IRQ 9 never fired (found by polling: 3' $f && [ $rc -ge 1 ]"
chk "--no-in skips the Linux listen" "! grep -q '^linux-in' $f"
echo Keystation > "$R/sys/bus/usb/devices/1-1/product"; echo 09e8:0028 > "$R/proc/asound/card1/usbid"; echo 09e8 > "$R/sys/bus/usb/devices/1-1/idVendor"; echo 0028 > "$R/sys/bus/usb/devices/1-1/idProduct"
f=$(mc --out "$W/out" --listen 1 --no-dos 2>/dev/null)
chk "another device gets the generic test only, no FM-1 lines" "! grep -q '^linux-fm1' $f && grep -q '^linux-out	PASS' $f"
echo "FM-1 Midi" > "$R/sys/bus/usb/devices/1-1/product"; echo 4c4a:c755 > "$R/proc/asound/card1/usbid"; echo 4c4a > "$R/sys/bus/usb/devices/1-1/idVendor"; echo c755 > "$R/sys/bus/usb/devices/1-1/idProduct"
export FAKE_IRQ=0 FAKE_POLL=0 FAKE_IN=0 FAKE_RESET=0 FAKE_SOUND=gus,sb16
f=$(mc --out "$W/out" --listen 1 2>/dev/null)
chk "no MPU-401, no input, no device at start: three FAILs named" "grep -q '^mpu-reset	FAIL' $f && grep -q '^dos-in	FAIL	no MIDI input reached' $f && grep -q '^mididos-found	FAIL' $f && grep -q '^FAILED: .*mpu-reset' $f"
unset FAKE_IRQ FAKE_POLL FAKE_IN FAKE_RESET FAKE_SOUND
f=$(FAKE_NORES=1 mc --out "$W/out" --listen 1 2>/dev/null)
chk "MIDICHK writing nothing is a FAIL, not a pass" "grep -q '^mididos	FAIL	MIDICHK wrote no MIDIRES.TXT' $f"
f=$(POCKETTE_MIDIDOS="$W/absent" mc --out "$W/out" --listen 1 --no-in 2>/dev/null)
chk "no mididos in the image is a FAIL; the Linux parts still ran" "grep -q '^mididos	FAIL	mididos is not in this image' $f && grep -q '^linux-out	PASS' $f"
f=$(mc --out "$W/out" --listen 1 --no-dos 2>/dev/null)
chk "one port: no line about others" "! grep -q '^devices' $f"
: > "$R/dev/snd/midiC2D0"
f2=$(mc --out "$W/out" --listen 1 --no-dos --no-in --device 1,0 2>/dev/null)
chk "a second MIDI port is named" "grep -q '^devices	INFO.*midiC2D0' $f2"
rm -f "$R/dev/snd/midiC2D0"
chk "--no-dos skips mididos" "! grep -q '^mpu-reset' $f && ! grep -q '^mididos-found' $f"
mv "$R/dev/snd/midiC1D0" "$R/dev/snd/gone"; mv "$R/proc/asound/card1" "$R/proc/asound/gone1"
f=$(mc --out "$W/out" --listen 1 --no-dos 2>/dev/null); rc=$?
chk "no device: a FAIL that says what to do, and the rest skipped" "grep -q '^device	FAIL	no USB MIDI device: plug it in' $f && grep -q '^linux-out	INFO	skipped' $f && [ $rc -ge 1 ]"
chk "refuses a bad --listen" "! $SH $OV/usr/bin/pockette-midi-check --listen abc 2>/dev/null && ! $SH $OV/usr/bin/pockette-midi-check --listen 0 2>/dev/null"

# step by step (--steps, the menu's way): every check stops before and after; a responder stands in for the menu and answers from ANS_<id> (default a)
responder() {   # responder PID: until PID ends, answer each stop and log its id and kind
  while kill -0 "$1" 2>/dev/null; do
    if [ -e "$R/run/pockette/midi-check.ask" ]; then
      id=$(sed -n 1p "$R/run/pockette/midi-check.ask"); kind=$(sed -n 2p "$R/run/pockette/midi-check.ask"); cp "$R/run/pockette/midi-check.ask" "$W/ask.$id"
      echo "$id $kind" >> "$W/asks.log"; rm -f "$R/run/pockette/midi-check.ask"
      eval "a=\${ANS_$(echo $id | tr '-' '_'):-a}"; echo "$a" > "$R/run/pockette/midi-check.answer"
    fi
    sleep 0.1
  done
}
run_steps() { : > "$W/asks.log"; $SH "$OV/usr/bin/pockette-midi-check" --steps --out "$W/outs" --listen 1 > "$W/steps.out" 2>"$W/steps.err" & sp=$!; responder $sp & rp=$!; wait $sp; rc=$?; wait $rp 2>/dev/null; sf=$(cat "$W/steps.out"); }
mv "$R/dev/snd/gone" "$R/dev/snd/midiC1D0" 2>/dev/null; mv "$R/proc/asound/gone1" "$R/proc/asound/card1" 2>/dev/null
echo 4c4a:c755 > "$R/proc/asound/card1/usbid"; echo "FM-1 Midi" > "$R/sys/bus/usb/devices/1-1/product"; echo 4c4a > "$R/sys/bus/usb/devices/1-1/idVendor"; echo c755 > "$R/sys/bus/usb/devices/1-1/idProduct"
run_steps
chk "the stops come in order, each check with one before and one after" "[ \"\$(cut -d' ' -f1 $W/asks.log | tr '\n' ' ')\" = 'start found out heard in in-res fm1 fm1-saw dos dos-res dos-heard hot hot-res ' ]"
chk "go stops and yes-no stops are told apart" "grep -q '^heard yn' $W/asks.log && grep -q '^out go' $W/asks.log && grep -q '^fm1-saw yn' $W/asks.log"
chk "the text says what is needed (listen, play, watch)" "grep -qi 'LISTEN' $W/ask.out && grep -qi 'PLAY THE DEVICE' $W/ask.in && grep -qi 'WATCH ITS SCREEN' $W/ask.fm1 && grep -qi 'PLAY THE DEVICE' $W/ask.dos"
chk "a stop after a check shows its result" "grep -q 'PASS device' $W/ask.found && grep -q 'PASS linux-in' $W/ask.in-res && grep -q 'PASS mpu-reset' $W/ask.dos-res"
chk "what you heard and saw is a result line, not a note" "grep -q '^linux-heard	PASS' $sf && grep -q '^linux-fm1-saw	PASS' $sf && grep -q '^dos-heard	PASS' $sf && ! grep -q '	ASK	' $sf"
chk "a device plugged in after the DOS program started is its own result" "grep -q '^dos-hot	PASS' $sf && grep -qi 'UNPLUG' $W/ask.hot"
chk "the menu's files are gone afterwards" "[ ! -e $R/run/pockette/midi-check.ask ] && [ ! -e $R/run/pockette/midi-check.answer ]"
ANS_heard=b ANS_fm1_saw=x run_steps
chk "no is a FAIL, not sure is an INFO" "grep -q '^linux-heard	FAIL' $sf && grep -q '^linux-fm1-saw	INFO' $sf && [ $rc -ge 1 ]"
ANS_out=b ANS_in=b ANS_fm1=b ANS_dos=b run_steps
chk "B at a stop skips that check and the check goes on" "grep -q '^linux-out	INFO	skipped by you' $sf && grep -q '^linux-in	INFO	skipped by you' $sf && grep -q '^linux-fm1	INFO	skipped by you' $sf && grep -q '^mididos	INFO	skipped by you' $sf && ! grep -q '^heard' $W/asks.log"
ANS_start=b run_steps
chk "B at the very start cancels: one stop, a cancelled line, nothing else ran" "[ \"\$(cat $W/asks.log)\" = 'start go' ] && grep -q '^cancelled	INFO' $sf && ! grep -q '^kernel	' $sf && grep -q '^cancelled: no check was made' $sf"
rm -f "$W"/ask.*
mv "$R/dev/snd/midiC1D0" "$R/dev/snd/gone"; mv "$R/proc/asound/card1" "$R/proc/asound/gone1"

# the sound routing: a USB card with a MIDI port is an instrument, not headphones (the FM-1's USB audio distorted on the unit, 2026-12-12)
U=$W/usb; mkdir -p "$U/proc/asound/card2/pcm0p" "$U/proc/asound/card3/pcm0p"
echo 4c4a:c755 > "$U/proc/asound/card2/usbid"; echo FM1 > "$U/proc/asound/card2/id"; : > "$U/proc/asound/card2/midi0"
echo 0d8c:0014 > "$U/proc/asound/card3/usbid"; echo Headset > "$U/proc/asound/card3/id"
scan() { ( PK_ROOT="$U" PK_LIB="$OV/usr/lib/pockette"; . "$OV/usr/lib/pockette/common.sh"; pk_usb_scan; echo "$PK_USB" ); }
chk "a headset is taken, the FM-1 (playback and a MIDI port) is passed over" "[ \"\$(scan)\" = '3 Headset 0' ]"
rm -rf "$U/proc/asound/card3"
chk "the FM-1 alone: no USB sound card" "[ -z \"\$(scan)\" ]"
chk "POCKETTE_USB_AUDIO=any takes it anyway" "[ \"\$(POCKETTE_USB_AUDIO=any scan)\" = '2 FM1 0' ]"

# the committed MIDICHK.COM is what its source makes
if command -v nasm >/dev/null 2>&1; then
  nasm -f bin -o "$W/MIDICHK.new" "$REPO/tools/midi-check/midichk.asm" && chk "the committed MIDICHK.COM is nasm's output of midichk.asm" "cmp -s $W/MIDICHK.new $OV/usr/share/pockette/midi-check/MIDICHK.COM"
else echo "skip the MIDICHK.COM rebuild (no nasm)"; fi
chk "MIDICHK.COM is a small DOS program" "[ \$(wc -c < $OV/usr/share/pockette/midi-check/MIDICHK.COM | tr -d ' ') -lt 4000 ]"
[ $fail = 0 ] && echo "ALL PASSED" || { echo "SOME FAILED"; exit 1; }
