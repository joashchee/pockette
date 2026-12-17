#!/bin/bash
# Runs inside the container as `builder`. Env: BR_VERSION, BR_SHA256, CONFIG, JOBS (0: CPUs + 1). Mounts: /repo (read only), /build and /dl (volumes), /artifacts, /modules.tgz, /ntt, /nttplay, /playfont, /hydrolik, /nttfiles, /mididos and /launcher (optional).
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
[ -d /nttplay ] && export PK_NTTPLAY_DIR=/nttplay
[ -d /playfont ] && export PK_PLAYFONT_DIR=/playfont
[ -d /hydrolik ] && export PK_HYDROLIK_DIR=/hydrolik
[ -d /nttfiles ] && export PK_NTTFILES_DIR=/nttfiles
[ -d /mididos ] && export PK_MIDIDOS_DIR=/mididos
[ -d /launcher ] && export PK_LAUNCHER_DIR=/launcher
CONFIG=${CONFIG:-stage1}
OUTD=/build/out; [ "$CONFIG" = stage1 ] || OUTD=/build/out-$CONFIG
SUF=""; [ "$CONFIG" = stage1 ] || SUF=-$CONFIG
python3 /repo/tools/check-image-budget.py --config "$CONFIG"   # the allow-list (docs/PACKAGES.md), before any compile
make -C /build/src O=$OUTD pockette_r36s_${CONFIG}_defconfig
# the kernel is cut to this board (trim.fragment, in the defconfig). --full-kernel leaves it out: a change either way reconfigures the kernel
# below, and the full one's outputs get their own names
FULL=${FULL:-}; [ -z "$FULL" ] || SUF=$SUF-full
if [ -n "$FULL" ]; then
  sed -i '/^BR2_LINUX_KERNEL_CONFIG_FRAGMENT_FILES=/s# [^ "]*/trim\.fragment##' $OUTD/.config
  ! grep -q 'trim\.fragment' $OUTD/.config || { echo "--full-kernel: trim.fragment was not taken out"; exit 1; }
