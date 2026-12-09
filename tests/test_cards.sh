#!/bin/sh
# Tests pockette-cards (the two card slots, docs/DATA-CARD.md) against a fake /sys, /proc/mounts and fake mount, umount, blkid, sfdisk and
# mkfs: the boot card's partition 3 at /roms and a card in the second slot at /roms2 by role; no partition 3 puts the data card at /roms;
# an unreadable card is said and left alone; a card put in or taken out while on (check); eject; format (never the boot card); tidy.
# Also the games list over both cards and where saves and the DOS prompt's folders go. Says nothing about a real R36S.
# usage: sh tests/test_cards.sh [shell]
SH=${1:-sh}
HERE=$(cd "$(dirname "$0")" && pwd); OV="$HERE/../image/br2-external/board/r36s/overlay"
W=$(mktemp -d "${TMPDIR:-/tmp}/pk-cards.XXXXXX") || exit 1; trap 'rm -rf "$W"' EXIT
fail=0; ok() { echo "ok   $1"; }; bad() { echo "FAIL $1"; fail=1; }
R=$W/root; B=$W/bin; mkdir -p "$B"
reset() {
  rm -rf "$R"; mkdir -p "$R/run" "$R/proc" "$R/dev" "$R/fs" "$R/sys/dev/block" "$R/boot" "$R/roms" "$R/roms2"
  disk mmcblk0 250000000 p1 p2 p3; echo vfat > "$R/fs/mmcblk0p1"; echo ext4 > "$R/fs/mmcblk0p2"; echo exfat > "$R/fs/mmcblk0p3"
  ln -s ../../block/mmcblk0/mmcblk0p2 "$R/sys/dev/block/179:2"
  echo '22 1 179:2 / / ro,relatime - ext4 /dev/root ro' > "$R/proc/mountinfo"; : > "$R/proc/mounts"
}
disk() {   # disk NAME SECTORS PARTS...
  n=$1; s=$2; shift 2; mkdir -p "$R/sys/block/$n"; echo "$s" > "$R/sys/block/$n/size"; : > "$R/dev/$n"
  for p in "$@"; do mkdir -p "$R/sys/block/$n/$n$p"; : > "$R/dev/$n$p"; done
}
# the fakes: blkid reads $R/fs/<dev>; mount and umount keep $R/proc/mounts; $R/busy makes umount refuse; $R/nomount makes mount fail
cat > "$B/blkid" <<'EOF'
#!/bin/sh
d=${1##*/}; [ -r "$PKR/fs/$d" ] && printf '%s: UUID="1234" TYPE="%s"\n' "$1" "$(cat "$PKR/fs/$d")"; exit 0
EOF
cat > "$B/mount" <<'EOF'
#!/bin/sh
t=; o=; while [ $# -gt 2 ]; do case $1 in -t) t=$2; shift;; -o) o=$2; shift;; esac; shift; done
[ -e "$PKR/nomount" ] && exit 32
echo "$1 $2 $t $o 0 0" >> "$PKR/proc/mounts"; echo "mount $t $o $1 $2" >> "$PKR/log"
EOF
cat > "$B/umount" <<'EOF'
#!/bin/sh
l=; [ "$1" = -l ] && { l=1; shift; }
[ -e "$PKR/busy" ] && [ -z "$l" ] && exit 1
grep -v " $1 " "$PKR/proc/mounts" > "$PKR/m.tmp"; mv "$PKR/m.tmp" "$PKR/proc/mounts"; echo "umount${l:+ -l} $1" >> "$PKR/log"
EOF
cat > "$B/sfdisk" <<'EOF'
#!/bin/sh
for a; do d=$a; done; n=${d##*/}; cat > "$PKR/sfdisk.in"; echo "sfdisk $n" >> "$PKR/log"
rm -rf "$PKR/sys/block/$n/$n"p*; mkdir -p "$PKR/sys/block/$n/${n}p1"; : > "$PKR/dev/${n}p1"; rm -f "$PKR/fs/$n" "$PKR/fs/$n"p*
EOF
cat > "$B/mkfs.exfat" <<'EOF'
#!/bin/sh
for a; do d=$a; done; echo exfat > "$PKR/fs/${d##*/}"; echo "mkfs.exfat $*" >> "$PKR/log"
EOF
cat > "$B/mkfs.ext4" <<'EOF'
#!/bin/sh
for a; do d=$a; done; echo ext4 > "$PKR/fs/${d##*/}"; echo "mkfs.ext4 $*" >> "$PKR/log"
EOF
printf '#!/bin/sh\nexit 0\n' > "$B/blockdev"; printf '#!/bin/sh\nexit 0\n' > "$B/partx"
chmod +x "$B"/*
export PKR=$R PATH="$B:$PATH"
c() { PK_ROOT="$R" PK_LIB="$OV/usr/lib/pockette" PK_MOUNTINFO="$R/proc/mountinfo" PK_CARDS_TEST=1 $SH "$OV/usr/bin/pockette-cards" "$@"; }
st() { sed -n "s/^$1=//p" "$R/run/pockette/cards"; }

# 1. the boot card alone
reset; c mount > /dev/null
[ "$(st BOOT_DISK)" = mmcblk0 ] && ok "the boot card is the root's disk" || bad "boot disk: $(st BOOT_DISK)"
[ "$(st SYSTEM_AT)" = /roms ] && grep -q "mount exfat noatime $R/dev/mmcblk0p3 $R/roms" "$R/log" && ok "partition 3 at /roms (exFAT, noatime)" || bad "system: $(cat "$R/log")"
[ "$(st DATA_STATE)" = none ] && ok "no data card: none" || bad "data state $(st DATA_STATE)"
# 2. a data card in the second slot
reset; disk mmcblk1 62000000 p1; echo exfat > "$R/fs/mmcblk1p1"; c mount > /dev/null
[ "$(st DATA_AT)" = /roms2 ] && [ "$(st DATA_DEV)" = mmcblk1p1 ] && [ "$(st DATA_STATE)" = open ] && ok "the data card at /roms2" || bad "data card: $(cat "$R/run/pockette/cards")"
# FAT is mounted with flush; a whole-disk file system (no table) is opened too; eMMC boot areas are not cards
reset; disk mmcblk1 62000000; echo vfat > "$R/fs/mmcblk1"; disk mmcblk1boot0 8192; c mount > /dev/null
[ "$(st DATA_DEV)" = mmcblk1 ] && grep -q "mount vfat noatime,flush $R/dev/mmcblk1 $R/roms2" "$R/log" && ok "a FAT card with no table, flush on, boot areas skipped" || bad "whole-disk: $(cat "$R/log")"
# 3. no partition 3 on the boot card: the data card is /roms
reset; rm -rf "$R/sys/block/mmcblk0/mmcblk0p3"; disk mmcblk1 62000000 p1; echo ext4 > "$R/fs/mmcblk1p1"; c mount > /dev/null
[ "$(st DATA_AT)" = /roms ] && [ -z "$(st SYSTEM_AT)" ] && ok "no partition 3: the data card at /roms" || bad "no p3: $(cat "$R/run/pockette/cards")"
# 4. a card the unit cannot read is said and not mounted
reset; disk mmcblk1 62000000 p1; echo ntfs > "$R/fs/mmcblk1p1"; o=$(c mount)
[ "$(st DATA_STATE)" = unreadable ] && ! grep -q mmcblk1 "$R/proc/mounts" && echo "$o" | grep -q 'no file system the unit can open' && ok "an NTFS card: unreadable, left alone" || bad "unreadable: $o"
# 5. put in and taken out while on (what pockette-hotplug toasts)
reset; c mount > /dev/null; [ -z "$(c check)" ] && ok "check: nothing changed, nothing said" || bad "check quiet"
disk mmcblk1 62000000 p1; echo exfat > "$R/fs/mmcblk1p1"
[ "$(c check)" = in ] && [ "$(st DATA_AT)" = /roms2 ] && ok "check: a card put in is opened (in)" || bad "check in: $(cat "$R/run/pockette/cards")"
[ -z "$(c check)" ] && ok "check: the same card again says nothing" || bad "check repeat"
rm -rf "$R/sys/block/mmcblk1"
[ "$(c check)" = gone ] && grep -q "umount -l $R/roms2" "$R/log" && [ "$(st DATA_STATE)" = none ] && ok "check: taken out while open is gone, its mount closed" || bad "check gone: $(cat "$R/log")"
disk mmcblk1 62000000 p1; echo ntfs > "$R/fs/mmcblk1p1"
[ "$(c check)" = in-unreadable ] && ok "check: an unreadable card put in says so" || bad "check unreadable"
rm -rf "$R/sys/block/mmcblk1"; [ "$(c check)" = out ] && ok "check: an unopened card taken out is out" || bad "check out"
# 6. eject
reset; disk mmcblk1 62000000 p1; echo exfat > "$R/fs/mmcblk1p1"; c mount > /dev/null
: > "$R/busy"; c eject > "$W/e.txt"; rc=$?
[ "$rc" -ne 0 ] && grep -q "in use" "$W/e.txt" && grep -q " $R/roms2 " "$R/proc/mounts" && ok "eject: a busy card stays open, nothing changed" || bad "eject busy ($rc): $(cat "$W/e.txt")"
rm -f "$R/busy"; c eject > "$W/e.txt" && [ "$(st DATA_STATE)" = ejected ] && ! grep -q " $R/roms2 " "$R/proc/mounts" && grep -q "safe to take out" "$W/e.txt" && ok "eject: closed, safe to take out" || bad "eject: $(cat "$W/e.txt")"
# 7. format: only the data card, after closing it; the boot card never
reset; disk mmcblk1 62000000 p1; echo ntfs > "$R/fs/mmcblk1p1"; c mount > /dev/null
c format exfat > "$W/f.txt"; [ $? -eq 2 ] && ! grep -q sfdisk "$R/log" && ok "format without --yes does nothing" || bad "format no --yes"
c format exfat --yes > "$W/f.txt"; rc=$?
[ "$rc" -eq 0 ] && grep -q "sfdisk mmcblk1" "$R/log" && grep -q "mkfs.exfat -L POCKDATA $R/dev/mmcblk1p1" "$R/log" && [ "$(st DATA_AT)" = /roms2 ] \
  && grep -q 'type=7' "$R/sfdisk.in" && grep -q 'start=8192' "$R/sfdisk.in" && ok "format exfat: one partition from 4 MiB, exFAT, opened at /roms2" || bad "format ($rc): $(cat "$W/f.txt") / $(cat "$R/log")"
[ -d "$R/roms2/DOS/DOSBOOT" ] && [ -d "$R/roms2/DOS/DOSDATA" ] && [ -d "$R/roms2/DOS/DOSDATA/KEYMAPS" ] && [ -d "$R/roms2/Love 11.5" ] && ok "format makes the folders (DOS/DOSBOOT, DOS/DOSDATA, DOS/DOSDATA/KEYMAPS, the runtimes')" || bad "format folders"
grep -q "sfdisk mmcblk0\|mkfs.* $R/dev/mmcblk0" "$R/log" && bad "the boot card was written" || ok "the boot card is never written"
c format ext4 --yes > /dev/null && grep -q "mkfs.ext4 -q -F -L POCKDATA -m 0 $R/dev/mmcblk1p1" "$R/log" && grep -q 'type=83' "$R/sfdisk.in" && ok "format ext4" || bad "format ext4"
: > "$R/busy"; c format exfat --yes > "$W/f.txt"; [ $? -ne 0 ] && grep -q "in use" "$W/f.txt" && ok "format: a busy card is not touched" || bad "format busy: $(cat "$W/f.txt")"; rm -f "$R/busy"
rm -rf "$R/sys/block/mmcblk1"; c format exfat --yes > "$W/f.txt"; [ $? -ne 0 ] && grep -q "no card in the second slot" "$W/f.txt" && ok "format with no data card refuses" || bad "format none"
disk mmcblk1 62000000 p1; disk mmcblk2 62000000 p1; c format exfat --yes > "$W/f.txt"; [ $? -ne 0 ] && grep -q "more than one" "$W/f.txt" && ok "format with two other cards refuses" || bad "format two"
# 8. tidy: only what the content says is a computer's litter
reset; v=$R/roms; mkdir -p "$v/Love 11.5" "$v/.fseventsd" "$v/.Trashes"
printf '\000\005\026\007junk' > "$v/Love 11.5/._Game.love"; printf 'my notes' > "$v/._notes.txt"
printf '\000\000\000\001Bud1xx' > "$v/.DS_Store"; printf '\320\317\021\340xx' > "$v/Thumbs.db"; printf '\000\005\026\007' > "$v/.Trashes/._kept"
c tidy --dry-run "$v" > "$W/t.txt"
[ -e "$v/Love 11.5/._Game.love" ] && grep -q '._Game.love' "$W/t.txt" && ok "tidy --dry-run lists and keeps" || bad "tidy dry: $(cat "$W/t.txt")"
c tidy "$v"
[ ! -e "$v/Love 11.5/._Game.love" ] && [ ! -e "$v/.DS_Store" ] && [ ! -e "$v/Thumbs.db" ] && [ ! -d "$v/.fseventsd" ] && ok "tidy removes ._, .DS_Store, Thumbs.db, .fseventsd" || bad "tidy removed too little"
[ -e "$v/._notes.txt" ] && [ -e "$v/.Trashes/._kept" ] && ok "tidy keeps a ._ file that is not AppleDouble, and the waste bin" || bad "tidy removed too much"

# 9. the games list over both cards, saves on the game's card, the DOS prompt's folders
reset; mkdir -p "$R/roms/Love 11.5/Same" "$R/roms2/Love 11.5/Same" "$R/roms2/Pyxel/Only" "$W/builtin/Love 11.5/Same" "$W/builtin/Pyxel/Bench"
for g in "$R/roms/Love 11.5/Same" "$R/roms2/Love 11.5/Same" "$W/builtin/Love 11.5/Same"; do : > "$g/main.lua"; done
: > "$R/roms2/Pyxel/Only/main.py"; : > "$W/builtin/Pyxel/Bench/main.py"
echo "x $R/roms2 exfat rw 0 0" > "$R/proc/mounts"
gl() { PK_ROOT="$R" PK_LIB="$OV/usr/lib/pockette" PK_BUILTIN_GAMES="$W/builtin" $SH "$OV/usr/bin/pockette-games"; }
L=$(gl)
[ "$(printf '%s\n' "$L" | grep -c '	Same	')" = 2 ] && printf '%s\n' "$L" | grep -q "	Same	$R/roms/Love 11.5/Same	S$" && printf '%s\n' "$L" | grep -q "	Same	$R/roms2/Love 11.5/Same	D$" \
  && ok "the same game on both cards is listed twice, tagged S and D; the built-in one is replaced" || bad "both cards: $L"
printf '%s\n' "$L" | grep -q "	Only	$R/roms2/Pyxel/Only	D$" && printf '%s\n' "$L" | grep -q "	Bench	.*	B$" && ok "a data-card-only game and a built-in one" || bad "list: $L"
: > "$R/proc/mounts"; L=$(gl)
printf '%s\n' "$L" | grep -q 'roms2' && bad "a closed data card's folder is listed" || ok "a data card that is not open is not listed"
echo "x $R/roms2 exfat rw 0 0" > "$R/proc/mounts"
w=$(PK_ROOT="$R" PK_LIB="$OV/usr/lib/pockette" $SH "$OV/usr/bin/pockette-dos-shell" --where)
echo "$w" | grep -q 'C: DOS/DOSBOOT on the data card' && echo "$w" | grep -q 'D: DOS/DOSDATA on the data card' && ok "the DOS prompt prefers the data card" || bad "dos where: $w"
: > "$R/proc/mounts"; w=$(PK_ROOT="$R" PK_LIB="$OV/usr/lib/pockette" $SH "$OV/usr/bin/pockette-dos-shell" --where)
echo "$w" | grep -q 'C: DOS/DOSBOOT on the games card' && ok "without a data card, the games card" || bad "dos fallback: $w"
s=$(PK_ROOT="$R" PK_LIB="$OV/usr/lib/pockette" $SH -c '. "$PK_LIB/common.sh"; . "$PK_LIB/games.sh"; pk_card_of "$PK_ROOT/roms2/Pyxel/Only"; pk_card_of /usr/share/pockette/games/x')
[ "$s" = "$R/roms2
$R/roms" ] && ok "saves go on the game's own card (built-in games: the games card)" || bad "card_of: $s"
[ $fail = 0 ] && echo "ALL PASSED" || echo "SOME FAILED"; exit $fail
