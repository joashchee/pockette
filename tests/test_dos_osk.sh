#!/bin/sh
# Tests r3_osk.h and r3_keymap.h, the DOS runtime's on-screen keyboard and keymap (docs/DOS-RUNTIME.md, "The on-screen keyboard"): the grid, the layers, what each key sends, the
# one-shot Ctl/Alt/Sft, wrap-around. Logic only, with a stand-in keyboard.h, on the host's C++ compiler; says nothing about the picture or about a unit.
# usage: sh tests/test_dos_osk.sh
HERE=$(cd "$(dirname "$0")" && pwd); R3="$HERE/../image/br2-external/package/dosbox-staging-pockette/r3"
CXX=${CXX:-c++}; command -v "$CXX" >/dev/null 2>&1 || { echo "SKIP no C++ compiler"; exit 0; }
W=$(mktemp -d "${TMPDIR:-/tmp}/osk.XXXXXX") || exit 1; trap 'rm -rf "$W"' EXIT
"$CXX" -std=c++17 -O1 -Wall -Wextra -Werror -I"$HERE/dos_osk" -I"$R3" -o "$W/t" "$HERE/dos_osk/test_osk.cpp" || { echo "FAIL compile"; exit 1; }
"$W/t" || exit 1
"$CXX" -std=c++17 -O1 -Wall -Wextra -Werror -I"$HERE/dos_osk" -I"$R3" -o "$W/k" "$HERE/dos_osk/test_keymap.cpp" || { echo "FAIL compile (keymap)"; exit 1; }
"$W/k"
