#!/bin/bash
# Runs inside the container as `builder`. Env: BR_VERSION, BR_SHA256, CONFIG, JOBS (0: CPUs + 1). Mounts: /repo (read only), /build and /dl (volumes), /artifacts, /modules.tgz, /ntt, /playfont, /nttfiles, /mididos and /launcher (optional).
set -euo pipefail
: "${BR_VERSION:?}" "${BR_SHA256:?}"
TAR=/dl/buildroot-$BR_VERSION.tar.xz
if [ ! -f "$TAR" ]; then wget -q -O "$TAR.part" "https://buildroot.org/downloads/buildroot-$BR_VERSION.tar.xz"; mv "$TAR.part" "$TAR"; fi
echo "$BR_SHA256  $TAR" | sha256sum -c -
[ -d /build/src ] || { mkdir -p /build/src && tar xf "$TAR" -C /build/src --strip-components=1; }
export BR2_EXTERNAL=/repo/image/br2-external
# Patches to Buildroot's own package files (buildroot-patches/*.patch): applied from pristine copies each run, so editing one is safe. A change to
# what is patched (or the first run after it) means the target folder holds files of the old build: it is emptied and every package installs again
# (a copy, not a compile), so nothing stale (libLLVM, clang after Mesa lost them) stays in the image.
PSUM=$(cat "$BR2_EXTERNAL"/buildroot-patches/*.patch 2>/dev/null | sha256sum | cut -d' ' -f1)
for pf in $(cd /build/src && grep -h '^+++ ' "$BR2_EXTERNAL"/buildroot-patches/*.patch 2>/dev/null | sed 's#^+++ b/##; s#\t.*##' | sort -u); do
  [ -f "/build/src/$pf.pristine" ] || cp "/build/src/$pf" "/build/src/$pf.pristine"; cp "/build/src/$pf.pristine" "/build/src/$pf"
done
for pf in "$BR2_EXTERNAL"/buildroot-patches/*.patch; do [ -f "$pf" ] && patch -p1 -d /build/src --no-backup-if-mismatch -s < "$pf"; done
PSTAMP=/build/src/.pockette-patched-$CONFIG
[ -f /modules.tgz ] && export PK_MODULES_TAR=/modules.tgz
[ -d /ntt ] && export PK_NTT_DIR=/ntt
[ -d /playfont ] && export PK_PLAYFONT_DIR=/playfont
[ -d /nttfiles ] && export PK_NTTFILES_DIR=/nttfiles
[ -d /mididos ] && export PK_MIDIDOS_DIR=/mididos
[ -d /launcher ] && export PK_LAUNCHER_DIR=/launcher
CONFIG=${CONFIG:-stage1}
OUTD=/build/out; [ "$CONFIG" = stage1 ] || OUTD=/build/out-$CONFIG
SUF=""; [ "$CONFIG" = stage1 ] || SUF=-$CONFIG
python3 /repo/tools/check-image-budget.py --config "$CONFIG"   # the allow-list (docs/PACKAGES.md), before any compile
make -C /build/src O=$OUTD pockette_r36s_${CONFIG}_defconfig
if [ "$(cat "$PSTAMP" 2>/dev/null)" != "$PSUM" ] && [ -d $OUTD/target ]; then
  echo "Buildroot patches changed: emptying the target folder so every package installs again"
  rm -rf $OUTD/target; find $OUTD/build -maxdepth 2 -name .stamp_target_installed -delete
  # and the packages whose files were patched build again: their old build (Mesa linked to libLLVM) would not match the new configuration
  for pk in $(grep -h '^+++ ' "$BR2_EXTERNAL"/buildroot-patches/*.patch | sed -n 's#^+++ b/package/\([^/]*\)/.*#\1#p' | sort -u); do
    make -C /build/src O=$OUTD $pk-dirclean
  done
fi
echo "$PSUM" > "$PSTAMP"
# U-Boot takes rkbin's files from the images folder, and Buildroot cannot be told our rkbin comes first: build it first
grep -q '^BR2_PACKAGE_POCKETTE_RKBIN=y' "$BR2_EXTERNAL/configs/pockette_r36s_${CONFIG}_defconfig" && make -C /build/src O=$OUTD BR2_DL_DIR=/dl pockette-rkbin
# our own programs live in this tree (SITE_METHOD local): Buildroot copies them once, so clean them to build what is checked out now
grep -q '^BR2_PACKAGE_POCKETTE_PONG=y' "$BR2_EXTERNAL/configs/pockette_r36s_${CONFIG}_defconfig" && make -C /build/src O=$OUTD pockette-pong-dirclean
grep -q '^BR2_PACKAGE_POCKETTE_PADKEYS=y' "$BR2_EXTERNAL/configs/pockette_r36s_${CONFIG}_defconfig" && make -C /build/src O=$OUTD pockette-padkeys-dirclean
# nor does it patch an already patched kernel again: a kernel patch added or changed since then (0007, 2026-12-08) means a clean kernel
KPT=$(ls -d $OUTD/build/linux-[0-9]*/.stamp_patched 2>/dev/null | head -n 1 || true)
if [ -n "$KPT" ] && [ -n "$(find "$BR2_EXTERNAL/board/r36s/linux/patches" -type f -newer "$KPT" 2>/dev/null)" ]; then
  echo "kernel patches changed since the kernel was patched: linux-dirclean"; make -C /build/src O=$OUTD linux-dirclean
  grep -q '^BR2_PACKAGE_MALI_KBASE_POCKETTE=y' "$BR2_EXTERNAL/configs/pockette_r36s_${CONFIG}_defconfig" && make -C /build/src O=$OUTD mali-kbase-pockette-dirclean
