#!/bin/sh
# image/make-card.sh [--config stage2|dos] [--out DIR] [--xz] [--loader pockette|treeos] [--own-loader]
# Assembles a whole-card image from what image/build.sh made, so a card needs no other firmware underneath (docs/CARD-IMAGE.md):
#   sectors 64-32767  the loader: by default Pockette's, build-out/loader/loader.bin (image/loader/build-loader.sh: U-Boot 2026.01 from published
#                     source behind rkbin's DDR code, miniloader and BL31; it has started both units, 2027-01-01). --loader treeos takes TreeOS's
#                     (U-Boot 2017.09 in the same places) from build-out/inputs/treeos-loader.bin (the first 16 MiB of its image), pinned by
#                     SHA-256 and never committed, to compare. NOT FOR A RELEASE: its source is not published.
#                     --own-loader writes our U-Boot (u-boot-rockchip-stage2.bin) at sector 64 instead (stage 2b, not run on a unit)
#   partition 1       FAT32 "BOOT", 256 MB: Image, the device tree, boot.ini (TreeOS's loader reads it) and extlinux.conf (ours do)
#   partition 2       the root file system (ext4, read only once booted)
#   partition 3       exFAT "EASYROMS", 64 MB: the unit grows it to fill the card on its first start (docs/BOOT-CARD.md)
# The rest of the card is left free for the data partition (S04data) and the growth.
# Output: build-out/pockette-<version>-<config>-r36s-pocketteloader.img, -treeosloader.img with --loader treeos, no suffix with --own-loader (--xz: also compressed).
# Runs in a Debian container (Docker or Colima).
set -eu
HERE=$(cd "$(dirname "$0")" && pwd); REPO=$(cd "$HERE/.." && pwd)

if [ "${1:-}" = --inside ]; then   # inside the container: /in the build outputs, /o the result
  shift; CONFIG=$1; NAME=$2; XZ=$3; OWN=$4; LOADER=$5
  W=$(mktemp -d); cd "$W"
  if [ "$OWN" = 1 ]; then UBOOT=/in/u-boot-rockchip-stage2.bin; LIC=/in/rkbin-LICENSE
  elif [ "$LOADER" = pockette ]; then UBOOT=/in/loader/loader.bin; LIC=/in/loader/rkbin-LICENSE
  else UBOOT=/in/inputs/treeos-loader.bin; LIC=; fi
  [ -s "$UBOOT" ] || { [ "$OWN$LOADER" != 0pockette ] || { echo "make-card: no loader/loader.bin: run image/loader/build-loader.sh first" >&2; exit 1; }
    [ "$OWN" = 1 ] || echo "make-card: take the loader from TreeOS's image first: gunzip -c treeos-preview-0.1.3-r36s-20261121.img.gz | head -c 16777216 > build-out/inputs/treeos-loader.bin" >&2; }
  for f in "$UBOOT" /in/rootfs-$CONFIG.ext4 /in/Image-$CONFIG /in/rk3326-r36s-$CONFIG.dtb $LIC; do
    [ -s "$f" ] || { echo "make-card: no ${f#/in/} (run image/build.sh --config stage2 for the loader, and --config $CONFIG)" >&2; exit 1; }
  done
  MB=2048   # sectors in a MiB
  P1=$((16 * MB)); S1=$((256 * MB))
  RB=$(stat -c %s /in/rootfs-$CONFIG.ext4); P2=$((P1 + S1)); S2=$(( (RB + 1048575) / 1048576 * MB ))
  P3=$((P2 + S2)); S3=$((64 * MB))
  TOTAL=$((P3 + S3))
  UB=$(stat -c %s "$UBOOT")
  if [ "$OWN" = 1 ]; then
    [ $((64 * 512 + UB)) -le $((P1 * 512)) ] || { echo "make-card: the loader ($UB bytes) would run into BOOT" >&2; exit 1; }
  elif [ "$LOADER" = pockette ]; then   # sectors 64 to the start of BOOT, as build-loader.sh wrote it
    [ "$UB" = $(((P1 - 64) * 512)) ] && ( cd /in/loader && sha256sum -c --quiet --ignore-missing SHA256SUMS ) || { echo "make-card: loader/loader.bin is not what its SHA256SUMS says" >&2; exit 1; }
  else   # the pinned loader: sector 64 to the start of BOOT (sectors 0 to 63 hold the other card's partition table)
    PIN=${POCKETTE_LOADER_SHA256:-5b7cfe7194e9bbcfc26253bd195af6c6af18c87e76f84137fbf765c097aeefc1}
    [ "$UB" = $((P1 * 512)) ] && [ "$(tail -c +32769 "$UBOOT" | sha256sum | cut -c1-64)" = "$PIN" ] || { echo "make-card: ${UBOOT#/in/} is not the pinned TreeOS loader" >&2; exit 1; }
  fi
  truncate -s $((TOTAL * 512)) card.img
  printf 'label: dos\nunit: sectors\nstart=%s, size=%s, type=c, bootable\nstart=%s, size=%s, type=83\nstart=%s, size=%s, type=7\n' \
    $P1 $S1 $P2 $S2 $P3 $S3 | sfdisk -q card.img >/dev/null
  if [ "$OWN$LOADER" != 0treeos ]; then dd if="$UBOOT" of=card.img bs=512 seek=64 conv=notrunc status=none
  else dd if="$UBOOT" of=card.img bs=512 skip=64 seek=64 count=$((P1 - 64)) conv=notrunc status=none; fi
  truncate -s $((S1 * 512)) boot.fat; mkfs.vfat -F 32 -n BOOT boot.fat >/dev/null
  export MTOOLS_SKIP_CHECK=1
  mmd -i boot.fat ::/pockette
  mcopy -i boot.fat /in/Image-$CONFIG ::/Image
  if [ "$OWN" = 1 ]; then
    cat > extlinux.conf <<CONF
