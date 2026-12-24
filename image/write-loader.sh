#!/bin/bash
# Changes only the loader of a card that already starts an R36S: the U-Boot slot and the trust image (sectors 16384 to 32767). The first stage before
# them, BOOT, the system, the games and the data are not written. --restore puts TreeOS's back the same way.
# usage: image/write-loader.sh /dev/diskN [--restore]     (macOS; look up N with `diskutil list`; use the SPARE card)
#        image/write-loader.sh --file CARD.IMG [--restore]  (a card image instead of a card)
# From: build-out/loader/loader.bin (image/loader/build-loader.sh), or build-out/inputs/treeos-loader.bin with --restore. docs/CARD-IMAGE.md.
set -euo pipefail
OUT="${POCKETTE_OUT:-$(cd "$(dirname "$0")/.." && pwd)/build-out}"
PIN=${POCKETTE_LOADER_SHA256:-5b7cfe7194e9bbcfc26253bd195af6c6af18c87e76f84137fbf765c097aeefc1}   # TreeOS's, as image/make-card.sh
usage() { echo "usage: $0 /dev/diskN|--file CARD.IMG [--restore]" >&2; exit 2; }
DISK=; FILE=; RESTORE=0
while [ $# -gt 0 ]; do case $1 in --file) shift; FILE=${1:-};; --restore) RESTORE=1;; /dev/disk*) DISK=$1;; *) usage;; esac; shift; done
{ [ -n "$DISK" ] || [ -n "$FILE" ]; } && { [ -z "$DISK" ] || [ -z "$FILE" ]; } || usage
sum() { shasum -a 256 | cut -c1-64; }
W=$(mktemp -d "${TMPDIR:-/tmp}/pk-loader.XXXXXX"); trap 'rm -rf "$W"' EXIT
# both loaders as sectors 64 to 32767
if [ -s "$OUT/inputs/treeos-loader.bin" ]; then tail -c +32769 "$OUT/inputs/treeos-loader.bin" > "$W/treeos"; fi
if [ $RESTORE = 1 ]; then
  [ -s "$W/treeos" ] && [ "$(sum < "$W/treeos")" = "$PIN" ] || { echo "no pinned TreeOS loader in build-out/inputs (docs/CARD-IMAGE.md)"; exit 1; }
  NEW=$W/treeos; WHAT="TreeOS's loader"
else
  NEW=$OUT/loader/loader.bin; WHAT="Pockette's loader"
  [ -s "$NEW" ] && ( cd "$OUT/loader" && grep ' loader.bin$' SHA256SUMS | shasum -a 256 -c - >/dev/null 2>&1 ) || { echo "no good build-out/loader/loader.bin: run image/loader/build-loader.sh first"; exit 1; }
fi
[ "$(stat -f %z "$NEW" 2>/dev/null || stat -c %s "$NEW")" = 16744448 ] || { echo "the loader file has the wrong size"; exit 1; }
info() { diskutil info -plist "$1" | python3 -c "import plistlib,sys; d=plistlib.loads(sys.stdin.buffer.read()); print(d.get('$2',''))"; }
SUDO=
if [ -n "$DISK" ]; then
  N=${DISK#/dev/disk}; [[ $N =~ ^[0-9]+$ ]] || { echo "give the whole disk, like /dev/disk4"; exit 1; }
  [ "$(info "$DISK" Internal)" = False ] || { echo "$DISK is an internal disk: refused"; exit 1; }
  P1=${DISK}s1
  [ "$(info "$P1" FilesystemType)" = msdos ] && [ "$(info "$P1" VolumeName)" = BOOT ] || { echo "partition 1 of $DISK is not the FAT volume BOOT: refused"; exit 1; }
  OFF=$(info "$P1" PartitionMapPartitionOffset)
  [ -n "$OFF" ] && [ "$OFF" -ge 16777216 ] || { echo "partition 1 of $DISK starts inside the loader's room (${OFF:-unknown}): refused"; exit 1; }
  TO=/dev/rdisk$N; SUDO=sudo
  echo "Card $DISK: $(info "$DISK" MediaName), $(info "$DISK" Size) bytes."
  echo "This writes $WHAT to its sectors 16384 to 32767. Files on the card are not touched."
  read -r -p "Type the disk number ($N) to go on: " A; [ "$A" = "$N" ] || { echo "cancelled"; exit 1; }
  # Spotlight or Finder often holds a card for a few seconds: ask again, then say who has it. Never by force: a program may be writing
  for try in 1 2 3 4 5; do
    if diskutil unmountDisk "$DISK" >/dev/null 2>&1; then break; fi
    if [ $try = 5 ]; then
      echo "NOTHING WAS WRITTEN: $DISK is in use. These programs have files open on it (sudo may ask for your password):"
      for v in $(mount | sed -n "s#^\(/dev/disk${N}s[0-9]*\) on .*#\1#p"); do mount | grep "^$v on "; sudo lsof "$v" 2>/dev/null | awk 'NR > 1 { print "  " $1 " (" $2 ") " $NF }' | sort -u | head -8; done
      echo "Close them (a Terminal or Finder window inside the card counts), then run this again."; exit 1
    fi
    echo "The card is in use; trying again ($try of 4)..."; sleep 3
  done
else
  [ -s "$FILE" ] || { echo "no $FILE"; exit 1; }; TO=$FILE
fi
part() { $SUDO dd if="$TO" bs=1048576 skip="$1" count="$2" 2>/dev/null; }   # whole MiB: a raw disk takes nothing else
# the first stage must be the one both loaders share: DDR code and miniloader, 0x83000 bytes from sector 64
[ "$(part 0 1 | tail -c +32769 | head -c 536576 | sum)" = "$(head -c 536576 "$NEW" | sum)" ] || { echo "this card's first stage is not the one these loaders go behind: nothing was written"; exit 1; }
tail -c 8388608 "$NEW" > "$W/tail"
$SUDO dd if="$W/tail" of="$TO" bs=1048576 seek=8 conv=notrunc 2>/dev/null; sync
[ "$(part 8 8 | sum)" = "$(sum < "$W/tail")" ] || { echo "READ-BACK FAILED: write it again, or flash the card"; exit 1; }
echo "$WHAT is on ${DISK:-$FILE} and reads back the same."
[ -n "$DISK" ] || exit 0
for try in 1 2 3 4 5; do   # macOS mounts the card again after the write, and Spotlight starts reading it
  if diskutil eject "$DISK" >/dev/null 2>&1; then echo "ejected"; exit 0; fi
  sleep 3
done
echo "The loader is written, but the card is still in use: run  diskutil eject $DISK  before taking it out."