fi
# nor a package whose global patches (board/r36s/patches/<package>/, not the kernel's) changed since it was patched (SDL2's, 2026-12-09)
for d in "$BR2_EXTERNAL"/board/r36s/patches/*/; do
  p=$(basename "$d"); [ "$p" = linux ] && continue
  st=$(ls -d $OUTD/build/$p-[0-9]*/.stamp_patched 2>/dev/null | head -n 1 || true)
  if [ -n "$st" ] && [ -n "$(find "$d" -type f -newer "$st" 2>/dev/null)" ]; then echo "patches for $p changed: $p-dirclean"; make -C /build/src O=$OUTD $p-dirclean; fi
done
# a package whose own files (its .mk, hash, patches, Cargo.lock) are newer than its last install is built again: Buildroot keeps a build whose
# version name did not change (Pyxel and Godot went from PortMaster's binaries to source at the same version, 2026-12-09)
for p in pyxel-pockette godot-frt-pockette renpy-pockette solarus-pockette mali-kbase-pockette; do
  st=$(ls -d $OUTD/build/$p-[0-9]*/.stamp_extracted 2>/dev/null | head -n 1 || true)
  if [ -n "$st" ] && [ -n "$(find "$BR2_EXTERNAL/package/$p" -type f -newer "$st" 2>/dev/null)" ]; then echo "package files of $p changed: $p-dirclean"; make -C /build/src O=$OUTD $p-dirclean; fi
done
# Ren'Py's folder comes from outside this tree (build-out/renpy-runtime, tools/renpy-build): new again when its library is newer than the package's copy
RP=$(ls -d $OUTD/build/renpy-pockette-[0-9]*/.stamp_rsynced $OUTD/build/renpy-pockette-[0-9]*/.stamp_extracted 2>/dev/null | head -n 1 || true)
if [ -n "$RP" ] && [ -n "$(find /artifacts/renpy-runtime -name librenpython.so -newer "$RP" 2>/dev/null)" ]; then echo "Ren'Py's runtime changed: renpy-pockette-dirclean"; make -C /build/src O=$OUTD renpy-pockette-dirclean; fi
# DOSBox is patched from this package's own folder (r3/: pad.patch and the r3_* files copied in by a post-patch hook): Buildroot does not patch a patched tree
# again, so a change there (the on-screen keyboard and keymaps, 2026-12-09, were not in the first build after it) means a clean DOSBox
DB=$(ls -d $OUTD/build/dosbox-staging-pockette-[0-9a-f]*/.stamp_patched 2>/dev/null | head -n 1 || true)
if [ -n "$DB" ] && [ -n "$(find "$BR2_EXTERNAL/package/dosbox-staging-pockette" -type f -newer "$DB" 2>/dev/null)" ]; then
  echo "DOSBox's package files changed since it was patched: dosbox-staging-pockette-dirclean"; make -C /build/src O=$OUTD dosbox-staging-pockette-dirclean
