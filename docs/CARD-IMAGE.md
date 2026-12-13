# The whole-card image (2026-12-11, `image/make-card.sh`)

One file that makes a Pockette card from nothing: no other firmware's card underneath. **The bootloader is TreeOS's** (decided by the maintainer
2026-12-13): every run on the unit booted through it. The whole-card image booted a second unit on its first try (2026-12-13, 2 GB, `UNITS-TESTED.md`). One unit so far.

## The loader

| What | Value |
|---|---|
| From | the first 16 MiB of `treeos-preview-0.1.3-r36s-20261121.img.gz` (`SPIKE.md`), which TreeOS's build copies from another card |
| Chain | Rockchip vendor layout: DDR v2.12 and miniloader at sector 64, U-Boot 2017.09 `gdd9a5b9` (Hardkernel `odroidgoa`) at 16384, BL31 (v1.34) at 24576 |
| Pin | SHA-256 of sectors 64 to 32767: `5b7cfe7194e9bbcfc26253bd195af6c6af18c87e76f84137fbf765c097aeefc1` |
| Where it is kept | `build-out/inputs/treeos-loader.bin`, never committed |

```
gunzip -c treeos-preview-0.1.3-r36s-20261121.img.gz | head -c 16777216 > build-out/inputs/treeos-loader.bin
```

**Not for a release:** U-Boot is GPL-2.0+ and no source for this build is published, so `release.sh` refuses any file named `*treeosloader*`.
Known with it: a restart hangs on a black screen (power off and on works).

## Building it

```
sh image/build.sh --config stage2          # only for --own-loader: our loader (once)
sh image/build.sh --config dos ...         # the system and kernel
sh image/make-card.sh --config dos --xz    # build-out/pockette-<version>-dos-r36s.img(.xz) and their SHA-256
```

| Where | What |
|---|---|
| sectors 64 to 32767 | the loader above (with `--own-loader`: `u-boot-rockchip.bin`, U-Boot 2026.01 `odroid-go2`, at sector 64) |
| 16 MB, partition 1 | FAT32 `BOOT`, 256 MB: `Image`, `boot.ini`, `rk3326-r36s-treeos.dtb` and its `-nodmc` twin (with `--own-loader`: `extlinux/extlinux.conf`, `rk3326-r36s.dtb`, `pockette/rkbin-LICENSE`) |
| partition 2 | the root file system |
| partition 3 | exFAT `EASYROMS`, 64 MB |

On the first start the unit makes its data partition in the free space (`DATA-PARTITION.md`) and EASYROMS grows to fill the card
(`BOOT-CARD.md`). `boot.ini` sets the command line the unit's cards have run with: `root=/dev/mmcblk0p2 rootwait rw fsck.repair=yes net.ifnames=0 console=tty0 loglevel=7`.

`tests/test_card_image.sh` reads both layouts back (the table, the loader's bytes, BOOT's files, the system byte for byte). It cannot say
whether the card starts a unit. With our own loader, whether `odroid-go2`'s U-Boot holds the power, finds the card and trains the memory on an
R36S is the first thing to see; U-Boot's log saved on BOOT (as Gizlet OS does) is not there yet.
