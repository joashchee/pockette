#!/bin/sh
# image/loader/build-loader.sh [--bl31 1.34|1.37]
# Builds the loader a release can carry (docs/CARD-IMAGE.md): mainline U-Boot from its published source, unpatched, in the vendor layout the
# R36S starts from, behind Rockchip's own DDR code, miniloader and BL31 (rkbin: fetched here, pinned, never committed).
# Output in build-out/loader/:
#   loader.bin          sectors 64 to 32767 of a card, for image/make-card.sh --loader pockette and image/write-loader.sh
#   u-boot.config, SHA256SUMS, rkbin-LICENSE
#   loader-source.tgz   what a release needs beside it: U-Boot's source, our files, the configuration, the licences
# --bl31: 1.34 (the default: the version every unit run so far had) or 1.37 (Rockchip's fix for panics when the memory clock changes; not run on a unit)
# Needs Docker. Buildroot's download volume keeps the archives between runs.
set -eu
HERE=$(cd "$(dirname "$0")" && pwd); REPO=$(cd "$HERE/../.." && pwd)
UBOOT=2026.01
UBOOT_SHA=b60d5865cefdbc75da8da4156c56c458e00de75a49b80c1a2e58a96e30ad0d54   # Buildroot's own hash for the tarball
RKBIN=3e288fe814e059dd06833495f845cab04ac20a5c                               # the commit of the pockette-rkbin package
RKBIN_SHA=db37f808d90033293e401b5db890aff37e2418a6af14bdfcd8e93ab98397edd8
BL31_134=11c6b64cf68b15575bba2de11c6b074018f0ab11                            # rkbin's commit that added BL31 v1.34
BL31_134_SHA=387aaee716a6753a9e6dd18c72b27783d125a294f6aa817531a5a6f340f16080

