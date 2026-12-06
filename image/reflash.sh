#!/bin/bash
# Reflashes ONLY the root file system (partition 2) of a card that already boots TreeOS, so the loader, kernel, device tree and boot.ini stay as they are.
# THIS ERASES partition 2 of the card you name (TreeOS's own root). To go back, flash the TreeOS image again.
# usage: image/reflash.sh /dev/diskN [--ssh-on] [--check] [--no-write]   (--check reports and writes nothing; --no-write skips the erase and does only the read-back, ssh-on and eject)      (look up N with `diskutil list`; it must be the SPARE card)
set -euo pipefail
DISK=${1:?usage: reflash.sh /dev/diskN [--ssh-on] [--check] [--no-write]}; SSH=0; CHECK=0; NOWRITE=0
for a in "${@:2}"; do case $a in --ssh-on) SSH=1;; --check) CHECK=1;; --no-write) NOWRITE=1;; *) echo "unknown option $a"; exit 1;; esac; done
IMG="$(cd "$(dirname "$0")/.." && pwd)/build-out/rootfs.ext4"
[ -f "$IMG" ] || { echo "no $IMG: run image/build.sh first"; exit 1; }
case $DISK in /dev/disk[0-9]*) ;; *) echo "give the whole disk, like /dev/disk4"; exit 1;; esac
N=${DISK#/dev/disk}; [[ $N =~ ^[0-9]+$ ]] || { echo "give the whole disk, like /dev/disk4"; exit 1; }
info() { diskutil info -plist "$1" | python3 -c "import plistlib,sys; d=plistlib.loads(sys.stdin.buffer.read()); print(d.get('$2',''))"; }
[ "$(info "$DISK" Internal)" = "False" ] || { echo "$DISK is an internal disk: refused"; exit 1; }
P1=${DISK}s1; P2=${DISK}s2
[ "$(info "$P1" FilesystemType)" = "msdos" ] && [ "$(info "$P1" VolumeName)" = "BOOT" ] || { echo "partition 1 of $DISK is not the FAT volume BOOT: this is not a TreeOS card"; exit 1; }
S2=$(info "$P2" Size); SZ=$(stat -f %z "$IMG")
[ -n "$S2" ] && [ "$SZ" -le "$S2" ] || { echo "image ($SZ bytes) does not fit partition 2 ($S2 bytes)"; exit 1; }
echo "Card $DISK: $(info "$DISK" MediaName), $(info "$DISK" Size) bytes."
diskutil list "$DISK"
[ "$CHECK" = 1 ] && { echo "check only: partition 1 is the FAT volume BOOT, partition 2 is $S2 bytes, the image is $SZ bytes. Nothing was written."; exit 0; }
if [ "$NOWRITE" != 1 ]; then
echo "This ERASES partition 2 ($P2) and writes $IMG ($SZ bytes) over it."
  read -r -p "Type the disk number ($N) to go on: " A; [ "$A" = "$N" ] || { echo "cancelled"; exit 1; }
  diskutil unmountDisk "$DISK" >/dev/null
  sudo dd if="$IMG" of="/dev/rdisk${N}s2" bs=4m
  sync
fi
WANT=$(shasum -a 256 "$IMG" | cut -d' ' -f1)
GOT=$(set +o pipefail; sudo dd if="/dev/rdisk${N}s2" bs=1m count=$(( (SZ + 1048575) / 1048576 )) 2>/dev/null | head -c "$SZ" | shasum -a 256 | cut -d' ' -f1)
[ "$WANT" = "$GOT" ] && echo "read-back OK ($WANT)" || { echo "READ-BACK FAILED"; exit 1; }
diskutil mount "$P1" >/dev/null 2>&1 || true
if [ "$SSH" = 1 ] && [ -d /Volumes/BOOT ]; then : > /Volumes/BOOT/ssh-on && echo "development switch ON (ssh-on written to BOOT)"; fi
diskutil eject "$DISK" >/dev/null && echo "ejected: put the card in the unit"
