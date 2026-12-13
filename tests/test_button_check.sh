#!/bin/sh
# Tests pockette-button-check with a stand-in evtest that replays a pad. Says nothing about a real R36S.
# usage: sh tests/test_button_check.sh   (SH=dash for dash)
HERE=$(cd "$(dirname "$0")" && pwd); OV=$HERE/../image/br2-external/board/r36s/overlay; SH=${SH:-sh}
W=$(mktemp -d "${TMPDIR:-/tmp}/pk-btn.XXXXXX") || exit 1; trap 'rm -rf "$W"' EXIT
fail=0; chk() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; fail=1; fi; }
R=$W/root; B=$W/bin; mkdir -p "$R/run/pockette" "$R/proc/bus/input" "$R/boot" "$B"
echo u-test > "$R/run/pockette/unit-id"
printf 'N: Name="r36s_Gamepad"\nH: Handlers=event0 js0\n\nN: Name="gpio-keys-vol"\nH: Handlers=event1\n' > "$R/proc/bus/input/devices"
# the pad: its header, then one event each time the check asks (the screen file grows by one prompt); B is dead, the stick first moves too little
cat > "$B/evtest" <<'EOT'
#!/bin/sh
case $1 in
  *event1) printf 'Input device name: "gpio-keys-vol"\n'; exec sleep 60 ;;
esac
printf 'Input device name: "r36s_Gamepad"\n    Event code 0 (ABS_X)\n      Value      0\n      Min    -1800\n      Max     1800\n'
ev() { printf 'Event: time 1.0, type %s (%s), code %s (%s), value %s\n' "$@"; }
seen=0
while :; do
  n=$(grep -c 'Button check ' "$SCREEN")
  if [ "$n" -gt "$seen" ]; then
    seen=$n; sleep 0.1
    case $n in
      1) ev 1 EV_KEY 305 BTN_EAST 1 ;;
      2) ;;
      5) ev 3 EV_ABS 0 ABS_X 1800; ev 1 EV_KEY 544 BTN_DPAD_UP 1 ;;
      15) ev 3 EV_ABS 0 ABS_X 200; ev 3 EV_ABS 0 ABS_X -1700 ;;
    esac
  fi
  sleep 0.05
done
EOT
printf '#!/bin/sh\nexit 0\n' > "$B/pockette-cue"; chmod +x "$B"/*
export PK_ROOT=$R PK_LIB=$OV/usr/lib/pockette PATH="$B:$PATH" SCREEN=$W/screen PK_BUTTON_WAIT=1 PK_BUTTON_SETTLE=0.1
: > "$W/screen"
$SH "$OV/usr/bin/pockette-button-check" --out "$W/out" --path-file "$W/path" >> "$W/screen" 2> "$W/err"; rc=$?
F=$W/out/button-check-1.txt
chk "writes the report and says where" '[ -r "$F" ] && [ "$(cat "$W/path")" = "$F" ] && [ "$(tail -n 1 "$F")" = end ] || { cat "$W/err"; false; }'
chk "a press is recorded with its code" 'grep -q "^PASS A: BTN_EAST (305)" "$F"'
chk "a dead button is a FAIL and the check goes on" 'grep -q "^FAIL B: nothing in 1 s" "$F" && grep -q "^PASS D-pad up: BTN_DPAD_UP (544)" "$F"'
chk "a stick counts past 60 %, with its direction" 'grep -q "^PASS left stick up: ABS_X - (0)" "$F"'
chk "a missing stick click is INFO, not a failure" 'grep -q "^INFO L3" "$F"'
chk "all 26 controls; the exit status counts the FAILs" '[ "$(grep -cE "^(PASS|FAIL|INFO) [^d][^:]*: " "$F")" -ge 25 ] && [ "$rc" = "$(grep -c "^FAIL " "$F")" ] && grep -q "26 of 26" "$W/screen"'
chk "both devices named" 'grep -q "gpio-keys-vol" "$F" && grep -q "r36s_Gamepad" "$F"'
printf 'a\neof\n' > "$W/keys"
printf '#!/bin/sh\nprintf "# head\\nPASS A: x\\n" > "%s/r.txt"; echo end >> "%s/r.txt"; echo "%s/r.txt" > "$4"\n' "$W" "$W" "$W" > "$B/pockette-button-check"; chmod +x "$B/pockette-button-check"
PK_KEYFILE="$W/keys" PK_NAP=0 $SH "$OV/usr/bin/pockette-menu" --item "Button check" > "$W/menu" 2>&1 < /dev/null
chk "the menu runs it and shows the result" 'grep -q "Button check" "$W/menu" && grep -q "PASS A: x" "$W/menu"'
exit $fail
