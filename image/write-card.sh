#!/bin/bash
# Writes a whole card image (image/make-card.sh) to a card and reads it back. THIS ERASES THE WHOLE CARD: games, settings, apps and reports
# (tools/keep-reports.sh first).
# usage: image/write-card.sh /dev/diskN CARD.IMG     (macOS; look up N with `diskutil list`; use the SPARE card)
#        image/write-card.sh --file FILE CARD.IMG    (a file instead of a card: tests)
# CARD.IMG.sha256 beside the image (image/make-card.sh writes it) must match. An internal disk, or one over 2.2 TB, is refused.
set -euo pipefail
usage() { echo "usage: $0 /dev/diskN|--file FILE CARD.IMG" >&2; exit 2; }
DISK=; FILE=
case ${1:-} in --file) FILE=${2:-}; shift;; /dev/disk*) DISK=$1;; *) usage;; esac
IMG=${2:-}; [ $# = 2 ] && [ -n "$IMG" ] && [ -n "$DISK$FILE" ] || usage
[ -s "$IMG" ] || { echo "no $IMG"; exit 1; }
[ -s "$IMG.sha256" ] || { echo "no $IMG.sha256 to check the image with"; exit 1; }
SZ=$(stat -f %z "$IMG" 2>/dev/null || stat -c %s "$IMG")
[ $((SZ % 1048576)) = 0 ] || { echo "$IMG is not whole megabytes: not a card image"; exit 1; }
sum() { shasum -a 256 | cut -c1-64; }
echo "Checking the image..."
WANT=$(cut -c1-64 "$IMG.sha256"); [ "$(sum < "$IMG")" = "$WANT" ] || { echo "the image does not match its .sha256: nothing was written"; exit 1; }
SUDO=; TO=$FILE
if [ -n "$DISK" ]; then
  N=${DISK#/dev/disk}; [[ $N =~ ^[0-9]+$ ]] || { echo "give the whole disk, like /dev/disk4"; exit 1; }
  info() { diskutil info -plist "$1" | python3 -c "import plistlib,sys; d=plistlib.loads(sys.stdin.buffer.read()); print(d.get('$2',''))"; }
  [ "$(info "$DISK" Internal)" = False ] && [ "$(info "$DISK" VirtualOrPhysical)" != Virtual ] || { echo "$DISK is an internal or virtual disk: refused"; exit 1; }
  CARD=$(info "$DISK" Size); [ -n "$CARD" ] && [ "$CARD" -ge "$SZ" ] && [ "$CARD" -le 2200000000000 ] || { echo "$DISK is too small for the image, or too big for a card (${CARD:-unknown} bytes): refused"; exit 1; }
  echo "Card $DISK: $(info "$DISK" MediaName), $CARD bytes. On it now:"; diskutil list "$DISK"
  echo "THIS ERASES EVERYTHING ON IT and writes $(basename "$IMG")."
  read -r -p "Type the disk number ($N) to go on: " A; [ "$A" = "$N" ] || { echo "cancelled"; exit 1; }
  for try in 1 2 3 4 5; do   # Spotlight or Finder often holds a card for a few seconds. Never by force: a program may be writing
    if diskutil unmountDisk "$DISK" >/dev/null 2>&1; then break; fi
    [ $try != 5 ] || { echo "NOTHING WAS WRITTEN: the card is in use. Close what has it open (a Finder or Terminal window counts), then run this again."; exit 1; }
    echo "The card is in use; trying again ($try of 4)..."; sleep 3
  done
  TO=/dev/rdisk$N; SUDO=sudo
fi
# The first MB (partition table and loader) goes on last: without a table macOS has nothing to mount. With one it mounts the card the moment a write ends
# and puts its own files on BOOT and EASYROMS, so a read-back never matched (2027-01-01). A card left half written has no table and starts nothing.
M=1048576; MB=$((SZ / M))
put() { $SUDO dd of="$TO" bs=$M conv=notrunc "$@" 2>/dev/null; }
same() { [ "$($SUDO dd if="$TO" bs=$M skip="$1" count="$2" 2>/dev/null | sum)" = "$(dd if="$IMG" bs=$M skip="$1" count="$2" 2>/dev/null | sum)" ]; }
bad() { echo "READ-BACK FAILED ($1): write it again; if it fails twice, use another card"; exit 1; }
echo "If macOS says the disk is not readable, click Ignore: that is right until the end."
echo "Writing $MB MB (Ctrl-T shows how far it is)..."
put if=/dev/zero count=1
put if="$IMG" skip=1 seek=1
sync
echo "Reading it back..."
same 1 $((MB - 1)) || bad "the card does not hold what was written; its partition table was left empty"
put if="$IMG" count=1
sync
same 0 1 || bad "the partition table and loader"
echo "$(basename "$IMG") is on ${DISK:-$FILE} and reads back the same."
[ -n "$DISK" ] || exit 0
for try in 1 2 3 4 5; do if diskutil eject "$DISK" >/dev/null 2>&1; then echo "ejected: the card can come out"; exit 0; fi; sleep 3; done
echo "The card is written, but still in use: run  diskutil eject $DISK  before taking it out."
