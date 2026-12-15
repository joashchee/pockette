#!/bin/sh
# Tests image/br2-external/board/r36s/usbhost-in-tree.awk on a small decompiled tree: the USB-C controller's dr_mode becomes host, nothing else
# changes, and a tree without the node is not reported as done. Says nothing about whether the port works that way on a unit.
HERE=$(cd "$(dirname "$0")" && pwd); A=$HERE/../image/br2-external/board/r36s/usbhost-in-tree.awk
W=$(mktemp -d "${TMPDIR:-/tmp}/pk-uh.XXXXXX") || exit 1; trap 'rm -rf "$W"' EXIT
fail=0; ok() { echo "ok   $1"; }; bad() { echo "FAIL $1"; fail=1; }
chk() { if eval "$2"; then ok "$1"; else bad "$1"; fi; }
printf '/ {\n\tusb@ff300000 {\n\t\tdr_mode = "otg";\n\t\tphys = <0x6f>;\n\t\tstatus = "okay";\n\t};\n\n\tusb@ff340000 {\n\t\tdr_mode = "otg";\n\t};\n};\n' > "$W/a.dts"
awk -f "$A" "$W/a.dts" > "$W/b.dts" 2> "$W/log"
chk "the awk says it changed the node" "grep -q 'usbhost-in-tree: done' $W/log"
chk "the USB-C controller is host only, its PHY kept" "sed -n '/usb@ff300000/,/};/p' $W/b.dts | grep -q 'dr_mode = \"host\"' && grep -q 'phys = <0x6f>' $W/b.dts"
chk "another controller untouched" "sed -n '/usb@ff340000/,/};/p' $W/b.dts | grep -q 'dr_mode = \"otg\"'"
sed '/usb@ff300000/,/};/d' "$W/a.dts" | awk -f "$A" > /dev/null 2> "$W/log2"
chk "a tree without the node: not reported as done" "! grep -q done $W/log2"
[ $fail = 0 ] && echo "all passed" || echo "SOME FAILED"
exit $fail
