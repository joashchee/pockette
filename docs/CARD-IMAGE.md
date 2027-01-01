# The whole-card image (2026-12-11, `image/make-card.sh`)

One file that makes a Pockette card from nothing: no other firmware's card underneath. **The loader is Pockette's own,
built from published source, since 2027-01-01** (`## The loader with source`): it has started both units. Before that it was TreeOS's (2026-12-13), now only the option to compare with.

## TreeOS's loader (`--loader treeos`)

| What | Value |
|---|---|
| From | the first 16 MiB of `treeos-preview-0.1.3-r36s-20261121.img.gz` (`SPIKE.md`), which TreeOS's build copies from another card |
| Chain | Rockchip vendor layout: DDR v2.12 and miniloader at sector 64, U-Boot 2017.09 `gdd9a5b9` (Hardkernel `odroidgoa`) at 16384, BL31 (v1.34) at 24576 |
| Pin | SHA-256 of sectors 64 to 32767: `5b7cfe7194e9bbcfc26253bd195af6c6af18c87e76f84137fbf765c097aeefc1` |
| Where it is kept | `build-out/inputs/treeos-loader.bin`, never committed |

```
gunzip -c treeos-preview-0.1.3-r36s-20261121.img.gz | head -c 16777216 > build-out/inputs/treeos-loader.bin
```

**It can erase a card by itself:** with a file named `spi_recovery.img` on BOOT it writes that file to a flash chip and then erases the start of the card (the command is
in its environment; read 2026-12-24, never run by us). Never put a file of that name on BOOT. The loader with source, below, has no such path.

**Not for a release:** U-Boot is GPL-2.0+ and no source for this build is published, so `release.sh` refuses any file named `*treeosloader*`.
Known with it: a restart hangs on a black screen (power off and on works).

## The loader with source (built 2026-12-24, started a unit the same day)

**On one unit** (`u-2c9ef08c`, 2 GB with Wi-Fi, 2026-12-24, the maintainer), written over TreeOS's on a card that was in use: the menu came up with a normal picture,
NTT-Files played a MIDI file, Restart came back, power off turned the LED out, and the charger plugged in while off left it off with the red LED on.
Its kernel log names the loader (`pockette.loader=uboot-2026.01`) and shows the 8 MB more. Linux reaches init at 1.20 s, as with TreeOS's (1.18 to 1.25 s on this unit):
the messages on the screen now end there because Pockette quiets them (`S01base`). The loader's own time, before Linux, is not measured.
Since then `next-23` and `next-26` ran on it on the same unit (2026-12-24 to 31, their kernel logs name it): five sleeps and wakes in one run of 4 h 47 min, the time asleep included.
**On the other unit too** (`u-a1a10604`, 1 GB, 2027-01-01, `next-26`, a whole card written by `image/write-card.sh`, no data card; its logs): the first start, EASYROMS grown to 116 GB, the data partition,
four starts, NTT-Files, a minute's sleep and the wake, Restart (13 s from choosing it to the menu) and Power off, with no kernel error; the song clean, sound and buttons right after the wake (the maintainer). Linux reaches init at 1.15 to 1.18 s and the menu about 5 s after the kernel
starts; the maintainer puts power on to the menu at 3 to 5 s, by feel. It gives Linux 8 MB more there as well.
Not tried: `--bl31 1.37`.

It sits in the same three places, and a release can carry it (`image/loader/`):

| Sectors | What | Against TreeOS's |
|---|---|---|
| 64 | rkbin's DDR v2.12 and miniloader v1.40 | byte for byte the same |
| 16384 | mainline U-Boot 2026.01 from its published tarball, **no patches**: our configuration, a small device tree and the boot commands | the new part |
| 24576 | BL31 v1.34 alone | the same BL31, without OP-TEE |

- **Why OP-TEE is left out:** it sits in 8 MB of memory (`0x8400000` to `0x8bfffff`) that TreeOS's U-Boot hides from Linux and mainline's does not.
  Nothing here uses it, and Linux gets the 8 MB. So the slot and the trust image are always changed together.
- **What it does:** `extlinux/extlinux.conf` on BOOT, or without one `Image` and `rk3326-r36s-treeos.dtb` by name. The kernel's command line gets
  `pockette.loader=uboot-2026.01`, so a report shows which loader started the unit. If nothing starts it writes `pockette/loader-failed.txt` on BOOT
  (`pk_step` says how far it came). It logs on the debug serial port (UART2, 1500000 baud).
- **What it leaves alone:** the power chip, the rails, the pins' voltages, the screen. So **our kernel must light the
  panel with no help from U-Boot**; it does, on a unit. There is no charging screen: with the unit off, the
  charger lights the red LED and it stays off.
- `--bl31 1.37` builds it with Rockchip's newer BL31 (it fixes kernel panics when the memory clock changes). Try 1.34 first: it is what the units have run.

```
sh image/loader/build-loader.sh                        # build-out/loader/loader.bin, and loader-source.tgz for a release (half a minute)
image/write-loader.sh /dev/diskN                       # only the loader of a card that already starts a unit (macOS, a spare card)
image/write-loader.sh /dev/diskN --restore             # TreeOS's back; no file on the card is touched either way
sh image/make-card.sh --config dos                     # or a whole card image: ...-pocketteloader.img
```

`tests/test_loader.sh` checks the containers (its packer makes TreeOS's own again byte for byte) and starts a card image in QEMU with the same U-Boot
source and boot commands: a normal start, one with no `extlinux.conf`, one with no kernel. QEMU has no RK3326: **the memory setup, the miniloader's
hand-over and the card slot are only tested on a unit.** The idea of mainline U-Boot in the vendor slot behind rkbin is PaperPlane OS's
(`FIRMWARE-RESEARCH.md`), which runs it on an R36S V30; none of its code is used.

## Building it

```
sh image/build.sh --config stage2          # only for --own-loader: our loader (once)
sh image/build.sh --config dos ...         # the system and kernel
sh image/loader/build-loader.sh            # the loader (once)
sh image/make-card.sh --config dos --xz    # build-out/pockette-<version>-dos-r36s.img(.xz) and their SHA-256
image/write-card.sh /dev/diskN CARD.img    # erases the whole card, writes the image, reads it back (macOS, a spare card)
```

| Where | What |
|---|---|
| sectors 64 to 32767 | the loader above (with `--own-loader`: `u-boot-rockchip.bin`, U-Boot 2026.01 `odroid-go2`, at sector 64) |
| 16 MB, partition 1 | FAT32 `BOOT`, 256 MB: `Image`, `boot.ini`, `extlinux/extlinux.conf`, `rk3326-r36s-treeos.dtb` and its `-nodmc` twin (with `--own-loader`: `extlinux/extlinux.conf`, `rk3326-r36s.dtb`, `pockette/rkbin-LICENSE`) |
| partition 2 | the root file system |
| partition 3 | exFAT `EASYROMS`, 64 MB |

On the first start the unit makes its data partition in the free space (`DATA-PARTITION.md`) and EASYROMS grows to fill the card
(`BOOT-CARD.md`). `boot.ini` sets the command line the unit's cards have run with: `root=/dev/mmcblk0p2 rootwait rw fsck.repair=yes net.ifnames=0 console=tty0 loglevel=7`.

`tests/test_card_image.sh` reads the TreeOS and `--own-loader` layouts back (the table, the loader's bytes, BOOT's files, the system byte for byte). It cannot say
whether the card starts a unit. With our own loader, whether `odroid-go2`'s U-Boot holds the power, finds the card and trains the memory on an
R36S is the first thing to see; U-Boot's log saved on BOOT (as Gizlet OS does) is not there yet.
