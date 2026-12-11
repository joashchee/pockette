#!/bin/sh
# Tests S04data (the data partition, docs/DATA-PARTITION.md) against a real disk image file and a real sfdisk: the table saved first, one
# partition appended in the largest free region (1 MiB aligned, at most PK_DATA_MB), the other partitions unchanged byte for byte in the
# table, formatted and mounted; later boots only mount; the opt-out; a table with a partition that is not ours; too little free space; a GPT
# card; a partition made but not formatted (a restart in between) finished at the next boot. partx, mkfs.ext4, blkid, e2fsck and mount are
# fakes that record what they were asked. Needs sfdisk (util-linux): run it in the build container with Buildroot's host tools on PATH (docs/DATA-PARTITION.md).
# Says nothing about a real R36S card (partx on a busy mmcblk0, mkfs on it): untested until a unit runs it.
# usage: sh tests/test_data_partition.sh [shell]
SH=${1:-sh}
HERE=$(cd "$(dirname "$0")" && pwd); REPO=$(cd "$HERE/.." && pwd); OV="$REPO/image/br2-external/board/r36s/overlay"
S04=${PK_S04:-$OV/etc/init.d/S04data}
command -v sfdisk >/dev/null 2>&1 || { echo "SKIP no sfdisk here (run it in the build container)"; exit 0; }
W=$(mktemp -d "${TMPDIR:-/tmp}/pk-data.XXXXXX") || exit 1; trap 'rm -rf "$W"' EXIT
fail=0; ok() { echo "ok   $1"; }; bad() { echo "FAIL $1"; fail=1; }
chk() { if eval "$2"; then ok "$1"; else bad "$1"; fi; }
export PK_TTY="$W/tty"
R=$W/root; B=$W/bin; mkdir -p "$R/boot" "$R/run" "$R/proc" "$B"; echo "1.00 1.00" > "$R/proc/uptime"
D=$W/card.img
# fakes: partx makes the partition's "device" (a file); mkfs.ext4 labels it (a .fs file beside it); blkid answers from those; mount records
cat > "$B/partx" <<EOF
#!/bin/sh
echo "partx \$*" >> "$W/calls"; [ -e "$W/partx-fails" ] && exit 1
n=; while [ \$# -gt 1 ]; do [ "\$1" = --nr ] && n=\$2; shift; done; : > "\$1\$n"
EOF
cat > "$B/mkfs.ext4" <<EOF
#!/bin/sh
echo "mkfs.ext4 \$*" >> "$W/calls"; for a; do dev=\$a; done; l=; while [ \$# -gt 0 ]; do [ "\$1" = -L ] && l=\$2; shift; done
echo "ext4 \$l" > "\$dev.fs"
EOF
cat > "$B/blkid" <<EOF
#!/bin/sh
[ "\$1" = -V ] && { if [ -e "$W/busybox-blkid" ]; then echo "BusyBox v1.37 multi-call binary"; else echo "blkid from util-linux 2.41 (fake)"; fi; exit 0; }
if [ "\$1" = -L ]; then for f in "$W"/*.fs; do [ -e "\$f" ] && grep -q " \$2\\\$" "\$f" && { echo "\${f%.fs}"; exit 0; }; done; exit 2; fi
for a; do dev=\$a; done; [ -e "\$dev.fs" ] && cut -d' ' -f1 "\$dev.fs"; exit 0
EOF
printf '#!/bin/sh\necho "e2fsck $*" >> "%s/calls"; exit 0\n' "$W" > "$B/e2fsck"
printf '#!/bin/sh\necho "mount $*" >> "%s/calls"; exit 0\n' "$W" > "$B/mount"
chmod +x "$B"/*
export PATH="$B:$PATH" PK_ROOT="$R" PK_LIB="$OV/usr/lib/pockette" PK_DATA_DISK="$D" PK_DATA_TEST=1 PK_DATA_MB=32 PK_DATA_MIN_MB=8
run() { $SH "$S04" start > "$W/out" 2>&1; }
newcard() {   # newcard dos|gpt: 200 MB, BOOT 64 MB, system 32 MB, games 40 MB, free space after (and a little between)
  rm -f "$D" "$W"/*.fs "$W/calls" "$D"[0-9]*; dd if=/dev/zero of="$D" bs=1M count=0 seek=200 2>/dev/null
  printf 'label: %s\nstart=32768, size=131072, type=%s\nstart=165888, size=65536, type=L\nstart=233472, size=81920, type=%s\n' "$1" \
    "$([ "$1" = dos ] && echo c || echo EBD0A0A2-B9E5-4433-87C0-68B6B72699C7)" "$([ "$1" = dos ] && echo 7 || echo EBD0A0A2-B9E5-4433-87C0-68B6B72699C7)" | sfdisk -q "$D" >/dev/null 2>&1
  sfdisk --dump "$D" | grep "^$D" > "$W/before"
}
L=$R/boot/pockette/data-partition.log

newcard dos; run
chk "dos card: one partition added, number 4" "[ \$(sfdisk --dump $D | grep -c '^$D') -eq 4 ] && sfdisk --dump $D | grep -q '^${D}4 '"
chk "the other three unchanged in the table" "sfdisk --dump $D | grep '^$D' | grep -v '^${D}4 ' | diff - $W/before >/dev/null"
chk "in the largest free region, 1 MiB aligned, 32 MB" "sfdisk --dump $D | grep '^${D}4 ' | grep -q 'start= *315392, size= *65536,'"
chk "the table was saved to BOOT first" "grep -q '^label: dos' $R/boot/pockette/partition-table-before.txt && grep -q '^${D}3 ' $R/boot/pockette/partition-table-before.txt"
chk "told the kernel with partx, formatted ext4 labelled pkdata, checked and mounted at /data" "grep -q 'partx --add --nr 4' $W/calls && grep -q 'mkfs.ext4 -q -F -L pkdata -m 0' $W/calls && grep -q 'e2fsck -p ${D}4' $W/calls && grep -q 'mount -t ext4 -o noatime ${D}4 $R/data' $W/calls"
chk "said on screen and in the log; the made-file gone once formatted" "grep -q 'making the data partition: 32 MB' $W/out && grep -q 'the data partition is ready' $L && [ ! -e $R/boot/pockette/data-partition.txt ]"
: > "$W/calls"; run
chk "the next boot only checks and mounts it" "! grep -q 'mkfs\\|partx' $W/calls && grep -q 'mount -t ext4' $W/calls && [ \$(sfdisk --dump $D | grep -c '^$D') -eq 4 ]"

newcard dos; : > "$R/boot/pockette/no-data-partition"; run; rm -f "$R/boot/pockette/no-data-partition"
chk "pockette/no-data-partition on BOOT: nothing made" "[ \$(sfdisk --dump $D | grep -c '^$D') -eq 3 ] && [ ! -s $W/calls ]"

newcard dos; echo 'start=315392, size=16384, type=L' | sfdisk -q --append "$D" >/dev/null 2>&1; run
chk "a fourth partition that is not ours: left alone, logged" "[ \$(sfdisk --dump $D | grep -c '^$D') -eq 4 ] && ! grep -q mkfs $W/calls 2>/dev/null && tail -n 1 $L | grep -q 'none labelled pkdata: left alone'"

newcard dos; PK_DATA_MIN_MB=100 run
chk "less free space than the minimum: nothing made, logged" "[ \$(sfdisk --dump $D | grep -c '^$D') -eq 3 ] && tail -n 1 $L | grep -q 'under 100 MB: no data partition'"

newcard gpt; run
chk "a GPT card: a fourth partition, the others unchanged" "sfdisk --dump $D | grep -q '^${D}4 ' && sfdisk --dump $D | grep '^$D' | grep -v '^${D}4 ' | diff - $W/before >/dev/null && grep -q 'mkfs.ext4' $W/calls"

newcard dos; : > "$W/partx-fails"; run; rm -f "$W/partx-fails"
chk "the kernel not shown the partition: made, not formatted, recorded" "sfdisk --dump $D | grep -q '^${D}4 ' && ! grep -q mkfs $W/calls && grep -q '^${D}4 315392 65536\$' $R/boot/pockette/data-partition.txt"
: > "${D}4"; : > "$W/calls"; run
chk "the next boot finishes it: formatted and mounted, no second partition" "grep -q 'finishing the data partition' $W/out && grep -q 'mkfs.ext4.* ${D}4' $W/calls && [ \$(sfdisk --dump $D | grep -c '^$D') -eq 4 ] && [ ! -e $R/boot/pockette/data-partition.txt ]"

newcard dos; : > "$W/busybox-blkid"; run; rm -f "$W/busybox-blkid"
chk "an image with only BusyBox's blkid (the small ones): nothing made, nothing said" "[ \$(sfdisk --dump $D | grep -c '^$D') -eq 3 ] && [ ! -s $W/out ]"

[ $fail = 0 ] && echo "all passed ($SH)" || echo "SOME FAILED ($SH)"
exit $fail
