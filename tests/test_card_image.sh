#!/bin/sh
# Tests image/make-card.sh with small stand-in build outputs (random bytes), then reads the card image back: the partition table, the loader
# (TreeOS's pinned one with --loader treeos, stage 2b's with --own-loader; the default one is tests/test_loader.sh's), BOOT's files and boot.ini or extlinux.conf, the root file system byte for byte, an exFAT EASYROMS. Needs Docker (skips without). Says
# nothing about whether the loader boots a unit.
# usage: sh tests/test_card_image.sh
HERE=$(cd "$(dirname "$0")" && pwd); REPO=$(cd "$HERE/.." && pwd)
docker info >/dev/null 2>&1 || { echo "SKIP Docker is not running"; exit 0; }
W=$(mktemp -d "$REPO/build-out/.test-card.XXXXXX") || exit 1; trap 'rm -rf "$W"' EXIT   # under the repo: Docker's VM sees it
fail=0; ok() { echo "ok   $1"; }; bad() { echo "FAIL $1"; fail=1; }
chk() { if eval "$2"; then ok "$1"; else bad "$1"; fi; }
head -c 9000000 /dev/urandom > "$W/u-boot-rockchip-stage2.bin"
head -c 20000000 /dev/urandom > "$W/rootfs-dos.ext4"
head -c 3000000 /dev/urandom > "$W/Image-dos"
head -c 50000 /dev/urandom > "$W/rk3326-r36s-dos.dtb"
echo "rkbin licence" > "$W/rkbin-LICENSE"
chk "it makes the image" "sh '$REPO/image/make-card.sh' --own-loader --out '$W' --xz > '$W/log' 2>&1"
N=pockette-$(cat "$REPO/VERSION")-dos-r36s.img
chk "with its SHA-256 and the compressed copy" "[ -s '$W/$N' ] && [ -s '$W/$N.sha256' ] && [ -s '$W/$N.xz' ]"
docker run --rm -v "$W":/w:ro debian:12-slim sh -c '
  apt-get update -qq >/dev/null && apt-get install -y -qq fdisk mtools util-linux xz-utils >/dev/null 2>&1
  I=/w/'"$N"'; export MTOOLS_SKIP_CHECK=1
  sfdisk --dump $I | sed -n "s/^.*img[0-9] : /P /p" | tr -d " "
  echo "loader $(dd if=$I bs=512 skip=64 status=none | head -c 9000000 | sha256sum | cut -c1-64) $(sha256sum /w/u-boot-rockchip-stage2.bin | cut -c1-64)"
  echo "root $(dd if=$I bs=512 skip=557056 status=none | head -c 20000000 | sha256sum | cut -c1-64) $(sha256sum /w/rootfs-dos.ext4 | cut -c1-64)"
  mcopy -i $I@@16M ::/extlinux/extlinux.conf - 
  mcopy -i $I@@16M ::/Image /tmp/Image && cmp /tmp/Image /w/Image-dos && echo "kernel same"
  mcopy -i $I@@16M ::/rk3326-r36s.dtb /tmp/d && cmp /tmp/d /w/rk3326-r36s-dos.dtb && echo "dtb same"
  mcopy -i $I@@16M ::/pockette/rkbin-LICENSE -
  S=$(sfdisk --dump $I | sed -n "s/^.*img3 : start= *\([0-9]*\).*/\1/p")
  echo "p3 $(dd if=$I bs=512 skip=$S count=1 status=none | head -c 11 | tail -c 8)"
  echo "xz $(xz -dc $I.xz | sha256sum | cut -c1-64) $(sha256sum $I | cut -c1-64)"
' > "$W/read" 2>&1
sameline() { awk -v k="$1" '$1==k { exit !($2==$3 && length($2)==64) }' "$W/read" && grep -q "^$1 " "$W/read"; }
chk "three partitions: BOOT bootable FAT at 16 MB, root, exFAT" "grep -q '^Pstart=32768,size=524288,type=c,bootable' '$W/read' && grep -q '^Pstart=557056,.*type=83' '$W/read' && [ \$(grep -c '^Pstart' '$W/read') = 3 ]"
chk "the loader is at sector 64" "sameline loader"
chk "the root file system is byte for byte in partition 2" "sameline root"
chk "extlinux.conf loads our kernel and tree, root on partition 2" "grep -q 'linux /Image' '$W/read' && grep -q 'fdt /rk3326-r36s.dtb' '$W/read' && grep -q 'root=/dev/mmcblk0p2' '$W/read'"
chk "BOOT has the kernel, the tree and rkbin's licence" "grep -q '^kernel same' '$W/read' && grep -q '^dtb same' '$W/read' && grep -q '^rkbin licence' '$W/read'"
chk "partition 3 is exFAT" "grep -q '^p3 EXFAT' '$W/read'"
chk "the compressed copy unpacks to the same image" "sameline xz"
# TreeOS's: the pinned loader from sector 64 up to BOOT, boot.ini, a name a release refuses
mkdir -p "$W/inputs"; head -c 16777216 /dev/urandom > "$W/inputs/treeos-loader.bin"
chk "a loader that is not the pinned one is refused" "! sh '$REPO/image/make-card.sh' --loader treeos --out '$W' > '$W/log2' 2>&1 && grep -q 'not the pinned' '$W/log2'"
export POCKETTE_LOADER_SHA256=$(tail -c +32769 "$W/inputs/treeos-loader.bin" | shasum -a 256 | cut -c1-64)
chk "it makes the image with TreeOS's loader" "sh '$REPO/image/make-card.sh' --loader treeos --out '$W' > '$W/log2' 2>&1"
V=pockette-$(cat "$REPO/VERSION")-dos-r36s-treeosloader.img
docker run --rm -v "$W":/w:ro debian:12-slim sh -c '
  apt-get update -qq >/dev/null && apt-get install -y -qq mtools >/dev/null 2>&1
  I=/w/'"$V"'; export MTOOLS_SKIP_CHECK=1
  echo "loader $(dd if=$I bs=512 skip=64 count=32704 status=none | sha256sum | cut -c1-64) $(tail -c +32769 /w/inputs/treeos-loader.bin | sha256sum | cut -c1-64)"
  echo "head $(dd if=$I bs=512 skip=1 count=63 status=none | tr -d "\000" | wc -c)"
  mcopy -i $I@@16M ::/boot.ini -
  mcopy -i $I@@16M ::/rk3326-r36s-treeos.dtb /tmp/d && cmp /tmp/d /w/rk3326-r36s-dos.dtb && echo "dtb same"
' > "$W/read" 2>&1
chk "the pinned loader fills sector 64 to BOOT, and nothing of its partition table comes with it" "sameline loader && grep -q '^head 0' '$W/read'"
chk "boot.ini loads our kernel and tree, root on partition 2" "grep -q '^odroidgoa-uboot-config' '$W/read' && grep -q 'load mmc 1:1 \${loadaddr} Image' '$W/read' && grep -q 'rk3326-r36s-treeos.dtb' '$W/read' && grep -q 'root=/dev/mmcblk0p2' '$W/read' && grep -q '^dtb same' '$W/read'"
[ $fail = 0 ] && echo "ALL PASSED" || { cat "$W/log" "$W/read" | tail -20; echo "SOME FAILED"; }; exit $fail
