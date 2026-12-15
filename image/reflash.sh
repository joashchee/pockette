#!/bin/bash
# Reflashes ONLY the root file system (partition 2) of a card that already boots TreeOS, so the loader, kernel, device tree and boot.ini stay as they are.
# THIS ERASES partition 2 of the card you name (TreeOS's own root). To go back, flash the TreeOS image again.
# Stage 2 (--stage2): also puts OUR kernel and device tree on BOOT under the names TreeOS's boot.ini loads (Image, rk3326-r36s-treeos.dtb), after keeping
# TreeOS's own once as Image.treeos and rk3326-r36s-treeos.dtb.treeos; --restore-kernel puts TreeOS's back (and writes nothing else).
# Graphics (--dos): the graphics image (rootfs-dos.ext4: Mesa, SDL2, the DOS runtime, the GPU switch) with its own build of our kernel, as --stage2 does.
# --full-kernel: with --stage2 or --dos, the outputs of image/build.sh --full-kernel (the untrimmed kernel and its own root file system).
# usage: image/reflash.sh /dev/diskN [--stage2|--dos] [--no-dmc|--tf2|--usbhost] [--ssh-on] [--check] [--no-write] [--restore-kernel] [--full-kernel]   (--check reports and writes nothing; --no-write skips the erase and does only the read-back, BOOT files and eject)      (look up N with `diskutil list`; it must be the SPARE card)
set -euo pipefail
DISK=${1:?usage: reflash.sh /dev/diskN [--stage2|--dos] [--no-dmc] [--ssh-on] [--check] [--no-write] [--restore-kernel]}; SSH=0; NODMC=0; CHECK=0; NOWRITE=0; STAGE2=0; RESTORE=0; KSUF=-stage2; FULL=
for a in "${@:2}"; do case $a in --ssh-on) SSH=1;; --check) CHECK=1;; --no-write) NOWRITE=1;; --stage2) STAGE2=1;; --dos) STAGE2=1; KSUF=-dos;; --restore-kernel) RESTORE=1;; --no-dmc) NODMC=1;; --tf2) NODMC=tf2;; --usbhost) NODMC=usbhost;; --full-kernel) FULL=-full;; *) echo "unknown option $a"; exit 1;; esac; done
[ -z "$FULL" ] || { [ "$STAGE2" = 1 ] && KSUF=$KSUF$FULL; } || { echo "--full-kernel needs --stage2 or --dos"; exit 1; }
OUTD="${POCKETTE_OUT:-$(cd "$(dirname "$0")/.." && pwd)/build-out}"   # POCKETTE_OUT: another build folder (a kept test image)
IMG="$OUTD/rootfs.ext4"; [ "$STAGE2" = 1 ] && IMG="$OUTD/rootfs$KSUF.ext4"
KIMG="$OUTD/Image$KSUF"; KDTB="$OUTD/rk3326-r36s$KSUF.dtb"; [ "$NODMC" = 1 ] && KDTB="$OUTD/rk3326-r36s$KSUF-nodmc.dtb"; [ "$NODMC" = tf2 ] && KDTB="$OUTD/rk3326-r36s$KSUF-tf2.dtb"; [ "$NODMC" = usbhost ] && KDTB="$OUTD/rk3326-r36s$KSUF-usbhost.dtb"   # --no-dmc: the tree with the DDR clock driver off (docs/MEMORY-CLOCK.md)
[ "$RESTORE" = 1 ] || [ -f "$IMG" ] || { echo "no $IMG: run image/build.sh first"; exit 1; }
[ "$STAGE2" = 0 ] || { [ -f "$KIMG" ] && [ -f "$KDTB" ]; } || { echo "no $KIMG or $KDTB: run image/build.sh --config ${KSUF#-} first"; exit 1; }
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
bootdir() { diskutil mount "$P1" >/dev/null 2>&1 || true; info "$P1" MountPoint; }
if [ "$RESTORE" = 1 ]; then
  B=$(bootdir); [ -n "$B" ] && [ -f "$B/Image.treeos" ] && [ -f "$B/rk3326-r36s-treeos.dtb.treeos" ] || { echo "no saved TreeOS kernel on BOOT: nothing to restore"; exit 1; }
  cp "$B/Image.treeos" "$B/Image" && cp "$B/rk3326-r36s-treeos.dtb.treeos" "$B/rk3326-r36s-treeos.dtb" && sync
  cmp -s "$B/Image.treeos" "$B/Image" && cmp -s "$B/rk3326-r36s-treeos.dtb.treeos" "$B/rk3326-r36s-treeos.dtb" && echo "TreeOS's kernel and dtb are back (the root file system is still Pockette's)" || { echo "RESTORE CHECK FAILED"; exit 1; }
  diskutil eject "$DISK" >/dev/null && echo "ejected"; exit 0
fi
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
B=$(bootdir)
[ -n "$B" ] && [ -d "$B" ] || { echo "BOOT did not mount: take the card out and in, then run again with --no-write"; exit 1; }
if [ "$STAGE2" = 1 ]; then
  # keep TreeOS's kernel once, so --restore-kernel can put it back
  [ -f "$B/Image.treeos" ] || cp "$B/Image" "$B/Image.treeos"
  [ -f "$B/rk3326-r36s-treeos.dtb.treeos" ] || cp "$B/rk3326-r36s-treeos.dtb" "$B/rk3326-r36s-treeos.dtb.treeos"
  cp "$KIMG" "$B/Image" && cp "$KDTB" "$B/rk3326-r36s-treeos.dtb" && sync
  cmp -s "$KIMG" "$B/Image" && cmp -s "$KDTB" "$B/rk3326-r36s-treeos.dtb" && echo "our kernel and dtb are on BOOT (TreeOS's kept as *.treeos)" || { echo "KERNEL COPY CHECK FAILED: run with --restore-kernel"; exit 1; }
  B_FREE=$(df -k "$B" | awk 'NR==2{print $4}'); echo "BOOT free: ${B_FREE} KB"
fi
if [ "$SSH" = 1 ]; then : > "$B/ssh-on" && echo "development switch ON (ssh-on written to BOOT)"; fi
diskutil eject "$DISK" >/dev/null && echo "ejected: put the card in the unit"
