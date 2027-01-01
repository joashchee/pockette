# The second card slot: the data card (written 2026-12-09)

The R36S has two microSD slots. The boot card (TF1) holds BOOT, the system and the games partition; a card in the second slot (TF2) is the
**data card**: what is added day to day goes there, so the boot card rarely has to come out. Asked by the maintainer 2026-12-09: parity with
r3i6nos on everything that touches the second slot. Not the same as the **data partition** (`DATA-PARTITION.md`, ext4 `/data` on the boot card).

**Made after boot (2026-12-13; works on a unit).** Enabled in the device tree, the slot stopped our kernel before the screen came up, every way
it was tried on unit `u-2c9ef08c` (2026-12-09 and 2026-12-13): with the boot card's `vccio_sd` and UHS, with the fixed `vcc_3v3`, with the
stock 1.8 V wiring, without its pins, without its power domain, and with its driver returning at once. The same slot made 30 s after boot came
up, and a card in it opened at `/roms2` (exFAT, 122 GB; 13 MB/s write, 18 MB/s read, against 32 and 42 for the boot card). So the node stays
disabled with `pockette,attach-late`, and `S01base` asks the kernel to make it (`echo 1 > /sys/module/dw_mmc_rockchip/parameters/attach_late`,
kernel patch 0016); the hot-plug watcher opens a card a moment later. **Why boot-time fails is still unknown.** The slot runs at high speed
(50 MHz) on `vcc_3v3`; stock and ROCKNIX run it UHS on `vccio_sd` at 1.8 V, which is to try. Made a few seconds after boot (not 30) is
untested until the next card.

**A test tree for one more boot-time try (2026-12-15, not run on a unit).** Andre Renaud's Linux 7.3 tree enables the slot at boot
(github.com/AndreRenaud/linux-r36s `da47402`) with SD only (`no-mmc`, `no-sdio`) and **no `vqmmc-supply` at all**, so the boot card's signal
supply is never asked to change for it; every tree of ours that stopped the boot gave the slot one. Whether he ran it on a unit is not said.
The build now also writes `rk3326-r36s-dos-tf2.dtb`, our tree made that way (`board/r36s/tf2-in-tree.awk`, `tests/test_tf2_tree.sh`); the card
image carries it beside the normal tree as `rk3326-r36s-treeos-tf2.dtb`. To try it on a **test card**: copy it over `rk3326-r36s-treeos.dtb` on
BOOT (keep the old one), or `image/reflash.sh /dev/diskN --dos --tf2`. A dark screen before the menu means it fails like the others: put the old
tree back. If it boots, a card in TF2 should be `mmcblk1` with no help from 0016.

## The hardware (copied from the ansiapps R36S notes, 2026-12-09; see above for the unit)

- TF2 is the RK3326's **SDIO controller** (`mmc@ff380000`), card detect **GPIO3_B6** active low, power `vcc_sd` as TF1, signal voltage the
  fixed `vcc_3v3` (above; ROCKNIX's tree names `vccio_sd`), as ROCKNIX's R36S tree (`rk3326-gameconsole-r3xs.dtsi`, commit `da68568`) and Gizlet OS (github.com/gizlet/os, a V30) describe it.
- **TreeOS's device tree, which ours is built from, leaves that controller off**, so until kernel patch 0014 (2026-12-09) no card in TF2 was ever
  seen by Pockette. 0014 turns it on with ROCKNIX's settings, names it `mmc1` so the boot card stays `mmcblk0` (the image mounts `mmcblk0p1` and
  `p3` by name), and keeps `vcc_sd` on (Gizlet OS found that an empty TF2's detect line, pulled up to that rail, cancels every suspend when TF1
  turns the rail off).

## What Pockette does, against r3i6nos (`docs/STORAGE.md` there)

