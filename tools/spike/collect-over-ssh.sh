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
# On ROCKNIX the user is root. On TreeOS it is `tree`, and the commands run through sudo with the same password (asked once, never stored).
PW=
if [ "$U" != root ]; then printf "password for %s@%s (also used for sudo): " "$U" "$IP"; stty -echo 2>/dev/null; read -r PW; stty echo 2>/dev/null; echo; fi
run() {
  if [ "$U" = root ]; then ssh $O "$U@$IP" "$@"
  else B=$(printf '%s' "$*" | base64 | tr -d '\n'); ssh $O "$U@$IP" "printf '%s\n' '$PW' | sudo -S -p '' sh -c \"\$(printf %s $B | base64 -d)\""; fi
}
echo "connecting (the ssh login password is asked once)"; run true || { echo "cannot log in"; exit 1; }
# shellcheck disable=SC2086
scp $O "$HERE/pockette-spike-report" "$U@$IP:/tmp/pockette-spike-report" >/dev/null || exit 1
run 'chmod +x /tmp/pockette-spike-report; /tmp/pockette-spike-report --no-cue 2>&1 | tail -3; cp /tmp/pockette-spike-report /usr/local/bin/ 2>/dev/null || cp /tmp/pockette-spike-report /storage/ 2>/dev/null; true'
run 'dmesg' > "$OUT/dmesg.txt" 2>&1
run 'cat /var/log/boot.log 2>&1; echo ----; journalctl -b --no-pager 2>&1 | tail -400' > "$OUT/boot-and-journal.txt"
run 'uname -a; cat /proc/cmdline; echo; for c in /sys/class/drm/*; do echo "== $c"; cat "$c/status" "$c/enabled" "$c/modes" 2>&1 | head -5; done; echo; ls -l /sys/class/backlight /sys/class/graphics 2>&1; cat /sys/class/backlight/*/brightness 2>&1; echo; lsmod 2>&1 | head -60; echo; ls /proc/device-tree/chosen 2>&1; ls /sys/kernel/config/device-tree 2>&1' > "$OUT/display-state.txt"
run 'for n in /proc/device-tree/dsi@ff450000 /proc/device-tree/dsi@ff450000/panel@0; do echo "== $n"; ls "$n" 2>&1; echo; cat "$n/compatible" "$n/status" 2>&1 | tr "\0" " "; echo; done; tar cf - -C /proc/device-tree dsi@ff450000 2>/dev/null | gzip' > "$OUT/dsi-node.bin" 2>&1
run 'for d in /flash /boot /boot/firmware; do [ -d $d/pockette-spike ] && { echo "== $d"; ls -l $d/pockette-spike; cat $d/extlinux/extlinux.conf 2>&1; }; done; ls -l /flash/overlays /boot/overlays 2>&1 | head -20' > "$OUT/flash-state.txt" 2>&1
run 'for d in /flash /boot /boot/firmware; do [ -d $d/pockette-spike ] && cat $d/pockette-spike/report-boot*.txt && break; done' > "$OUT/reports-on-boot-partition.txt" 2>&1
ssh $O -O exit "$U@$IP" 2>/dev/null
echo "done: $OUT"; ls "$OUT"
