# The whole-card image (2026-12-11, `image/make-card.sh`)

One file that makes a Pockette card from nothing, with our own loader: no TreeOS card underneath. **Never booted on a unit: our loader
(stage 2b) has not run on an R36S.** Try it only on a spare card, with the TreeOS card kept to go back to.

```
sh image/build.sh --config stage2          # the loader (once)
sh image/build.sh --config dos ...         # the system and kernel
sh image/make-card.sh --config dos --xz    # build-out/pockette-<version>-dos-r36s.img(.xz) and their SHA-256
```

| Where | What |
|---|---|
| sector 64 | `u-boot-rockchip.bin` (U-Boot 2026.01 `odroid-go2`, rkbin's DDR v2.12 and BL31 v1.37) |
| 16 MB, partition 1 | FAT32 `BOOT`, 256 MB: `Image`, `rk3326-r36s.dtb`, `rk3326-r36s-nodmc.dtb`, `extlinux/extlinux.conf`, `pockette/rkbin-LICENSE` |
| partition 2 | the root file system |
| partition 3 | exFAT `EASYROMS`, 64 MB |

On the first start the unit makes its data partition in the free space (`DATA-PARTITION.md`) and EASYROMS grows to fill the card
(`BOOT-CARD.md`). The kernel's command line: `root=/dev/mmcblk0p2 rootfstype=ext4 rootwait rw quiet console=ttyS2,1500000 console=tty0`.

`tests/test_card_image.sh` reads an image back (the table, the loader's bytes, BOOT's files, the system byte for byte). It cannot say
whether the loader starts the unit: whether `odroid-go2`'s U-Boot holds the power, finds the card and trains the memory on an R36S is the
first thing to see. A dark screen with no sound after 30 s means the loader did not get that far: take the card out and look at BOOT for a
`pockette-units` folder (there if the system ran).

Not there yet: U-Boot's log saved on BOOT (as Gizlet OS does), which would say how far a failed boot got.