| r3i6nos | Pockette | State |
|---|---|---|
| Mount by role (`r3i6nos-cards`): the boot disk is the root's; its partition 3 at `/roms`; any other mmc card at `/roms2` (first partition with a file system, or the whole disk); no partition 3: the data card at `/roms` | `pockette-cards mount` from `S01base`, the same rules; FAT gets `flush` (a card that may be pulled out), exFAT and ext4 `noatime`; Pockette runs as root, so no `uid=1000` | carried |
| What was found in `/run/r3i6nos/cards` (`BOOT_DISK=`, `SYSTEM_*`, `DATA_*`), `r3i6nos-cards status` | `/run/pockette/cards`, the same keys and `DATA_STATE` (open, ejected, unreadable, failed, none); `pockette-cards status` | carried |
| A card it cannot open is written down and skipped; boot never fails | the same | carried |
| Waits up to a second at boot for a slow second slot | no wait (the menu in under 5 s): a card that comes up later is opened by the hot-plug watcher's first look | adapted |
| Put in while on: a toast says to restart (cards are read at boot) | **opened at once** ("Data card in: open at /roms2"); a card it cannot read is an error toast that points to Format | adapted (better) |
| Taken out while open: an error toast warns of the eject | the same error toast, and the dead mount is closed | carried |
| Games listed from both cards, tagged S and D; the same name on both listed twice; a built-in game replaced by a card's | the same (`pockette-games`, a `D` after the runtime's name in the list; Y says which card) | carried |
| Each app's data on the card it was started from (`R3I6NOS_APP_DATA`) | games' saves in `pockette/saves/<runtime>/` on the game's own card; NTT-Files's folder on the data card when one is open | carried |
| Settings > Data card: Status, **Format as exFAT / ext4** ("Erase the data card?", starts on No), the system card never a target, a busy card refused, a restart asked when the kernel keeps the old table | Settings > Data card: Status, Eject, Format as exFAT or ext4: the same safeguards, said before anything is erased, confirmed twice; exFAT needs `mkfs.exfat` (exfatprogs, in the graphics image) | carried |
| Eject (sync, unmount, "safe to remove"; never lazy) | Settings > Data card > Eject data card, the same | carried |
| Prepare data card (folders, never formats) | Format makes the folders (`DOS/DOSBOOT`, `DOS/DOSDATA`, `DOS/DOSDATA/KEYMAPS` for the DOS keymaps, the runtimes'); the DOS item makes its three | adapted |
| Housekeeping at boot (`r3i6nos-tidy`): `._*`, `.DS_Store`, `Thumbs.db` checked by content, `.fseventsd` and friends at a volume's root; never a waste bin | `pockette-cards tidy [--dry-run]`, the same rules; run at every boot beside the menu, at `nice 19` (`S01base`); untested on a unit | partly |
| The data card's `.r3i6nos-card` id and r3i6nos-appdata (move or merge an app's data, "don't ask again") | the same engine as `pockette-appdata`, the same card files; the menu asks before NTT-Files, PlayFont and apps added from a card (below) | carried |
| Saved settings on the data card (`docs/SAVED-SETTINGS.md`: Wi-Fi, time zone, clock, levels, battery history) | `pockette-persist` (below); no Wi-Fi, which Pockette does not have | carried |
| Packages installed onto a chosen card as squashfs (its step 4), moving apps between cards (step 5) | Pockette installs no packages | not applicable |
| The device report's storage section: both cards, their file systems, free space, speed; written on the data card | the report's storage lines and card speeds; saved on BOOT and copied to `pockette/r36s-report.txt` on the data card | carried |
| A setup boot from the original card in TF2 (`docs/TWO-SLOT-SETUP.md`) | r3i6nos's installer keeps the original-card plans; Pockette ships its own installer | not applicable |

## Moving an app's data

An app's data (NTT-Files, PlayFont, an app added from a card: the folder of its name at the root of a card) lives on the data card when one is in.
Before the app starts the menu asks, when there is something to ask; the first choice always changes nothing, and B takes it:

| Found | Asked |
|---|---|
| data on the games card only | Move all, Keep on the games card (not asked again for this data card), Not now |
| data on both | Merge into the data card or the games card (a file that differs: the newer is used, the other kept in `.merge-conflicts/`), Don't ask again, Not now |
| a move was interrupted | Finish moving, Not now |
| the data is on a data card that is not in | Quit, Use the games card |

Each file is copied, synced, checked by SHA-256 and only then deleted at the source; B stops between files; under 20 % battery without power it
refuses. Only the app's own folder is touched. Games' saves stay on the game's card. It needs Python, so it is in the graphics image.

## Saved settings

`pockette-persist` keeps the time zone, the saved time, the asked-the-date mark, the volume levels, mono or stereo, the USB audio choice and the
unit's battery history and measurements (under the unit's id) in `pockette/settings/` on the data card, and brings them back onto a fresh system
card. It runs at boot, when a card is put in, every hour, before Eject and at shutdown. A side that changed wins; with no earlier sync the card
wins; the losing copy is kept in `.merge-conflicts/`. Settings > Data card > Data card status says what the last sync did.

## Tests

`tests/test_cards.sh` (32 checks, sh, dash and bash) against a fake `/sys`, `/proc/mounts` and fake `mount`, `umount`, `blkid`, `sfdisk` and
`mkfs`: both cards by role, FAT with `flush`, no partition table, no partition 3, an NTFS card, put in and taken out, eject of a busy and a free
card, format (exFAT and ext4, from 4 MiB, the folders made, the boot card never written, busy, none, two cards), tidy (removes only by content),
the games list over both cards, saves on the game's card and the DOS item's folders. The menu's items are in `tests/test_menu_sound.sh`.
`tests/test_appdata.py` (r3i6nos's 41, on our copy), `tests/test_appdata_menu.sh` (the dialogs) and `tests/test_persist.sh` cover the two sections above.
**Not run on a unit:** whether the slot works with patch 0014 at all, anything in the two sections above, whether a card is ready when `S01base` runs, insertion and removal while
on, `mkfs.exfat` on a real card and how long it takes, and whether the kernel re-reads the new table without a restart.
