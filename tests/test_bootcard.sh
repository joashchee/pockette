#!/bin/sh
# Tests pockette-bootcard (growing EASYROMS, docs/BOOT-CARD.md) for real: a card image on a loop device laid out like a boot card (BOOT, system,
# a small exFAT games partition with files, the data partition, free space), real sfdisk, partx, mkfs.exfat, mounts and copy. Runs itself in a
# privileged Debian container (Docker or Colima; exFAT through FUSE, as Colima's kernel has no exFAT); skips without Docker. Says nothing about
# the kernel's exFAT driver or a real R36S.
# usage: sh tests/test_bootcard.sh
HERE=$(cd "$(dirname "$0")" && pwd); REPO=$(cd "$HERE/.." && pwd)
if [ "${1:-}" != --inside ]; then
  docker info >/dev/null 2>&1 || { echo "SKIP Docker is not running"; exit 0; }
  exec docker run --rm --privileged -v "$REPO":/repo:ro debian:12-slim sh -c \
    'apt-get update -qq >/dev/null && apt-get install -y -qq procps fdisk util-linux exfatprogs exfat-fuse e2fsprogs >/dev/null 2>&1 && sh /repo/tests/test_bootcard.sh --inside'
fi
OV=/repo/image/br2-external/board/r36s/overlay
mount -t devtmpfs none /dev
# `mount -t exfat` finds its helper by this name
grep -qw exfat /proc/filesystems || ln -sf "$(command -v mount.exfat-fuse)" /sbin/mount.exfat
fail=0; chk() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; fail=1; fi; }
R=/t/root; mkdir -p $R/boot $R/run $R/proc /t/roms /t/m; echo "1.00 1.00" > $R/proc/uptime
LOOP=
settle() {   # a FUSE mount's daemon holds its device a moment after umount
  i=0; while pgrep -f mount.exfat >/dev/null 2>&1 && [ $i -lt 50 ]; do sleep 0.2; i=$((i+1)); done; }
# detached only once nothing holds it (a FUSE daemon still ending makes the kernel put the detach off, and the next card's partitions then
# vanish in the middle of a later step), and waited for until it is gone
detach() { [ -n "$LOOP" ] || return 0; settle; losetup -d "$LOOP" 2>/dev/null; i=0; while losetup "$LOOP" >/dev/null 2>&1 && [ $i -lt 50 ]; do sleep 0.2; i=$((i+1)); done; LOOP=; }
cleanup() { umount /t/roms /t/m $R/run/pockette/bootcard-* $R/data 2>/dev/null; detach; }
attach() { settle; LOOP=$(losetup -f --show -P /t/card.img); i=0; while [ ! -b ${LOOP}p4 ] && [ $i -lt 50 ]; do sleep 0.1; i=$((i+1)); done; }
trap cleanup EXIT
# In Docker's VM a loop partition's node can be missing for a moment after the card is made or attached again, and go again between a look and a
# use (the data on it is fine). So the command itself (mkfs, mount) is what is tried again, after asking the kernel to list the partitions.
again() {   # again CMD...: tried for 5 seconds; what is left is shown if it never works
  i=0; while [ $i -lt 25 ]; do "$@" >/t/again.log 2>&1 && return 0; partx -u $LOOP >/dev/null 2>&1; sleep 0.2; i=$((i+1)); done
  echo "DIAG $* failed:"; cat /t/again.log; ls -l ${LOOP}*; losetup -a; grep loop /proc/partitions; return 1; }
