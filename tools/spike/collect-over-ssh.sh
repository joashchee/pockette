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
O="-o ControlMaster=auto -o ControlPath=$CP -o ControlPersist=300 -o StrictHostKeyChecking=no -o LogLevel=ERROR -o PreferredAuthentications=password,keyboard-interactive -o PubkeyAuthentication=no -o NumberOfPasswordPrompts=1 -o UserKnownHostsFile=/dev/null"
# The login password comes from $PK_PASS, or is asked once (hidden). It feeds ssh and scp through SSH_ASKPASS, so nothing else is asked, and
# (when the user is not root, as on TreeOS) the commands run through sudo with the same password. Never stored; the defaults are public:
# ROCKNIX root/rocknix, TreeOS tree/tree. Use only on a trusted network.
PW=${PK_PASS:-}
if [ -z "$PW" ]; then
  printf "password for %s@%s: " "$U" "$IP" >&2; stty -echo 2>/dev/null; read -r PW; stty echo 2>/dev/null; echo >&2
fi
[ -n "$PW" ] || { echo "no password given (set PK_PASS or type it)"; exit 1; }
ASK="${TMPDIR:-/tmp}/pk-askpass-$$"; printf '#!/bin/sh\necho "$PK_PW"\n' > "$ASK"; chmod 700 "$ASK"
trap 'rm -f "$ASK"' EXIT
export PK_PW="$PW" SSH_ASKPASS="$ASK" SSH_ASKPASS_REQUIRE=force DISPLAY=${DISPLAY:-none}
# shellcheck disable=SC2086  # $O is a list of options
run() {
  if [ "$U" = root ]; then ssh $O "$U@$IP" "$@"
  else B=$(printf '%s' "$*" | base64 | tr -d '\n'); ssh $O "$U@$IP" "printf '%s\n' '$PW' | sudo -S -p '' sh -c \"\$(printf %s $B | base64 -d)\""; fi
}
echo "connecting to $U@$IP"; run true || { echo "cannot log in"; exit 1; }
# Dropbear (the image's SSH server) has no SFTP, so no scp: push the file through the connection itself.
# shellcheck disable=SC2086
ssh $O "$U@$IP" 'cat > /tmp/pockette-spike-report' < "$HERE/pockette-spike-report" || exit 1
run 'chmod +x /tmp/pockette-spike-report; /tmp/pockette-spike-report --no-cue 2>&1 | tail -3; cp /tmp/pockette-spike-report /usr/local/bin/ 2>/dev/null || cp /tmp/pockette-spike-report /storage/ 2>/dev/null; true'
run 'dmesg' > "$OUT/dmesg.txt" 2>&1
run 'cat /var/log/boot.log 2>&1; echo ----; journalctl -b --no-pager 2>&1 | tail -400' > "$OUT/boot-and-journal.txt"
run 'uname -a; cat /proc/cmdline; echo; for c in /sys/class/drm/*; do echo "== $c"; cat "$c/status" "$c/enabled" "$c/modes" 2>&1 | head -5; done; echo; ls -l /sys/class/backlight /sys/class/graphics 2>&1; cat /sys/class/backlight/*/brightness 2>&1; echo; lsmod 2>&1 | head -60; echo; ls /proc/device-tree/chosen 2>&1; ls /sys/kernel/config/device-tree 2>&1' > "$OUT/display-state.txt"
run 'for n in /proc/device-tree/dsi@ff450000 /proc/device-tree/dsi@ff450000/panel@0; do echo "== $n"; ls "$n" 2>&1; echo; cat "$n/compatible" "$n/status" 2>&1 | tr "\0" " "; echo; done; tar cf - -C /proc/device-tree dsi@ff450000 2>/dev/null | gzip' > "$OUT/dsi-node.bin" 2>&1
run 'for d in /flash /boot /boot/firmware; do [ -d $d/pockette-spike ] && { echo "== $d"; ls -l $d/pockette-spike; cat $d/extlinux/extlinux.conf 2>&1; }; done; ls -l /flash/overlays /boot/overlays 2>&1 | head -20' > "$OUT/flash-state.txt" 2>&1
run 'for d in /flash /boot /boot/firmware; do [ -d $d/pockette-spike ] && cat $d/pockette-spike/report-boot*.txt && break; done' > "$OUT/reports-on-boot-partition.txt" 2>&1
ssh $O -O exit "$U@$IP" 2>/dev/null
echo "done: $OUT"; ls "$OUT"