fi
# mididos comes from outside this tree: build it again when its sources, our package files or whether it was given have changed
if grep -q '^BR2_PACKAGE_MIDIDOS_POCKETTE=y' "$BR2_EXTERNAL/configs/pockette_r36s_${CONFIG}_defconfig"; then
  MSUM=$( { cat "$BR2_EXTERNAL"/package/mididos-pockette/*; [ -d /mididos ] && cat /mididos/VERSION /mididos/Makefile /mididos/core/* /mididos/host/linux/*; } | sha256sum | cut -d' ' -f1)
  if [ "$(cat $OUTD/.pockette-mididos 2>/dev/null)" != "$MSUM" ]; then
    make -C /build/src O=$OUTD mididos-pockette-dirclean
    rm -rf $OUTD/target/usr/bin/mididos $OUTD/target/usr/lib/mididos $OUTD/target/usr/share/pockette/licences/mididos
    mkdir -p $OUTD && echo "$MSUM" > $OUTD/.pockette-mididos
  fi
fi
# nor BusyBox when its fragment changes (taskset, 2026-12-11)
BB=$(ls -d $OUTD/build/busybox-[0-9]*/.stamp_configured 2>/dev/null | head -n 1 || true)
if [ -n "$BB" ] && [ "$BR2_EXTERNAL/board/r36s/busybox.fragment" -nt "$BB" ]; then echo "BusyBox's fragment changed: busybox-dirclean"; make -C /build/src O=$OUTD busybox-dirclean; fi
# Buildroot does not reconfigure a built kernel when its config or fragment changes (Panfrost as a module stayed built in, 2026-12-07): do it here
KST=$(ls -d $OUTD/build/linux-[0-9]*/.stamp_configured 2>/dev/null | head -n 1 || true)   # none in stage 1 (no kernel of its own)
if [ -n "$KST" ] && [ -n "$(find "$BR2_EXTERNAL/board/r36s/linux" -maxdepth 1 -type f -newer "$KST" 2>/dev/null)" ]; then
  echo "kernel config changed since the last build: linux-reconfigure"; make -C /build/src O=$OUTD BR2_DL_DIR=/dl BR2_JLEVEL="${JOBS:-0}" linux-reconfigure
  # and out-of-tree modules built against the old kernel are built again (Buildroot keeps them: mali_kbase stayed stale, 2026-12-07)
  grep -q '^BR2_PACKAGE_MALI_KBASE_POCKETTE=y' "$BR2_EXTERNAL/configs/pockette_r36s_${CONFIG}_defconfig" && make -C /build/src O=$OUTD mali-kbase-pockette-dirclean
fi
make -C /build/src O=$OUTD BR2_DL_DIR=/dl BR2_JLEVEL="${JOBS:-0}"
python3 /repo/tools/check-image-budget.py --config "$CONFIG" --target $OUTD/target   # and the size budget
cp $OUTD/images/rootfs.ext4 /artifacts/rootfs$SUF.ext4
( cd /artifacts && sha256sum rootfs$SUF.ext4 > rootfs$SUF.ext4.sha256 )
# our own kernel and device tree (stage 2): Image and the dtb, for BOOT
if [ -f $OUTD/images/Image ]; then
  cp $OUTD/images/Image /artifacts/Image$SUF; cp $OUTD/images/rk3326-r36s.dtb /artifacts/rk3326-r36s$SUF.dtb
  ( cd /artifacts && sha256sum Image$SUF rk3326-r36s$SUF.dtb > kernel$SUF.sha256 )
  # the same tree with the DDR clock driver off (docs/MEMORY-CLOCK.md), for a unit that shows memory errors: `reflash.sh --no-dmc`, or copy it over the dtb on BOOT
  DTC=$(ls $OUTD/build/linux-[0-9]*/scripts/dtc/dtc $OUTD/host/bin/dtc 2>/dev/null | head -n 1 || true)
  if [ -n "$DTC" ] && "$DTC" -I dtb -O dts -o $OUTD/nodmc.dts $OUTD/images/rk3326-r36s.dtb 2>/dev/null \
     && awk '{print} /compatible = "rockchip,px30-dmc";/ {print "\t\tstatus = \"fail\";"}' $OUTD/nodmc.dts > $OUTD/nodmc2.dts \
     && [ "$(grep -c 'status = "fail";' $OUTD/nodmc2.dts)" -gt "$(grep -c 'status = "fail";' $OUTD/nodmc.dts)" ] \
     && "$DTC" -I dts -O dtb -o /artifacts/rk3326-r36s$SUF-nodmc.dtb $OUTD/nodmc2.dts 2>/dev/null; then
    ( cd /artifacts && sha256sum rk3326-r36s$SUF-nodmc.dtb >> kernel$SUF.sha256 )
  else echo "no-DDR-clock dtb not made (no dtc, or no dmc node)"; fi
fi
# our loader (stage 2b): u-boot-rockchip.bin goes at sector 64; built here, never written to a card by these scripts yet
if [ -f $OUTD/images/u-boot-rockchip.bin ]; then
  cp $OUTD/images/u-boot-rockchip.bin /artifacts/u-boot-rockchip$SUF.bin; cp $OUTD/images/rkbin-LICENSE /artifacts/rkbin-LICENSE
  ( cd /artifacts && sha256sum u-boot-rockchip$SUF.bin > u-boot$SUF.sha256 )
fi
if [ "${LEGAL:-1}" = 1 ] && [ "$CONFIG" != dos ]; then make -C /build/src O=$OUTD legal-info BR2_DL_DIR=/dl >/dev/null 2>&1 && tar czf /artifacts/legal-info$SUF.tgz -C $OUTD legal-info || echo "legal-info not made"; fi
ls -l /artifacts
