#!/bin/bash
# image/write-card.sh on files: what it writes, and what it refuses. No card is touched. usage: bash tests/test_write_card.sh
set -u
REPO=$(cd "$(dirname "$0")/.." && pwd); W=$(mktemp -d "${TMPDIR:-/tmp}/pk-wc.XXXXXX"); trap 'rm -rf "$W"' EXIT; F=0
chk() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; F=1; fi; }
run() { "$REPO/image/write-card.sh" "$@" > "$W/log" 2>&1 < /dev/null; }
dd if=/dev/urandom of="$W/a.img" bs=1048576 count=6 2>/dev/null; ( cd "$W" && shasum -a 256 a.img > a.img.sha256 )
dd if=/dev/urandom of="$W/card" bs=1048576 count=9 2>/dev/null; cp "$W/card" "$W/was"
chk "the image is written and read back" "run --file '$W/card' '$W/a.img' && grep -q 'reads back the same' '$W/log' && cmp -s -n 6291456 '$W/a.img' '$W/card'"
chk "what lies behind it is left alone" "[ \"\$(tail -c 3145728 '$W/card' | shasum)\" = \"\$(tail -c 3145728 '$W/was' | shasum)\" ]"
cp "$W/was" "$W/card"; printf x | dd of="$W/a.img" bs=1 seek=99 conv=notrunc 2>/dev/null; printf y | dd of="$W/a.img" bs=1 seek=100 conv=notrunc 2>/dev/null
chk "an image that does not match its checksum is refused, nothing written" "! run --file '$W/card' '$W/a.img' && cmp -s '$W/card' '$W/was'"
rm "$W/a.img.sha256"; chk "no checksum is refused" "! run --file '$W/card' '$W/a.img' && cmp -s '$W/card' '$W/was'"
chk "a partition in place of a disk, and no image, are refused" "! run /dev/disk4s1 '$W/a.img' && ! run /dev/disk4"
# a dd that, as macOS does, puts something on the card after a write: only once the card has a table (mac), or always (bad card)
mkdir "$W/bin"; D=$(command -v dd)
cat > "$W/bin/dd" <<S
#!/bin/bash
"$D" "\$@"; r=\$?
case "\$*" in *of=*) if [ "\$SHIM" = bad ] || ! head -c 1048576 "$W/card" | cmp -s -n 1048576 - /dev/zero; then printf MACOS | "$D" of="$W/card" bs=1 seek=5000000 conv=notrunc 2>/dev/null; fi;; esac
exit \$r
S
chmod +x "$W/bin/dd"; ( cd "$W" && shasum -a 256 a.img > a.img.sha256 ); cp "$W/was" "$W/card"
chk "files macOS adds once there is a table do not fail it" "PATH='$W/bin':\$PATH SHIM=mac run --file '$W/card' '$W/a.img' && grep -q MACOS '$W/card'"
cp "$W/was" "$W/card"
chk "a card that does not hold the data is told, and left with no table" "! PATH='$W/bin':\$PATH SHIM=bad run --file '$W/card' '$W/a.img' && grep -q 'READ-BACK FAILED' '$W/log' && head -c 1048576 '$W/card' | cmp -s -n 1048576 - /dev/zero"
[ $F = 0 ] && echo "ALL PASSED" || { echo FAILED; exit 1; }
