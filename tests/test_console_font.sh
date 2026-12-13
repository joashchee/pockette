#!/bin/sh
# The console's font (gen-console-font.py) is a PSF2 of 256 10x20 glyphs with a Unicode table, and the menu's fixed lines fit 64 cells.
HERE=$(cd "$(dirname "$0")" && pwd); REPO=$HERE/..
B=$REPO/image/br2-external
W=$(mktemp -d "${TMPDIR:-/tmp}/pk-font.XXXXXX") || exit 1; trap 'rm -rf "$W"' EXIT
fail=0; ok() { echo "ok   $1"; }; bad() { echo "FAIL $1"; fail=1; }
python3 "$B/board/r36s/gen-console-font.py" "$B/package/pockette-theme/theme/font/ansiapps-mono/ansiapps_cp437.lua" "$W/c.psf" || bad "generate"
python3 -I - "$W/c.psf" <<'P' && ok "PSF2, 256 glyphs of 10x20, A and the dash are in the table" || bad "the font"
import struct, sys
d = open(sys.argv[1], "rb").read()
magic, ver, head, flags, n, size, h, w = struct.unpack("<8I", d[:32])
assert (magic, ver, head, flags, n, size, h, w) == (0x864AB572, 0, 32, 1, 256, 40, 20, 10)
entries = d[32 + n * size:].split(b"\xff")[:-1]
assert len(entries) == 256
assert "A" in entries[65].decode() and "—" in entries[ord("-")].decode()
assert any(d[32 + 65 * size:32 + 66 * size])
P
long=$(cd "$B/board/r36s/overlay/usr" && awk 'match($0, /(echo|footer) "[^"$]*"/) { s = substr($0, RSTART, RLENGTH); sub(/^[a-z]+ "/, "", s); if (length(s) - 1 > 63) print FILENAME ":" FNR }' bin/pockette-menu lib/pockette/ui.sh)
[ -z "$long" ] && ok "no fixed line of the menu is over 63 cells" || bad "too long: $long"
exit $fail
