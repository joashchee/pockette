#!/bin/sh
# Buildroot post-build: $1 is the target root. Adds the cue sounds, the report tool, the kernel modules (if given) and removes what a bare image does not need.
set -eu
T=$1
HERE=$(cd "$(dirname "$0")" && pwd)
REPO=$(cd "$HERE/../../../.." && pwd)
python3 "$HERE/gen-cues.py" "$T/usr/share/pockette/cues"
install -m 0644 "$HERE/modules.allow" "$T/etc/pockette-modules"
install -m 0755 "$REPO/tools/spike/pockette-spike-report" "$T/usr/bin/pockette-spike-report"
# no login prompts: the image has no getty (a development SSH switch is the only way in)
sed -i '/getty/d' "$T/etc/inittab" 2>/dev/null || true
# the modules of the kernel on the card, taken from a unit that boots it (PK_MODULES_TAR, never committed: they are the kernel's, GPL, local test only)
if [ -n "${PK_MODULES_TAR:-}" ] && [ -f "$PK_MODULES_TAR" ]; then
  tar xzf "$PK_MODULES_TAR" -C "$T"
  for d in "$T"/lib/modules/*/; do python3 "$HERE/select-modules.py" "${d%/}" "$HERE/modules.allow"; done
else echo "post-build: no PK_MODULES_TAR, so no kernel modules (no USB Ethernet, no video decoder)"; fi
# Buildroot's own boot scripts are not ours: the image starts only the S* scripts of this overlay (S01base, S05modules, S10sound, S12hotplug, S20devnet, S30firstrun, S90power).
# Dropbear in particular must NOT start by itself: SSH is the development switch (S20devnet), off unless /boot/ssh-on exists.
for f in "$T"/etc/init.d/S*; do
  case $(basename "$f") in S01base|S05modules|S10sound|S12hotplug|S20devnet|S30firstrun|S90power) ;; *) rm -f "$f";; esac
done
mkdir -p "$T/boot"
# bare bones: no docs, man pages, info, locales
rm -rf "$T/usr/share/man" "$T/usr/share/doc" "$T/usr/share/info" "$T/usr/share/locale" "$T/usr/share/bash-completion" 2>/dev/null || true
