#!/bin/sh
# Run on the Mac, against a unit that is on the network with SSH (ROCKNIX: root, password rocknix; trusted network only).
# One SSH connection is reused, so the password is asked once. It installs pockette-spike-report, runs it, and pulls the
# kernel log, the display state and the running panel node into ~/pk-spike-<ip>/ for Claude to read. It changes nothing
# else on the unit. usage: tools/spike/collect-over-ssh.sh <ip> [user]
set -u
IP=${1:?usage: collect-over-ssh.sh <ip> [user]}; U=${2:-root}
HERE=$(cd "$(dirname "$0")" && pwd)
OUT="$HOME/pk-spike-$IP"; mkdir -p "$OUT"
CP="${TMPDIR:-/tmp}/pk-ssh-$$"
O="-o ControlMaster=auto -o ControlPath=$CP -o ControlPersist=300 -o StrictHostKeyChecking=accept-new -o UserKnownHostsFile=$HOME/.ssh/known_hosts_pockette"
# shellcheck disable=SC2086
run() { ssh $O "$U@$IP" "$@"; }
echo "connecting (type the password once)"; run true || { echo "cannot log in"; exit 1; }
# shellcheck disable=SC2086
scp $O "$HERE/pockette-spike-report" "$U@$IP:/storage/pockette-spike-report" >/dev/null || exit 1
run 'chmod +x /storage/pockette-spike-report; /storage/pockette-spike-report --no-cue 2>&1 | tail -3'
run 'dmesg' > "$OUT/dmesg.txt" 2>&1
run 'cat /var/log/boot.log 2>&1; echo ----; journalctl -b --no-pager 2>&1 | tail -400' > "$OUT/boot-and-journal.txt"
run 'uname -a; cat /proc/cmdline; echo; for c in /sys/class/drm/*; do echo "== $c"; cat "$c/status" "$c/enabled" "$c/modes" 2>&1 | head -5; done; echo; ls -l /sys/class/backlight /sys/class/graphics 2>&1; cat /sys/class/backlight/*/brightness 2>&1; echo; lsmod 2>&1 | head -60; echo; ls /proc/device-tree/chosen 2>&1; ls /sys/kernel/config/device-tree 2>&1' > "$OUT/display-state.txt"
run 'for n in /proc/device-tree/dsi@ff450000 /proc/device-tree/dsi@ff450000/panel@0; do echo "== $n"; ls "$n" 2>&1; echo; cat "$n/compatible" "$n/status" 2>&1 | tr "\0" " "; echo; done; tar cf - -C /proc/device-tree dsi@ff450000 2>/dev/null | gzip' > "$OUT/dsi-node.bin" 2>&1
run 'cat /flash/extlinux/extlinux.conf; ls -l /flash/overlays /flash/*.dtb | head -30; ls /flash/pockette-spike' > "$OUT/flash-state.txt" 2>&1
# shellcheck disable=SC2086
scp -r $O "$U@$IP:/flash/pockette-spike" "$OUT/" >/dev/null 2>&1
ssh $O -O exit "$U@$IP" 2>/dev/null
echo "done: $OUT"; ls "$OUT"
