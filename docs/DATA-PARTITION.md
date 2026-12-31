# The data partition: the unit's own state, in the boot card's free space

The image's system partition is read-only, and BOOT (FAT) and the games partition (exFAT) are for what a Mac reads: reports, saves,
games. What only the unit uses and should survive a restart had nowhere to go: Mesa's shader cache lived in `/tmp` and was rebuilt
after every boot, and a crash's kernel log was lost. TreeOS-style cards leave unallocated space on the boot card (the maintainer's
128 GB card, 2026-12-08); the data partition takes some of it. Decided by the maintainer 2026-12-08.

## What it is

- **ext4, label `pkdata`, mounted at `/data`** (read-write, `noatime`), up to **2 GB** of the boot card's largest unallocated region
  (less if the region is smaller; none if under 256 MB). Any space left stays unallocated until the games partition is grown into it (`BOOT-CARD.md`).
- `/data/cache`: Mesa's shader cache (`XDG_CACHE_HOME` for games when `/data` is mounted; `/tmp` otherwise).
- `/data/log`: the kernel's log of each boot, saved at shutdown (`rcK`), the last ten kept.
- Saves and every check's results stay on the games partition and BOOT. A Mac cannot read ext4, and should not need to.

## How it is made (`/etc/init.d/S04data`, graphics image)

Only on the first boot that finds no `pkdata` partition, and only in free space:

1. The partition table is saved to BOOT first: `pockette/partition-table-before.txt` (`sfdisk --dump`, which `sfdisk` can restore).
2. Nothing is made if the card already has a fourth partition that is not Pockette's, the table is neither MBR nor GPT, or the free space is
   under 256 MB; why is written to `pockette/data-partition.log`.
3. `sfdisk --append` adds one partition, 1 MiB aligned, in the largest free region. **The existing partitions are not touched** (the test checks
   their table lines are unchanged). `partx` tells the kernel about it without re-reading the card, whose other partitions are mounted.
4. `mkfs.ext4` formats it (inode tables and journal written now, so nothing works in the background afterwards), then it is checked and mounted.
   If a restart comes between steps 3 and 4, `pockette/data-partition.txt` on BOOT names the partition and the next boot formats it, but only if
   it is still there, at the same start, and blank.

The screen says it while it works (about a minute). Every later boot runs `e2fsck -p` and mounts it.

**Not on a card's first start when EASYROMS is about to be grown** (`docs/BOOT-CARD.md`): that start has no `/data`, and the next makes it in the
room the grow kept. Tested on a loop device (`tests/test_bootcard.sh`); not run on a unit.

**To stop it:** a file `pockette/no-data-partition` on BOOT, before the first boot of the image. To undo it: delete the fourth partition on a
computer, or restore the saved table with `sfdisk /dev/<card> < partition-table-before.txt`.

Packages it needs, each with its reason in `PACKAGES.md`: util-linux's basic set (`sfdisk`, `blkid`) and partition tools (`partx`), and
e2fsprogs (`mkfs.ext4`, `e2fsck`).

## Tested

`tests/test_data_partition.sh` (14 checks, dash and bash), in the build container with Buildroot's host `sfdisk` on PATH, against a real 200 MB
disk image (MBR and GPT): the partition added where and as large as it should be, the others unchanged, the table saved first, later boots only
mount, the opt-out, a fourth partition that is not ours, too little space, the finish after a restart, and an image with only BusyBox's blkid. `partx`, `mkfs.ext4`, `blkid`,
`e2fsck` and `mount` are fakes there. **Not run on a unit:** `partx` on the real, busy card, `mkfs.ext4` on it, and the boot time it adds.

## Later

- The installer makes the same partition on the cards it writes, so every card is alike.
- Ren'Py's compiled scripts on it (Ren'Py recompiles a read-only game on every start, about 30 s).

The kernel's crash log is in place (2026-12-11): patch 0015 (Arch R's 047) reserves 1 MiB of RAM for `ramoops`, the config has it built in with the
console log, and the next boot copies `/sys/fs/pstore` to `pstore-N/` in the unit's folder. On a unit (`u-2c9ef08c`, 2026-12-15 to 12-30) it survived
three restarts and one start that ended with no shutdown, but **all four logs were empty between 1.4 s and the end**: `dmesg -n 1` in `S01base` kept
the messages from it as well as from the screen. Since 2026-12-31 they go to a console nobody sees instead (`setlogcons 12`), at their full
level. **Not run on a unit**, nor has a real crash been caught. A reset keeps RAM; a power cut may not.
