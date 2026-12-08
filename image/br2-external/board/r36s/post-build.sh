#!/bin/sh
# Buildroot post-build: $1 is the target root. Adds the cue sounds, the report tool, the kernel modules (if given) and removes what a bare image does not need.
set -eu
T=$1
HERE=$(cd "$(dirname "$0")" && pwd)
REPO=$(cd "$HERE/../../../.." && pwd)
python3 "$HERE/gen-cues.py" "$T/usr/share/pockette/cues"
install -m 0644 "$HERE/modules.allow" "$T/etc/pockette-modules"
# the image's version, for the reports (it was never written before 0.0.7: their "image:" lines were empty)
printf '%s (%s)\n' "$(cat "$REPO/VERSION")" "${PK_CONFIG:-$(basename "$BASE_DIR" 2>/dev/null)}" > "$T/etc/pockette-version"
install -m 0755 "$REPO/tools/spike/pockette-spike-report" "$T/usr/bin/pockette-spike-report"
# no login prompts: the image has no getty (a development SSH switch is the only way in)
sed -i '/getty/d' "$T/etc/inittab" 2>/dev/null || true
# the modules of the kernel on the card, taken from a unit that boots it (PK_MODULES_TAR, never committed: they are the kernel's, GPL, local test only)
if [ -n "${PK_MODULES_TAR:-}" ] && [ -f "$PK_MODULES_TAR" ]; then
  tar xzf "$PK_MODULES_TAR" -C "$T"
elif [ ! -d "$T/lib/modules" ]; then echo "post-build: no PK_MODULES_TAR and no kernel of our own, so no kernel modules (no USB Ethernet)"; fi
# keep only the listed modules (and what they need), whichever kernel they came from (TreeOS's for stage 1, ours for stage 2)
for d in "$T"/lib/modules/*/; do [ -f "${d}modules.dep" ] && python3 "$HERE/select-modules.py" "${d%/}" "$HERE/modules.allow"; done
# Buildroot's own boot scripts are not ours: the image starts only the S* scripts of this overlay (S01base, S04data, S05modules, S06unit, S07gpu, S10sound, S12hotplug, S20devnet, S30firstrun, S90power).
# Dropbear in particular must NOT start by itself: SSH is the development switch (S20devnet), off unless /boot/ssh-on exists.
for f in "$T"/etc/init.d/S*; do
  case $(basename "$f") in S01base|S04data|S05modules|S06unit|S07gpu|S10sound|S12hotplug|S20devnet|S30firstrun|S90power) ;; *) rm -f "$f";; esac
done
mkdir -p "$T/boot" "$T/data"   # /data: the data partition's mount point (docs/DATA-PARTITION.md); the root is read-only at run time
# the graphics image (it has the runtimes): the benchmark games and r3i6nos's samples, built in so the Runtime check needs nothing on the card (docs/RUNTIMES.md)
if [ -d "$T/usr/lib/pockette-runtimes" ]; then
  rm -rf "$T/usr/share/pockette/games"; mkdir -p "$T/usr/share/pockette"
  cp -R "$REPO/tools/runtimes/games" "$T/usr/share/pockette/games"
else rm -f "$T/usr/bin/pockette-runtime-check"; fi
# bare bones: no docs, man pages, info, locales
rm -rf "$T/usr/share/man" "$T/usr/share/doc" "$T/usr/share/info" "$T/usr/share/locale" "$T/usr/share/bash-completion" 2>/dev/null || true
