# The boot card: growing EASYROMS to fill it (written 2026-12-10)

A card flashed from a small image leaves most of itself unused: the maintainer's 128 GB card had a 5.1 GB EASYROMS, the 2.1 GB data
partition and 108.9 GB free. **Settings > Boot card > Grow EASYROMS to fill card** gives all of it to EASYROMS. The graphics image only.
**Not run on a unit.**

## By itself on the first boot

The first boot also does this without asking, when EASYROMS holds 256 MB or less (a freshly flashed card): the screen says so, with the
progress bar and ping, and the unit turns off (press the power button to start it again: a warm restart hangs). No data
partition is made before it (`pockette-bootcard auto`, asked by `S04data`): the grow keeps the room, and the next start makes `/data` there. It is tried once per card (`pockette/grow-first-boot-done` on BOOT, written before it
starts, so a failure cannot loop). A card with more on EASYROMS is left to the menu. To stop it, make a file `pockette/no-grow` on BOOT
before the first boot.

## Why it copies

exFAT cannot be resized, the data partition sits between EASYROMS and the free space, and the card's partition table (MBR) has only four
places, all used. So `pockette-bootcard grow` does this:

1. Saves the table to BOOT (`pockette/partition-table-before-grow.txt`).
2. Removes the data partition (partition 4: only the shader cache and boot logs).
3. Makes a new exFAT partition from there to the end of the card, leaving room for the data partition: it starts at least 2 GB (an eighth of the
   space on a small card) after the old games space began.
4. Copies every file to it, then reads both back and compares them byte for byte.
5. Rewrites the table in one write: the new partition is number 3, the old games space is number 4.
6. Blanks the start of the old games space; at the next start `S04data` makes it, with the room kept, the data partition (`DATA-PARTITION.md`).

Until step 5 the old EASYROMS is only read. A failure before it leaves the games where they were, and running it again starts over.
BOOT and the system partition are never written. A partition 4 that Pockette did not make is left alone. The log is
`pockette/bootcard-grow.log` on BOOT.

Afterwards partition 3 comes after partition 4 on the card ("table entries are not in disk order"), which Linux accepts; how macOS and
Windows show it is untested.

On the screen: the sizes and what will happen, two confirmations (starting on No), then a progress bar and the ping, the done or error cue,
and a power off. The time depends on how much is on EASYROMS and the card's speed; unmeasured.

## Tested

`tests/test_bootcard.sh`, in a privileged Docker container: a card image on a loop device, real `sfdisk`, `partx`, `mkfs.exfat` and
`S04data`, exFAT through FUSE: the new layout, every file identical, BOOT and the system unchanged, a foreign partition 4 and a busy
EASYROMS refused, a failed copy leaving EASYROMS as it was, and a second run succeeding. **Not tested:** the kernel's exFAT driver, a real
card, power lost during a run, and the unit.
