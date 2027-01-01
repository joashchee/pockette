#!/bin/sh
# pockette-apps against fake cards and hand-made .deb files (needs ar and bsdtar, or tar that is bsdtar). Not run on a unit.
set -u
HERE=$(cd "$(dirname "$0")" && pwd); OV=$HERE/../image/br2-external/board/r36s/overlay
W=$(mktemp -d "${TMPDIR:-/tmp}/pk-test-apps.XXXXXX") || exit 1; trap 'rm -rf "$W"' EXIT
R=$W/root; mkdir -p "$R/proc" "$R/roms/pockette" "$R/roms2/pockette" "$R/data" "$R/usr/share/pockette/builtin"
printf 'x %s exfat rw 0 0\ny %s exfat rw 0 0\n' "$R/roms" "$R/roms2" > "$R/proc/mounts"
TARB=${POCKETTE_BSDTAR:-bsdtar}
deb() {   # deb FILE PACKAGE VERSION ARCH [says]
  d=$W/build; rm -rf "$d"; mkdir -p "$d/c" "$d/d/usr/games"
  printf 'Package: r36s-%s\nVersion: %s\nArchitecture: %s\n' "$2" "$3" "$4" > "$d/c/control"
  printf '#!/bin/sh\necho %s\n' "${5:-$3}" > "$d/d/usr/games/$2"; chmod +x "$d/d/usr/games/$2"
  echo 2.0 > "$d/debian-binary"
  (cd "$d/c" && $TARB -czf ../control.tar.gz ./control) && (cd "$d/d" && $TARB -czf ../data.tar.gz .) || return 1
  rm -f "$1"; (cd "$d" && ar -rc "$1" debian-binary control.tar.gz data.tar.gz) 2>/dev/null
}
apps() { PK_ROOT=$R PK_LIB=$OV/usr/lib/pockette POCKETTE_BSDTAR=$TARB ${PK_SH:-sh} "$OV/usr/bin/pockette-apps" "$@" 2>>"$W/err"; }
bad=0; check() { if [ "$2" = "$3" ]; then echo "ok   $1"; else echo "FAIL $1: '$2', expected '$3'"; bad=1; fi; }
S=$R/roms/pockette/install; D=$R/roms2/pockette/install

apps pending; check "nothing to install" $? 1
check "the folders are made on both cards all the same" "$([ -d "$S" ] && [ -d "$D" ] && echo yes)" yes
apps pending; check "empty folders: nothing to do" $? 1
deb "$S/one_1.0.deb" one 1.0 arm64; deb "$S/bad.deb" bad 1.0 amd64; : > "$S/._one.deb"
apps pending; check "a new package is pending" $? 0
check "installed" "$(apps install)" "installed one 1.0"
check "listed" "$(apps list)" "$(printf 'one\t1.0\tone')"
check "runs" "$(sh "$(apps bin one)")" 1.0
apps pending; check "then nothing is pending" $? 1
deb "$D/one_1.10.deb" one 1.10 arm64
check "a higher version wins (1.10 over 1.0)" "$(apps install)" "installed one 1.10"
deb "$D/one_1.10.deb" one 1.2 arm64
check "the highest of the two cards" "$(apps install)" "installed one 1.2"
cp "$R/proc/mounts" "$W/mounts"; grep -v roms2 "$W/mounts" > "$R/proc/mounts"; mv "$R/roms2" "$W/card2"; mkdir "$R/roms2"; rm "$S/one_1.0.deb"
check "a card that is out removes nothing" "$(apps install | grep -c removed)" 0
rmdir "$R/roms2"; mv "$W/card2" "$R/roms2"; cp "$W/mounts" "$R/proc/mounts"; rm "$D/one_1.10.deb"
check "its file gone, its folder there: removed" "$(apps install)" "removed one"
echo 2.0 > "$R/usr/share/pockette/builtin/nttfiles.version"
deb "$S/nttfiles.deb" nttfiles 2.0 arm64
check "the image's own version is not installed again" "$(apps install)" ""
deb "$S/nttfiles.deb" nttfiles 2.1 arm64
check "a newer one than the image's is" "$(apps install)" "installed nttfiles 2.1"
check "and is the program to run" "$(sh "$(apps bin nttfiles)")" 2.1
echo 2.1 > "$R/usr/share/pockette/builtin/nttfiles.version"
apps bin nttfiles >/dev/null; check "an image that caught up runs its own" $? 1
echo junk > "$S/junk.deb"; apps install >/dev/null; check "a broken file is refused, said" "$(grep -c 'junk.deb' "$W/err" | grep -v '^0$' >/dev/null && echo yes)" yes

# the printed names (names.sh): the package's own, the NTT rule, its package name; a name that could break a list is not used
title() { PK_ROOT=$R; R=$PK_ROOT; . "$OV/usr/lib/pockette/names.sh"; pk_app_title "$1"; }
for p in nttpiano:NTT-Piano nttwave:NTT-Wave ntttrack:NTT-Tracker NTTFiles:NTT-Files nttfiles:NTT-Files fm1ntt:FM1-NTT ambientt:AmbieNTT nttplay:nttplay PlayFont:PlayFont myapp:myapp; do
  check "printed name of ${p%%:*}" "$(title "${p%%:*}")" "${p#*:}"
done
mkdir -p "$R/data/apps/myapp/usr/share/pockette"; printf 'My App 2\n' > "$R/data/apps/myapp/usr/share/pockette/name"
check "a package says its own name" "$(title myapp)" "My App 2"
printf 'a|b#c\n' > "$R/data/apps/myapp/usr/share/pockette/name"; check "a name with list signs is not used" "$(title myapp)" myapp
rm -rf "$R/data/apps/myapp"

# a command-line tool package: no menu item, its commands on PATH
tool() {   # tool FILE PACKAGE VERSION COMMAND
  d=$W/build; rm -rf "$d"; mkdir -p "$d/c" "$d/d/usr/bin" "$d/d/usr/share/pockette"
  printf 'Package: r36s-%s\nVersion: %s\nArchitecture: arm64\n' "$2" "$3" > "$d/c/control"
  printf '#!/bin/sh\necho tool %s\n' "$3" > "$d/d/usr/bin/$4"; chmod +x "$d/d/usr/bin/$4"; : > "$d/d/usr/share/pockette/tool"
  echo 2.0 > "$d/debian-binary"
  (cd "$d/c" && $TARB -czf ../control.tar.gz ./control) && (cd "$d/d" && $TARB -czf ../data.tar.gz .) || return 1
  rm -f "$1"; (cd "$d" && ar -rc "$1" debian-binary control.tar.gz data.tar.gz) 2>/dev/null
}
rm -f "$S"/*.deb "$D"/*.deb; apps install >/dev/null
tool "$S/hello.deb" hello 1.0 hello
check "a tool installs" "$(apps install)" "installed hello 1.0"
check "with no menu item" "$(apps list | grep -c '^hello')" 0
check "its command is linked" "$("$R/data/apps/.bin/hello")" "tool 1.0"
rm "$S/hello.deb"; apps install >/dev/null
check "removed, the link goes too" "$([ -e "$R/data/apps/.bin/hello" ] && echo there)" ""
exit $bad