mount_p3() { again mount -t exfat "$@"; }   # mount_p3 MOUNT-ARGS...
# S04data as at boot. Run again only while e2fsck cannot open the partition (exit 8: the node was gone, as above), for 5 seconds at most;
# errors in the file system itself have other exit codes and still fail the checks
s04data() {
  n=0
  while :; do
    _o=$(PK_ROOT=$R PK_LIB=$OV/usr/lib/pockette PK_DATA_DISK=$LOOP sh $OV/etc/init.d/S04data 2>&1); echo "$_o"; n=$((n+1))
    case $_o in *"(exit 8)"*) [ $n -lt 10 ] || break; partx -u $LOOP >/dev/null 2>&1; sleep 0.5 ;; *) break ;; esac
  done
}
card() {   # card P4LABEL: a fresh 3 GB card, 300 MB of games partition, a 100 MB partition 4, the rest free
  cleanup; rm -rf $R/boot/* $R/run/*; rm -f /t/card.img; truncate -s 3G /t/card.img
  sfdisk -q /t/card.img <<EOF
label: dos
label-id: 0x1234abcd
start=32768, size=65536, type=c
start=98304, size=131072, type=83
start=229376, size=614400, type=7
start=843776, size=204800, type=83
EOF
  attach
  again mkfs.exfat -L EASYROMS ${LOOP}p3 || { echo "FAIL exFAT cannot be made here"; exit 1; }
  again mkfs.ext4 -q -F -L "$1" ${LOOP}p4 || { echo "FAIL ext4 cannot be made here"; exit 1; }
  mount_p3 ${LOOP}p3 /t/roms || { echo "FAIL exFAT cannot be mounted here"; exit 1; }
  mkdir -p "/t/roms/DOS/My Game" /t/roms/pockette/saves /t/roms/Empty
  dd if=/dev/urandom of="/t/roms/DOS/My Game/BIG.DAT" bs=1M count=60 2>/dev/null
  i=0; while [ $i -lt 50 ]; do echo "save $i" > "/t/roms/pockette/saves/s $i.sav"; i=$((i+1)); done
  echo hidden > /t/roms/.hidden
  (cd /t/roms && find . -type f -exec sha256sum {} + | sort -k2) > /t/before.sum
}
run() { PK_DATA_MB=${DATA_MB-0} PK_ROOT=$R PK_LIB=$OV/usr/lib/pockette PK_DISK=$LOOP PK_MOUNTS=/proc/mounts sh $OV/usr/bin/pockette-bootcard "$@"; }
part() { sfdisk --dump $LOOP | sed -n "s|^${LOOP}p$1 *:||p" | tr -d ' '; }
same() {   # the new EASYROMS holds what the old one did; when not, what differs is shown
  mount_p3 -o ro ${LOOP}p3 /t/m || return 1
  (cd /t/m && find . -type f -exec sha256sum {} + | sort -k2) > /t/after.sum; umount /t/m
  cmp -s /t/before.sum /t/after.sum && return 0
  echo "DIAG before $(wc -l < /t/before.sum) files, after $(wc -l < /t/after.sum):"; diff /t/before.sum /t/after.sum | head -n 8; return 1; }

card pkdata
P1=$(part 1); P2=$(part 2)
out=$(run plan); echo "$out"
chk "plan: can grow, from 300 MB to the rest of the card" "echo \"\$out\" | grep -q CAN=yes && echo \"\$out\" | grep -q NOW_MB=300 && echo \"\$out\" | grep -q NEW_MB=2660"
chk "grow without --yes does nothing" "! run grow && [ \"\$(part 3)\" = start=229376,size=614400,type=7 ]"
run grow --yes; rc=$?
cat $R/boot/pockette/bootcard-grow.log
chk "grow: succeeds" "[ $rc = 0 ]"
chk "partition 3 is the new one, from where partition 4 was to the end" "[ \"\$(part 3)\" = start=843776,size=5447680,type=7 ]"
chk "partition 4 is the old games space" "[ \"\$(part 4)\" = start=229376,size=614400,type=83 ]"
chk "BOOT and the system are unchanged, and the disk id" "[ \"\$(part 1)\" = $P1 ] && [ \"\$(part 2)\" = $P2 ] && sfdisk --dump $LOOP | grep -q 0x1234abcd"
chk "the old table was saved to BOOT" "grep -q 'start= *229376' $R/boot/pockette/partition-table-before-grow.txt"
chk "S04data is told to format partition 4" "grep -q '${LOOP}p4 229376 614400' $R/boot/pockette/data-partition.txt"
chk "before the restart, a second run says so" "run plan | grep -q 'restart the unit'"
# the restart
rm -rf $R/run/*; detach; attach
sed -i "s|^/dev/loop[0-9]*p4|${LOOP}p4|" $R/boot/pockette/data-partition.txt
chk "every file is on the new EASYROMS, byte for byte" same
chk "empty folders came too" "mount_p3 -o ro ${LOOP}p3 /t/m && [ -d /t/m/Empty ]; r=\$?; umount /t/m; [ \$r = 0 ]"
chk "the label is still EASYROMS" "[ \"\$(blkid -s LABEL -o value ${LOOP}p3)\" = EASYROMS ]"
s04data
chk "after the restart S04data makes partition 4 the data partition" "[ \"\$(blkid -s LABEL -o value ${LOOP}p4)\" = pkdata ]"
chk "it cannot be grown twice" "run plan | grep -q 'already been grown'"

# room for the data partition (a fresh card's 64 MB games space is not enough for /data)
card pkdata
chk "by default an eighth of a small card is kept for /data" "DATA_MB= run plan | grep -q NEW_MB=2590"
DATA_MB=500 run grow --yes; rc=$?
chk "with 500 MB kept: the new games partition starts that far on" "[ $rc = 0 ] && [ \"\$(part 3)\" = start=1253376,size=5038080,type=7 ] && [ \"\$(part 4)\" = start=229376,size=1024000,type=83 ]"
rm -rf $R/run/*; detach; attach
sed -i "s|^/dev/loop[0-9]*p4|${LOOP}p4|" $R/boot/pockette/data-partition.txt
chk "the games are all there" same
s04data
chk "and S04data makes the 500 MB data partition" "[ \"\$(blkid -s LABEL -o value ${LOOP}p4)\" = pkdata ] && [ \"\$(blockdev --getsize64 ${LOOP}p4)\" = 524288000 ]"

# a card's first start: no partition 4 yet (S04data waits), the menu grows, the next boot makes /data
card pkdata
sfdisk -q --delete $LOOP 4 >/dev/null 2>&1; umount /t/roms; detach; attach; mount_p3 ${LOOP}p3 /t/roms
chk "first start: the grow is due" "PK_AUTOGROW_MAX_MB=256 run auto"
PK_ROOT=$R PK_LIB=$OV/usr/lib/pockette PK_DATA_DISK=$LOOP PK_MOUNTS=/proc/mounts PK_BOOTCARD="sh $OV/usr/bin/pockette-bootcard" sh $OV/etc/init.d/S04data
chk "so S04data makes no data partition yet" "[ -z \"\$(part 4)\" ] && grep -q 'about to be grown' $R/boot/pockette/data-partition.log"
: > $R/boot/pockette/grow-first-boot-done
chk "once marked, it is not due again" "! run auto"
DATA_MB=500 run grow --yes; rc=$?
chk "a card with no partition 4 grows, keeping room for /data" "[ $rc = 0 ] && [ \"\$(part 3)\" = start=1253376,size=5038080,type=7 ] && [ \"\$(part 4)\" = start=229376,size=1024000,type=83 ]"
rm -rf $R/run/*; detach; attach
sed -i "s|^/dev/loop[0-9]*p4|${LOOP}p4|" $R/boot/pockette/data-partition.txt
chk "its games are all there" same
s04data
chk "and S04data then makes /data" "[ \"\$(blkid -s LABEL -o value ${LOOP}p4)\" = pkdata ]"

card somethingelse
chk "a partition 4 that is not ours is left alone" "! run grow --yes && [ \"\$(part 4)\" = start=843776,size=204800,type=83 ]"

card pkdata
exec 9> /t/roms/open-file
chk "EASYROMS in use: nothing is changed" "! run grow --yes && [ \"\$(part 4)\" = start=843776,size=204800,type=83 ]"
exec 9>&-; rm /t/roms/open-file

card pkdata
mkdir -p /t/bad; printf '#!/bin/sh\nexit 1\n' > /t/bad/cp; chmod +x /t/bad/cp
PATH=/t/bad:$PATH run grow --yes; rc=$?
chk "the copy fails: reported, partition 3 untouched and open again" "[ $rc != 0 ] && [ \"\$(part 3)\" = start=229376,size=614400,type=7 ] && grep -q ' /t/roms ' /proc/mounts"
run grow --yes; rc=$?
chk "run again after that: it grows" "[ $rc = 0 ] && [ \"\$(part 3)\" = start=843776,size=5447680,type=7 ]"
rm -rf $R/run/*; detach; attach
chk "and the files are right" same
exit $fail
