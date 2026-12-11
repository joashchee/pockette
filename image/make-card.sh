#!/bin/sh
# image/make-card.sh [--config stage2|dos] [--out DIR] [--xz]
# Assembles a whole-card image from what image/build.sh made, so a card needs no other firmware underneath (stage 2b, docs/CARD-IMAGE.md):
#   sector 64       our loader, u-boot-rockchip.bin (from the stage2 build; it carries rkbin's DDR and BL31)
#   partition 1     FAT32 "BOOT", 256 MB: Image, rk3326-r36s.dtb (and the no-DDR-clock one), extlinux/extlinux.conf, rkbin's licence
#   partition 2     the root file system (ext4, read only once booted)
#   partition 3     exFAT "EASYROMS", 64 MB: the unit grows it to fill the card on its first start (docs/BOOT-CARD.md)
# The rest of the card is left free for the data partition (S04data) and the growth. Output: build-out/pockette-<version>-<config>-r36s.img
# (--xz: also compressed). Runs in a Debian container (Docker or Colima). NOT YET BOOTED ON A UNIT: our loader has never run on an R36S.
set -eu
HERE=$(cd "$(dirname "$0")" && pwd); REPO=$(cd "$HERE/.." && pwd)

if [ "${1:-}" = --inside ]; then   # inside the container: /in the build outputs, /o the result
  shift; CONFIG=$1; NAME=$2; XZ=$3
  W=$(mktemp -d); cd "$W"
  UBOOT=/in/u-boot-rockchip-stage2.bin
  for f in "$UBOOT" /in/rootfs-$CONFIG.ext4 /in/Image-$CONFIG /in/rk3326-r36s-$CONFIG.dtb /in/rkbin-LICENSE; do
    [ -s "$f" ] || { echo "make-card: no ${f#/in/} (run image/build.sh --config stage2 for the loader, and --config $CONFIG)" >&2; exit 1; }
  done
  MB=2048   # sectors in a MiB
  P1=$((16 * MB)); S1=$((256 * MB))
  RB=$(stat -c %s /in/rootfs-$CONFIG.ext4); P2=$((P1 + S1)); S2=$(( (RB + 1048575) / 1048576 * MB ))
  P3=$((P2 + S2)); S3=$((64 * MB))
  TOTAL=$((P3 + S3))
  UB=$(stat -c %s "$UBOOT")
  [ $((64 * 512 + UB)) -le $((P1 * 512)) ] || { echo "make-card: the loader ($UB bytes) would run into BOOT" >&2; exit 1; }
  truncate -s $((TOTAL * 512)) card.img
  printf 'label: dos\nunit: sectors\nstart=%s, size=%s, type=c, bootable\nstart=%s, size=%s, type=83\nstart=%s, size=%s, type=7\n' \
    $P1 $S1 $P2 $S2 $P3 $S3 | sfdisk -q card.img >/dev/null
  dd if="$UBOOT" of=card.img bs=512 seek=64 conv=notrunc status=none
  truncate -s $((S1 * 512)) boot.fat; mkfs.vfat -F 32 -n BOOT boot.fat >/dev/null
  cat > extlinux.conf <<CONF
default pockette
timeout 1

label pockette
  linux /Image
  fdt /rk3326-r36s.dtb
  append root=/dev/mmcblk0p2 rootfstype=ext4 rootwait rw quiet console=ttyS2,1500000 console=tty0
CONF
  export MTOOLS_SKIP_CHECK=1
  mmd -i boot.fat ::/extlinux ::/pockette
  mcopy -i boot.fat extlinux.conf ::/extlinux/extlinux.conf
  mcopy -i boot.fat /in/Image-$CONFIG ::/Image
  mcopy -i boot.fat /in/rk3326-r36s-$CONFIG.dtb ::/rk3326-r36s.dtb
  [ -s /in/rk3326-r36s-$CONFIG-nodmc.dtb ] && mcopy -i boot.fat /in/rk3326-r36s-$CONFIG-nodmc.dtb ::/rk3326-r36s-nodmc.dtb
  mcopy -i boot.fat /in/rkbin-LICENSE ::/pockette/rkbin-LICENSE
  dd if=boot.fat of=card.img bs=1M seek=$((P1 / MB)) conv=notrunc,sparse status=none
  dd if=/in/rootfs-$CONFIG.ext4 of=card.img bs=1M seek=$((P2 / MB)) conv=notrunc,sparse status=none
  truncate -s $((S3 * 512)) roms.exfat; mkfs.exfat -L EASYROMS roms.exfat >/dev/null
  dd if=roms.exfat of=card.img bs=1M seek=$((P3 / MB)) conv=notrunc status=none
  cp --sparse=always card.img /o/$NAME
  ( cd /o && sha256sum $NAME > $NAME.sha256 )
  if [ "$XZ" = 1 ]; then xz -T0 -6 -c /o/$NAME > /o/$NAME.xz; ( cd /o && sha256sum $NAME.xz > $NAME.xz.sha256 ); fi
  exit 0
fi

CONFIG=dos; OUT=$REPO/build-out; XZ=0
while [ $# -gt 0 ]; do case $1 in --config) shift; CONFIG=$1 ;; --out) shift; OUT=$1 ;; --xz) XZ=1 ;; *) echo "usage: $0 [--config stage2|dos] [--out DIR] [--xz]" >&2; exit 2 ;; esac; shift; done
case $CONFIG in stage2|dos) ;; *) echo "make-card: --config is stage2 or dos (stage 1 has no kernel of its own)" >&2; exit 2 ;; esac
docker info >/dev/null 2>&1 || { echo "make-card: Docker is not running" >&2; exit 1; }
NAME=pockette-$(cat "$REPO/VERSION")-$CONFIG-r36s.img
mkdir -p "$OUT"
docker run --rm -v "$REPO/image":/image:ro -v "$OUT":/in:ro -v "$OUT":/o debian:12-slim sh -c \
  'apt-get update -qq >/dev/null && apt-get install -y -qq fdisk dosfstools mtools exfatprogs xz-utils >/dev/null 2>&1 && sh /image/make-card.sh --inside "$@"' sh "$CONFIG" "$NAME" "$XZ"
echo "made: $OUT/$NAME"
