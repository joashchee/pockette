#!/bin/sh
# The game runtimes that are opt-in packages, not part of the image (decided by the maintainer 2026-12-17; docs/RUNTIMES.md): LOVE 11.5 and 12.0
# and DOS stay built in. Buildroot builds them all; this takes each one's files out.
#   split-runtimes.sh ROOT                      remove them from ROOT (Buildroot's post-fakeroot script: the copy the image is made from)
#   split-runtimes.sh --debs ROOT OUT VERSION   write OUT/r36s-runtime-<name>.deb for each from the full tree (pockette-apps installs them)
# Their libraries stay in the image (about 0.4 MB that only they use), so card apps may rely on them.
set -eu
NAMES="solarus ags godot renpy pyxel"
paths() {   # paths NAME: what the package holds, relative to the root (globs allowed, no spaces)
  case $1 in
    solarus) echo "usr/bin/solarus-run usr/lib/libsolarus.so* usr/share/pockette/games/Solarus" ;;
    ags) echo "usr/lib/pockette-runtimes/ags usr/share/pockette/games/AGS" ;;
    godot) echo "usr/lib/pockette-runtimes/godot usr/share/pockette/games/Godot" ;;
    renpy) echo "usr/lib/pockette-runtimes/renpy usr/share/pockette/games/Renpy" ;;
    pyxel) echo "usr/lib/pockette-runtimes/pyxel usr/share/pockette/games/Pyxel" ;;
  esac
}
upstream() { case $1 in solarus) echo 1.6.5 ;; ags) echo 3.6.3.17 ;; godot) echo 3.6.3 ;; renpy) echo 8.3.4 ;; pyxel) echo 2.2.8 ;; esac; }
present() {   # present ROOT NAME: the engine's paths that are there
  ( cd "$1" && for p in $(paths "$2"); do if [ -e "$p" ] || [ -L "$p" ]; then echo "$p"; fi; done )
}
if [ "${1:-}" = --debs ]; then
  ROOT=$2; OUT=$3; VER=$4
  W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
  mkdir -p "$OUT"; rm -f "$OUT"/r36s-runtime-*.deb
  for n in $NAMES; do
    list=$(present "$ROOT" "$n")
    case $list in *usr/bin/*|*usr/lib/*) ;; *) echo "split-runtimes: $n is not in this build: no package"; continue ;; esac
    d=$W/$n; mkdir -p "$d/DEBIAN"
    for p in $list; do mkdir -p "$d/${p%/*}"; cp -a "$ROOT/$p" "$d/$p"; done
    printf 'Package: r36s-runtime-%s\nVersion: %s+pockette%s\nArchitecture: arm64\nMaintainer: ANSI Apps\nDescription: the %s runtime for Pockette %s\n' \
      "$n" "$(upstream "$n")" "$VER" "$n" "$VER" > "$d/DEBIAN/control"
    dpkg-deb --root-owner-group -Zxz -b "$d" "$OUT/r36s-runtime-$n.deb" > /dev/null
    echo "split-runtimes: r36s-runtime-$n.deb ($(du -sk "$d" | cut -f1) kB unpacked)"
  done
  exit 0
fi
ROOT=${1:?usage: $0 ROOT | --debs ROOT OUT VERSION}
for n in $NAMES; do for p in $(present "$ROOT" "$n"); do rm -rf "${ROOT:?}/$p"; done; done