default pockette
timeout 1

label pockette
  linux /Image
  fdt /rk3326-r36s.dtb
  append root=/dev/mmcblk0p2 rootfstype=ext4 rootwait rw quiet console=ttyS2,1500000 console=tty0
CONF
    mmd -i boot.fat ::/extlinux
    mcopy -i boot.fat extlinux.conf ::/extlinux/extlinux.conf
    DTB=rk3326-r36s
  else   # boot.ini as the cards that ran on the unit have it; the dtb keeps the name image/reflash.sh writes
    DTB=rk3326-r36s-treeos
    cat > boot.ini <<CONF
odroidgoa-uboot-config

setenv bootargs "root=/dev/mmcblk0p2 rootwait rw fsck.repair=yes net.ifnames=0 console=tty0 loglevel=7"
setenv loadaddr "0x02000000"
setenv dtb_loadaddr "0x01f00000"
load mmc 1:1 \${loadaddr} Image
load mmc 1:1 \${dtb_loadaddr} $DTB.dtb
booti \${loadaddr} - \${dtb_loadaddr}
CONF
    mcopy -i boot.fat boot.ini ::/boot.ini
    # the same for a loader of ours, so a card's loader can be changed alone (image/write-loader.sh); ${pk_loader} is the loader's own word for itself
    cat > extlinux.conf <<CONF
default pockette
prompt 0

label pockette
  linux /Image
  fdt /$DTB.dtb
  append root=/dev/mmcblk0p2 rootwait rw fsck.repair=yes net.ifnames=0 console=tty0 loglevel=7 \${pk_loader}
CONF
    mmd -i boot.fat ::/extlinux; mcopy -i boot.fat extlinux.conf ::/extlinux/extlinux.conf
  fi
  [ -z "$LIC" ] || mcopy -i boot.fat "$LIC" ::/pockette/rkbin-LICENSE
  mcopy -i boot.fat /in/rk3326-r36s-$CONFIG.dtb ::/$DTB.dtb
  [ -s /in/rk3326-r36s-$CONFIG-nodmc.dtb ] && mcopy -i boot.fat /in/rk3326-r36s-$CONFIG-nodmc.dtb ::/$DTB-nodmc.dtb
  [ -s /in/rk3326-r36s-$CONFIG-tf2.dtb ] && mcopy -i boot.fat /in/rk3326-r36s-$CONFIG-tf2.dtb ::/$DTB-tf2.dtb
  dd if=boot.fat of=card.img bs=1M seek=$((P1 / MB)) conv=notrunc,sparse status=none
  dd if=/in/rootfs-$CONFIG.ext4 of=card.img bs=1M seek=$((P2 / MB)) conv=notrunc,sparse status=none
  truncate -s $((S3 * 512)) roms.exfat; mkfs.exfat -L EASYROMS roms.exfat >/dev/null
  dd if=roms.exfat of=card.img bs=1M seek=$((P3 / MB)) conv=notrunc status=none
  cp --sparse=always card.img /o/$NAME
  ( cd /o && sha256sum $NAME > $NAME.sha256 )
  if [ "$XZ" = 1 ]; then xz -T0 -6 -c /o/$NAME > /o/$NAME.xz; ( cd /o && sha256sum $NAME.xz > $NAME.xz.sha256 ); fi
  exit 0
fi

CONFIG=dos; OUT=$REPO/build-out; XZ=0; OWN=0; LOADER=pockette
while [ $# -gt 0 ]; do case $1 in --config) shift; CONFIG=$1 ;; --out) shift; OUT=$1 ;; --xz) XZ=1 ;; --own-loader) OWN=1 ;; --loader) shift; LOADER=${1:-} ;; *) echo "usage: $0 [--config stage2|dos] [--out DIR] [--xz] [--loader pockette|treeos] [--own-loader]" >&2; exit 2 ;; esac; shift; done
case $CONFIG in stage2|dos) ;; *) echo "make-card: --config is stage2 or dos (stage 1 has no kernel of its own)" >&2; exit 2 ;; esac
case $LOADER in treeos|pockette) ;; *) echo "make-card: --loader is treeos or pockette" >&2; exit 2 ;; esac
docker info >/dev/null 2>&1 || { echo "make-card: Docker is not running" >&2; exit 1; }
SUF=-${LOADER}loader; [ "$OWN" = 1 ] && SUF=
NAME=pockette-$(cat "$REPO/VERSION")-$CONFIG-r36s$SUF.img
mkdir -p "$OUT"
docker run --rm -e POCKETTE_LOADER_SHA256 -v "$REPO/image":/image:ro -v "$OUT":/in:ro -v "$OUT":/o debian:12-slim sh -c \
  'apt-get update -qq >/dev/null && apt-get install -y -qq fdisk dosfstools mtools exfatprogs xz-utils >/dev/null 2>&1 && sh /image/make-card.sh --inside "$@"' sh "$CONFIG" "$NAME" "$XZ" "$OWN" "$LOADER"
echo "made: $OUT/$NAME"