fi
TSUM=$([ -n "$FULL" ] || sha256sum "$BR2_EXTERNAL/board/r36s/trim.fragment" | cut -d' ' -f1)
TSTAMP=$OUTD/.pockette-trim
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
grep -q '^BR2_PACKAGE_POCKETTE_THEME=y' "$BR2_EXTERNAL/configs/pockette_r36s_${CONFIG}_defconfig" && make -C /build/src O=$OUTD pockette-theme-dirclean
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
# mididos comes from outside this tree: build it again when its sources, our package files or whether it was given have changed (every file
# under core and host/linux: core has folders since 2026-12-12, which a plain cat refused)
if grep -q '^BR2_PACKAGE_MIDIDOS_POCKETTE=y' "$BR2_EXTERNAL/configs/pockette_r36s_${CONFIG}_defconfig"; then
  MSUM=$( { cat "$BR2_EXTERNAL"/package/mididos-pockette/*; if [ -d /mididos ]; then cat /mididos/VERSION /mididos/Makefile; find /mididos/core /mididos/host/linux -type f -print0 | LC_ALL=C sort -z | xargs -0 cat; fi; } | sha256sum | cut -d' ' -f1)
  if [ "$(cat $OUTD/.pockette-mididos 2>/dev/null)" != "$MSUM" ]; then
    make -C /build/src O=$OUTD mididos-pockette-dirclean
    rm -rf $OUTD/target/usr/bin/mididos $OUTD/target/usr/lib/mididos $OUTD/target/usr/share/pockette/licences/mididos
    mkdir -p $OUTD && echo "$MSUM" > $OUTD/.pockette-mididos
  fi
fi
# nor Python when its module options change: the old build stayed, with no ssl or zlib (2026-12-16)
PYSUM=$(grep '^BR2_PACKAGE_PYTHON3' $OUTD/.config | sha256sum | cut -d' ' -f1)
if [ "$(cat $OUTD/.pockette-python 2>/dev/null)" != "$PYSUM" ]; then
  if ls -d $OUTD/build/python3-3* >/dev/null 2>&1; then echo "Python's options changed: python3-dirclean"; make -C /build/src O=$OUTD python3-dirclean; fi
  echo "$PYSUM" > $OUTD/.pockette-python
fi
# nor BusyBox when its fragment changes (taskset, 2026-12-11)
BB=$(ls -d $OUTD/build/busybox-[0-9]*/.stamp_configured 2>/dev/null | head -n 1 || true)
if [ -n "$BB" ] && [ "$BR2_EXTERNAL/board/r36s/busybox.fragment" -nt "$BB" ]; then echo "BusyBox's fragment changed: busybox-dirclean"; make -C /build/src O=$OUTD busybox-dirclean; fi
# Buildroot does not reconfigure a built kernel when its config or fragment changes (Panfrost as a module stayed built in, 2026-12-07): do it here
KST=$(ls -d $OUTD/build/linux-[0-9]*/.stamp_configured 2>/dev/null | head -n 1 || true)   # none in stage 1 (no kernel of its own)
if [ -n "$KST" ] && { [ "$(cat "$TSTAMP" 2>/dev/null)" != "$TSUM" ] || [ -n "$(find "$BR2_EXTERNAL/board/r36s/linux" -maxdepth 1 -type f -newer "$KST" 2>/dev/null)" ]; }; then
  echo "kernel config changed since the last build: linux-reconfigure"; make -C /build/src O=$OUTD BR2_DL_DIR=/dl BR2_JLEVEL="${JOBS:-0}" linux-reconfigure
  # and out-of-tree modules built against the old kernel are built again (Buildroot keeps them: mali_kbase stayed stale, 2026-12-07)
  grep -q '^BR2_PACKAGE_MALI_KBASE_POCKETTE=y' "$BR2_EXTERNAL/configs/pockette_r36s_${CONFIG}_defconfig" && make -C /build/src O=$OUTD mali-kbase-pockette-dirclean
fi
echo "$TSUM" > "$TSTAMP"
# Buildroot never removes a deselected package's files from an old target folder: DOSBox Staging (removed 2026-12-12) and its libraries stayed in the image. The
# target is made again, from the packages' installs (nothing is compiled again), the first time it is found to hold them
if [ -e $OUTD/target/usr/bin/dosbox ]; then
  echo "the target holds DOSBox Staging from an earlier build: making the target again"
  rm -rf $OUTD/target; find $OUTD/build -maxdepth 2 -name .stamp_target_installed -delete
fi
make -C /build/src O=$OUTD BR2_DL_DIR=/dl BR2_JLEVEL="${JOBS:-0}"
for m in SSL:_ssl ZLIB:zlib PYEXPAT:pyexpat UNICODEDATA:unicodedata; do   # the modules asked for are there
  grep -q "^BR2_PACKAGE_PYTHON3_${m%:*}=y" $OUTD/.config || continue
  ls $OUTD/target/usr/lib/python3*/lib-dynload/${m#*:}.* >/dev/null 2>&1 || { echo "Python's ${m#*:} module is not in the image"; exit 1; }
done
# the runtimes that are packages (split-runtimes.sh): made from the full tree, and the size budget is checked on the tree without them
SIZED=$OUTD/target
if grep -q 'split-runtimes\.sh' "$BR2_EXTERNAL/configs/pockette_r36s_${CONFIG}_defconfig"; then
  SPLIT=$BR2_EXTERNAL/board/r36s/split-runtimes.sh
  sh "$SPLIT" --debs $OUTD/target /artifacts/runtimes "$(cat /repo/VERSION)"
  SIZED=/build/slim-$CONFIG; rm -rf $SIZED; cp -al $OUTD/target $SIZED; sh "$SPLIT" $SIZED
fi
python3 /repo/tools/check-image-budget.py --config "$CONFIG" --target $SIZED   # and the size budget
[ "$SIZED" = $OUTD/target ] || rm -rf $SIZED
cp $OUTD/images/rootfs.ext4 /artifacts/rootfs$SUF.ext4
# mididos (GPL): a build from a local checkout leaves a mark that the release script refuses (the pinned build's source is in legal-info)
if [ -z "$FULL" ] && grep -q '^BR2_PACKAGE_MIDIDOS_POCKETTE=y' "$BR2_EXTERNAL/configs/pockette_r36s_${CONFIG}_defconfig"; then
  rm -f /artifacts/mididos-source.tar /artifacts/mididos-unpinned
  if [ -d /mididos ]; then touch /artifacts/mididos-unpinned; fi
fi
# our own kernel and device tree (stage 2): Image and the dtb, for BOOT
if [ -f $OUTD/images/Image ]; then
  # the kernel's size budget (docs/PACKAGES.md); the full kernel is about twice it
  [ -n "$FULL" ] || [ "$(stat -c %s $OUTD/images/Image)" -le 23000000 ] || { echo "budget: the kernel Image is over 23 MB"; exit 1; }
  # what the kernel was built with, for tools/check-kernel-trim.py
  KB=$(ls -d $OUTD/build/linux-[0-9]*/ | head -n 1)
  cp $KB/.config /artifacts/kernel$SUF.config; cp $KB/modules.builtin.modinfo /artifacts/kernel$SUF.modinfo; cp $KB/modules.order /artifacts/kernel$SUF.modules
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
  # a test tree that makes the second slot at boot the way Andre Renaud's 7.3 tree does (no vqmmc-supply; docs/DATA-CARD.md): `reflash.sh --tf2`,
  # or copy it over the dtb on BOOT. A test card only: every earlier boot-time try stopped the boot
  if [ -n "$DTC" ] && "$DTC" -I dtb -O dts -o $OUTD/tf2.dts $OUTD/images/rk3326-r36s.dtb 2>/dev/null \
     && awk -f "$BR2_EXTERNAL/board/r36s/tf2-in-tree.awk" $OUTD/tf2.dts > $OUTD/tf2b.dts 2>$OUTD/tf2.log && grep -q 'tf2-in-tree: done' $OUTD/tf2.log \
     && "$DTC" -I dts -O dtb -o /artifacts/rk3326-r36s$SUF-tf2.dtb $OUTD/tf2b.dts 2>/dev/null; then
    ( cd /artifacts && sha256sum rk3326-r36s$SUF-tf2.dtb >> kernel$SUF.sha256 )
  else echo "TF2-in-the-tree test dtb not made (no dtc, or no second-slot node)"; fi
fi
# our loader (stage 2b): u-boot-rockchip.bin goes at sector 64; built here, never written to a card by these scripts yet
if [ -f $OUTD/images/u-boot-rockchip.bin ]; then
  cp $OUTD/images/u-boot-rockchip.bin /artifacts/u-boot-rockchip$SUF.bin; cp $OUTD/images/rkbin-LICENSE /artifacts/rkbin-LICENSE
  ( cd /artifacts && sha256sum u-boot-rockchip$SUF.bin > u-boot$SUF.sha256 )
fi
# the source of the free software in this build (docs/SOURCE-OFFER.md), target sources only (no compilers or build tools). The graphics
# image's is large, so it is made with image/build.sh --legal; an older one is removed, as it would not match this build
LSUF=$SUF; [ "$CONFIG" = dos ] && LSUF=; [ "$CONFIG" = stage1 ] && LSUF=-stage1
[ -n "$FULL" ] || rm -f /artifacts/legal-info$LSUF.tgz
DEF=1; [ "$CONFIG" = dos ] && DEF=0; [ -z "$FULL" ] || DEF=0
if [ "${LEGAL:-$DEF}" = 1 ]; then
  rm -rf $OUTD/legal-info
  make -C /build/src O=$OUTD legal-info BR2_DL_DIR=/dl > /artifacts/legal-info$SUF.log 2>&1 || { tail -n 20 /artifacts/legal-info$SUF.log; echo "legal-info not made"; exit 1; }
  tar czf /artifacts/legal-info$LSUF.tgz --exclude=legal-info/host-sources -C $OUTD legal-info
  cp "$TAR" /artifacts/
fi
ls -l /artifacts
