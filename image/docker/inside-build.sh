#!/bin/bash
# Runs inside the container as `builder`. Env: BR_VERSION, BR_SHA256. Mounts: /repo (read only), /build and /dl (volumes), /artifacts, /modules.tgz (optional).
set -euo pipefail
: "${BR_VERSION:?}" "${BR_SHA256:?}"
TAR=/dl/buildroot-$BR_VERSION.tar.xz
if [ ! -f "$TAR" ]; then wget -q -O "$TAR.part" "https://buildroot.org/downloads/buildroot-$BR_VERSION.tar.xz"; mv "$TAR.part" "$TAR"; fi
echo "$BR_SHA256  $TAR" | sha256sum -c -
[ -d /build/src ] || { mkdir -p /build/src && tar xf "$TAR" -C /build/src --strip-components=1; }
export BR2_EXTERNAL=/repo/image/br2-external
[ -f /modules.tgz ] && export PK_MODULES_TAR=/modules.tgz
make -C /build/src O=/build/out pockette_r36s_stage1_defconfig
make -C /build/src O=/build/out BR2_DL_DIR=/dl -j"$(nproc)"
cp /build/out/images/rootfs.ext4 /artifacts/rootfs.ext4
( cd /artifacts && sha256sum rootfs.ext4 > rootfs.ext4.sha256 )
make -C /build/src O=/build/out legal-info BR2_DL_DIR=/dl >/dev/null 2>&1 && tar czf /artifacts/legal-info.tgz -C /build/out legal-info || echo "legal-info not made"
ls -l /artifacts
