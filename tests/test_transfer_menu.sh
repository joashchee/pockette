#!/bin/sh
# Settings > File transfer in pockette-menu (docs/FILE-TRANSFER.md), with a fake pockette-transfer that writes the state the real one does.
# Says nothing about a real R36S. usage: sh tests/test_transfer_menu.sh [shell]
SH=${1:-sh}
HERE=$(cd "$(dirname "$0")" && pwd); OV="$HERE/../image/br2-external/board/r36s/overlay"
W=$(mktemp -d "${TMPDIR:-/tmp}/pk-xm.XXXXXX") || exit 1
trap 'rm -rf "$W"' EXIT
fail=0; chk() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; fail=1; fi; }
R=$W/root; B=$W/bin; T=$R/run/pockette/transfer; mkdir -p "$T" "$R/proc" "$R/boot/pockette" "$R/sys/class/net" "$B"; echo "100.00 0" > "$R/proc/uptime"
printf '#!/bin/sh\necho "$1" >> "%s/cues"\n' "$W" > "$B/pockette-cue"
printf '#!/bin/sh\nexit 0\n' > "$B/python3"; cp "$B/python3" "$B/ip"; cp "$B/python3" "$B/pockette-sound"
printf '#!/bin/sh\necho "$*" >> "%s/udhcpc.calls"; printf "eth0\\t192.0.2.7\\n" > "%s/nets"\n' "$W" "$W" > "$B/udhcpc"
cat > "$B/pockette-transfer" <<EOT
#!/bin/sh
case \$1 in
  list) cat "$W/nets" 2>/dev/null ;;
  serve) echo "\$*" >> "$W/serve.calls"; [ -e "$W/broken" ] && { echo "pockette-transfer: no card is open" >&2; exit 5; }
    trap 'rm -f "$T/info"; echo ended >> "$W/serve.calls"; exit 0' TERM
    cp "$W/info" "$T/info"; while :; do sleep 0.05; done ;;
esac
EOT
chmod +x "$B"/*
export PK_ROOT="$R" PK_LIB="$OV/usr/lib/pockette" PATH="$B:$PATH" PK_NAP=0.05
info() { printf 'url=http://192.0.2.7\npin=040506\npid=1\ncards=Games card + Data card\nsigned_in=%s\nactive=%s\nname=%s\ndone_kb=%s\ntotal_kb=%s\nfiles=%s\nfailed=%s\nlast=%s\n' "$@"; }
go() { rm -f "$W/cues" "$W/serve.calls" "$T/info"; printf '%s\neof\n' "$1" > "$W/keys"; PK_KEYFILE="$W/keys" $SH "$OV/usr/bin/pockette-menu" --item "File transfer" > "$W/out" 2>&1 < /dev/null; }
I=0; set_info() { I=$1; shift; info "$@" > "$W/i$I"; printf '!cp %s/i%s %s/info' "$W" "$I" "$T"; }   # a line of the key file: the state changes
info 0 0 '' 0 0 0 0 '' > "$W/info"

printf 'eth0\t192.0.2.7\n' > "$W/nets"
go b
chk "the address, the PIN with its leading zero and the cards are shown" "grep -q 'http://192.0.2.7' $W/out && grep -q '040506' $W/out && grep -q 'Games card + Data card' $W/out"
chk "one network: not asked; the server is tied to this screen" "grep -qx 'serve --iface eth0 --with-parent' $W/serve.calls"
chk "B at rest closes it" "grep -q ended $W/serve.calls && ! grep -q 'still moving' $W/out"

rm -f "$W/nets"; mkdir -p "$R/sys/class/net/eth0"; go b
chk "no address: one is asked for over the adapter" "grep -q -- '-i eth0' $W/udhcpc.calls && grep -q '040506' $W/out"
rm -rf "$W/nets" "$R/sys/class/net/eth0"; go a
chk "no network: said with the error tone, and nothing is served" "grep -q 'Plug in a USB Ethernet adapter' $W/out && grep -q error $W/cues && [ ! -e $W/serve.calls ]"
printf 'eth0\t192.0.2.7\nusb0\t192.0.2.9\n' > "$W/nets"
go "$(printf 'down\na\nb')"
chk "two networks: the chosen one" "grep -q -- '--iface usb0' $W/serve.calls"
printf 'eth0\t192.0.2.7\n' > "$W/nets"

go "$(set_info 1 1 1 song.mod 512000 1024000 0 0 ''; printf '\nt+200\nb\nb\nb\na')"
chk "a file on its way: name, bar, percent and the soft ping" "grep -q 'song.mod   500 of 1000 MB' $W/out && grep -q ' 50%' $W/out && grep -q working $W/cues"
chk "B while files move asks; B stays, then B and A stop it" "[ \$(grep -o 'Files are still moving' $W/out | wc -l) -ge 2 ] && grep -q ended $W/serve.calls"

go "$(set_info 2 1 1 a 1 2 0 0 ''; printf '\nt+200\n'; set_info 3 1 0 '' 0 0 1 0 ''; printf '\nt+200\nt+200\nt+200\nb')"
chk "the done tone when the last file is through" "[ \$(grep -c '^done' $W/cues) = 2 ] && grep -q 'Files done: 1' $W/out"

go "$(set_info 4 1 0 '' 0 0 0 1 'big.bin: The card is full.'; printf '\nt+200\nx\nt+200\nb')"
chk "an error stays until a button, with its tone, and does not close the screen" "grep -q 'big.bin: The card is full.' $W/out && grep -q 'Any button: seen it' $W/out && [ \$(grep -c error $W/cues) = 1 ]"

go "$(printf '!rm -f %s/info\nt+200\na' "$T")"
chk "the server gone: said, not a frozen screen" "grep -q 'File transfer ended by itself' $W/out"
: > "$W/broken"; go a; rm -f "$W/broken"
chk "no card open: why it did not start" "grep -q 'did not start' $W/out && grep -q 'no card is open' $W/out"
rm -f "$B/pockette-transfer"; go a
chk "not in the image: said" "grep -q 'File transfer: not in this image' $W/out"
[ "$fail" = 0 ] && echo "ok: test_transfer_menu.sh ($SH)"; exit $fail
