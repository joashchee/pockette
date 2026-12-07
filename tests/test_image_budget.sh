#!/bin/sh
# Tests tools/check-image-budget.py: the real defconfigs pass the allow-list, a package not listed fails, a size over budget fails.
# usage: sh tests/test_image_budget.sh
HERE=$(cd "$(dirname "$0")" && pwd); C="$HERE/../tools/check-image-budget.py"
W=$(mktemp -d "${TMPDIR:-/tmp}/pk-budget.XXXXXX") || exit 1; trap 'rm -rf "$W"' EXIT
fail=0; ok() { echo "ok   $1"; }; bad() { echo "FAIL $1"; fail=1; }
for c in stage1 dos; do
  if python3 "$C" --config $c >/dev/null; then ok "$c defconfig is within the allow-list"; else bad "$c defconfig is within the allow-list"; python3 "$C" --config $c; fi
done
cp "$HERE/../image/br2-external/configs/pockette_r36s_stage1_defconfig" "$W/d"; echo "BR2_PACKAGE_PYTHON3=y" >> "$W/d"
if python3 "$C" --config stage1 --defconfig "$W/d" | grep -q 'BR2_PACKAGE_PYTHON3 is on'; then ok "an unlisted package fails"; else bad "an unlisted package fails"; fi
cp "$HERE/../image/br2-external/configs/pockette_r36s_stage1_defconfig" "$W/d"; echo "BR2_PACKAGE_MESA3D=y" >> "$W/d"
if python3 "$C" --config stage1 --defconfig "$W/d" >/dev/null; then bad "a dos-only package fails in stage1"; else ok "a dos-only package fails in stage1"; fi
if python3 "$C" --config stage1 --size-bytes 39000000 >/dev/null; then ok "39 MB is within stage1's budget"; else bad "39 MB is within stage1's budget"; fi
if python3 "$C" --config stage1 --size-bytes 41000000 | grep -q 'over its 40 MB budget'; then ok "41 MB is over stage1's budget"; else bad "41 MB is over stage1's budget"; fi
mkdir -p "$W/t/usr/bin"; head -c 1000 /dev/zero > "$W/t/usr/bin/x"; ln -s x "$W/t/usr/bin/y"
if python3 "$C" --config stage1 --target "$W/t" | grep -q '(0.0 MB)'; then ok "a target tree is measured, links not counted"; else bad "a target tree is measured"; fi
[ $fail = 0 ] && echo "all passed" || echo "some FAILED"; exit $fail
