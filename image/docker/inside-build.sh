#!/bin/bash
# Runs inside the container as `builder`. Env: BR_VERSION, BR_SHA256, CONFIG, JOBS (0: CPUs + 1). Mounts: /repo (read only), /build and /dl (volumes), /artifacts, /modules.tgz (optional).
set -euo pipefail
: "${BR_VERSION:?}" "${BR_SHA256:?}"
TAR=/dl/buildroot-$BR_VERSION.tar.xz
if [ ! -f "$TAR" ]; then wget -q -O "$TAR.part" "https://buildroot.org/downloads/buildroot-$BR_VERSION.tar.xz"; mv "$TAR.part" "$TAR"; fi
echo "$BR_SHA256  $TAR" | sha256sum -c -
[ -d /build/src ] || { mkdir -p /build/src && tar xf "$TAR" -C /build/src --strip-components=1; }
export BR2_EXTERNAL=/repo/image/br2-external
[ -f /modules.tgz ] && export PK_MODULES_TAR=/modules.tgz
CONFIG=${CONFIG:-stage1}
OUTD=/build/out; [ "$CONFIG" = stage1 ] || OUTD=/build/out-$CONFIG
SUF=""; [ "$CONFIG" = stage1 ] || SUF=-$CONFIG
python3 /repo/tools/check-image-budget.py --config "$CONFIG"   # the allow-list (docs/PACKAGES.md), before any compile
make -C /build/src O=$OUTD pockette_r36s_${CONFIG}_defconfig
make -C /build/src O=$OUTD BR2_DL_DIR=/dl BR2_JLEVEL="${JOBS:-0}"
python3 /repo/tools/check-image-budget.py --config "$CONFIG" --target $OUTD/target   # and the size budget
cp $OUTD/images/rootfs.ext4 /artifacts/rootfs$SUF.ext4
( cd /artifacts && sha256sum rootfs$SUF.ext4 > rootfs$SUF.ext4.sha256 )
# our own kernel and device tree (stage 2): Image and the dtb, for BOOT
if [ -f $OUTD/images/Image ]; then
  cp $OUTD/images/Image /artifacts/Image$SUF; cp $OUTD/images/rk3326-r36s.dtb /artifacts/rk3326-r36s$SUF.dtb
  ( cd /artifacts && sha256sum Image$SUF rk3326-r36s$SUF.dtb > kernel$SUF.sha256 )
fi
if [ "${LEGAL:-1}" = 1 ] && [ "$CONFIG" != dos ]; then make -C /build/src O=$OUTD legal-info BR2_DL_DIR=/dl >/dev/null 2>&1 && tar czf /artifacts/legal-info$SUF.tgz -C $OUTD legal-info || echo "legal-info not made"; fi
ls -l /artifacts
