#!/bin/sh
# tools/r36s-image.sh: every kind has a definition and a tag that follows it. No Docker needed (--tag).
set -u
HERE=$(cd "$(dirname "$0")" && pwd); TOOLS=$HERE/../tools
W=$(mktemp -d "${TMPDIR:-/tmp}/pk-test-image.XXXXXX") || exit 1; trap 'rm -rf "$W"' EXIT
bad=0
check() { if [ "$2" = "$3" ]; then echo "ok   $1"; else echo "FAIL $1: '$2', expected '$3'"; bad=1; fi; }
tag() { bash "$1/r36s-image.sh" --tag "$2" 2>/dev/null; }
for k in build clean buildroot; do
  check "$k has a tag" "$(tag "$TOOLS" "$k" | grep -cE "^r36s-$k:[0-9a-f]{12}$")" 1
done
tag "$TOOLS" nope >/dev/null; check "an unknown kind is refused" $? 1
cp -R "$TOOLS/r36s-image.sh" "$TOOLS/build-image" "$W/"
before=$(tag "$W" clean); echo "RUN true" >> "$W/build-image/clean.Dockerfile"
check "a changed definition is a new tag" "$([ "$before" != "$(tag "$W" clean)" ] && echo yes)" yes
for p in pkg-config dpkg-dev file python3 libsdl2-dev binutils ca-certificates xz-utils nodejs git; do
  check "the build image has $p" "$(grep -cw -- "$p" "$TOOLS/build-image/build.Dockerfile" | grep -v '^0$' >/dev/null && echo yes)" yes
done
check "the clean image has no compiler" "$(grep -v '^#' "$TOOLS/build-image/clean.Dockerfile" | grep -cE 'gcc|build-essential')" 0
exit $bad