if [ "${1:-}" = --inside ]; then   # in the container, as its user: /repo and /dl/{uboot,pockette-rkbin}, /o the result
  BL31=$2; W=$(mktemp -d); cd "$W"
  get() {   # FILE URL SHA256: from the volume, or fetched into it
    [ -s "/dl/$1" ] || { mkdir -p "$(dirname "/dl/$1")"; wget -q -O "/dl/$1.part" "$2" && mv "/dl/$1.part" "/dl/$1"; }
    echo "$3  /dl/$1" | sha256sum -c --quiet - || { echo "build-loader: $1 is not the pinned file" >&2; exit 1; }
  }
  T=uboot/u-boot-$UBOOT.tar.bz2; R=pockette-rkbin/pockette-rkbin-$RKBIN.tar.gz; B=pockette-rkbin/rk3326_bl31_v1.34-$BL31_134.elf
  get $T "https://ftp.denx.de/pub/u-boot/u-boot-$UBOOT.tar.bz2" $UBOOT_SHA
  get $R "https://github.com/rockchip-linux/rkbin/archive/$RKBIN.tar.gz" $RKBIN_SHA
  mkdir rk src
  tar xzf /dl/$R -C rk --strip-components=1 --wildcards '*/bin/rk33/rk3326_*' '*/LICENSE'
  if [ "$BL31" = 1.34 ]; then
    get $B "https://raw.githubusercontent.com/rockchip-linux/rkbin/$BL31_134/bin/rk33/rk3326_bl31_v1.34.elf" $BL31_134_SHA
    ELF=/dl/$B
  else ELF=rk/bin/rk33/rk3326_bl31_v1.37.elf; fi
  tar xjf /dl/$T -C src --strip-components=1
  L=/repo/image/loader
  cp $L/rk3326-pockette.dts src/dts/upstream/src/arm64/rockchip/
  cp $L/rk3326-pockette-u-boot.dtsi src/arch/arm/dts/
  cp $L/pockette.env src/board/rockchip/evb_px30/
  export SOURCE_DATE_EPOCH=1767571200 KBUILD_BUILD_USER=pockette KBUILD_BUILD_HOST=pockette   # the same bytes every time
  cd src
  { make evb-px30_defconfig && ./scripts/kconfig/merge_config.sh -m .config $L/u-boot.fragment && make olddefconfig; } > ../log 2>&1 || { tail -30 ../log >&2; exit 1; }
  # merge_config only warns: a line of ours that did not get through stops the build ("is not set" may also be absent)
  bad=0
  while IFS= read -r l; do
    case $l in
      CONFIG_*=n|'# CONFIG_'*' is not set') k=${l#\# }; k=${k%% *}; if grep -q "^$k=" .config; then echo "build-loader: $k is set, and should not be" >&2; bad=1; fi ;;
      CONFIG_*) grep -qxF "$l" .config || { echo "build-loader: not in the final configuration: $l" >&2; bad=1; } ;;
    esac
  done < $L/u-boot.fragment
  [ $bad = 0 ] || exit 1
  # CONFIG_PYLIBFDT=: the PX30 always selects SPL, and SPL's image maker wants Python bindings; neither is used here, so they are not built
  { make -j"$(nproc)" CONFIG_PYLIBFDT= LOCALVERSION=-pockette u-boot-dtb.bin tools; } >> ../log 2>&1 || { tail -40 ../log >&2; exit 1; }
  cd ..
  python3 -I $L/pack-loader.py uboot src/u-boot-dtb.bin uboot.img
  python3 -I $L/pack-loader.py trust "$ELF" trust.img
  # the miniloader filled up to 512 KB, as older tools counted it: the first stage is then byte for byte the one every unit so far started with
  cp rk/bin/rk33/rk3326_miniloader_v1.40.bin mini.bin; truncate -s 524288 mini.bin
  src/tools/mkimage -n px30 -T rksd -d rk/bin/rk33/rk3326_ddr_333MHz_v2.12.bin:mini.bin idb.img > /dev/null
  [ "$(stat -c %s idb.img)" -le $(((16384 - 64) * 512)) ]
  truncate -s $(((32768 - 64) * 512)) loader.bin
  dd if=idb.img of=loader.bin conv=notrunc status=none
  dd if=uboot.img of=loader.bin bs=512 seek=$((16384 - 64)) conv=notrunc status=none
  dd if=trust.img of=loader.bin bs=512 seek=$((24576 - 64)) conv=notrunc status=none
  mkdir -p src-out/loader; cp $L/* src-out/loader/; cp /dl/$T src-out/; cp src/.config src-out/u-boot.config
  cp src/Licenses/gpl-2.0.txt src-out/U-Boot-GPL-2.0.txt; cp rk/LICENSE src-out/rkbin-LICENSE
  tar --sort=name --mtime=@$SOURCE_DATE_EPOCH --owner=0 --group=0 --numeric-owner -cf - -C src-out . | gzip -n > loader-source.tgz
  cp src/.config u-boot.config; cp rk/LICENSE rkbin-LICENSE
  sha256sum loader.bin u-boot.config rkbin-LICENSE loader-source.tgz > SHA256SUMS
  cp loader.bin u-boot.config rkbin-LICENSE loader-source.tgz SHA256SUMS /o/
  echo "U-Boot $UBOOT, BL31 v$BL31: $(stat -c %s src/u-boot-dtb.bin) bytes of U-Boot"
  rm -rf "$W"; exit 0
fi

BL31=1.34
while [ $# -gt 0 ]; do case $1 in --bl31) shift; BL31=${1:-} ;; *) echo "usage: $0 [--bl31 1.34|1.37]" >&2; exit 2 ;; esac; shift; done
case $BL31 in 1.34|1.37) ;; *) echo "build-loader: --bl31 is 1.34 or 1.37" >&2; exit 2 ;; esac
docker info >/dev/null 2>&1 || { echo "build-loader: Docker is not running" >&2; exit 1; }
OUT=${POCKETTE_LOADER_OUT:-$REPO/build-out/loader}; mkdir -p "$OUT"
docker run --rm -v "$REPO":/repo:ro -v pockette-br-dl:/dl -v "$OUT":/o "$(sh "$REPO/image/builder.sh")" sh /repo/image/loader/build-loader.sh --inside "$BL31"
echo "made: $OUT/loader.bin"
