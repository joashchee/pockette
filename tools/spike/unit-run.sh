#!/bin/sh
# Run one command on the unit over SSH and print its output (for the spike; sudo for a non-root user). The password comes from $PK_PASS
# (public defaults: ROCKNIX root/rocknix, TreeOS tree/tree; trusted network only). usage: PK_PASS=tree tools/spike/unit-run.sh <ip> <user> '<command>'
set -u
IP=${1:?usage: unit-run.sh <ip> <user> <command>}; U=${2:?user}; shift 2
PW=${PK_PASS:?set PK_PASS}
ASK="${TMPDIR:-/tmp}/pk-askpass-$$"; printf '#!/bin/sh\necho "$PK_PW"\n' > "$ASK"; chmod 700 "$ASK"; trap 'rm -f "$ASK"' EXIT
export PK_PW="$PW" SSH_ASKPASS="$ASK" SSH_ASKPASS_REQUIRE=force DISPLAY=${DISPLAY:-none}
O="-o StrictHostKeyChecking=accept-new -o PreferredAuthentications=password,keyboard-interactive -o PubkeyAuthentication=no -o NumberOfPasswordPrompts=1 -o UserKnownHostsFile=$HOME/.ssh/known_hosts_pockette -o ConnectTimeout=8"
B=$(printf '%s' "$*" | base64 | tr -d '\n')
if [ "$U" = root ]; then
  # shellcheck disable=SC2086
  ssh $O "$U@$IP" "sh -c \"\$(printf %s $B | base64 -d)\""
else
  # shellcheck disable=SC2086
  ssh $O "$U@$IP" "printf '%s\n' '$PW' | sudo -S -p '' sh -c \"\$(printf %s $B | base64 -d)\""
fi
