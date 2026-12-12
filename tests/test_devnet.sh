#!/bin/sh
# S20devnet against a fake root and fake ip, udhcpc and dropbear: an adapter plugged in after boot is asked for an address, again after a
# replug, and nothing runs without the switch. Not a unit, not a real adapter.
set -u
HERE=$(cd "$(dirname "$0")" && pwd); S=$HERE/../image/br2-external/board/r36s/overlay/etc/init.d/S20devnet
T=$(mktemp -d "${TMPDIR:-/tmp}/pk-devnet.XXXXXX") || exit 1; trap 'rm -rf "$T/root/boot"; sleep 0.5; rm -rf "$T"' EXIT
mkdir -p "$T/bin" "$T/root/boot" "$T/root/sys/class/net"
printf '#!/bin/sh\n:\n' > "$T/bin/ip"; printf '#!/bin/sh\necho start >> "%s/dropbear"\n' "$T" > "$T/bin/dropbear"
printf '#!/bin/sh\necho "$*" >> "%s/udhcpc"\nexec sleep 30\n' "$T" > "$T/bin/udhcpc"; chmod +x "$T"/bin/*
run() { PATH="$T/bin:$PATH" PK_ROOT="$T/root" PK_DEVNET_NAP=0.1 ${PK_SH:-sh} "$S"; }
n() { [ -f "$T/$1" ] && wc -l < "$T/$1" | tr -d ' ' || echo 0; }
bad=0; check() { if [ "$2" = "$3" ]; then echo "ok   $1"; else echo "FAIL $1: $2, expected $3"; bad=1; fi; }

run; sleep 0.4; check "no switch, no server" "$(n dropbear)" 0
: > "$T/root/boot/ssh-on"; run; sleep 0.4
check "server started" "$(n dropbear)" 1; check "no adapter, no request" "$(n udhcpc)" 0
mkdir "$T/root/sys/class/net/eth0"; sleep 0.6; check "plugged in after boot: one request" "$(n udhcpc)" 1
rmdir "$T/root/sys/class/net/eth0"; sleep 0.4; mkdir "$T/root/sys/class/net/eth0"; sleep 0.6; check "replugged: asked again" "$(n udhcpc)" 2
exit $bad
