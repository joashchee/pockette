# The second card slot: the data card (written 2026-12-09)

The R36S has two microSD slots. The boot card (TF1) holds BOOT, the system and the games partition; a card in the second slot (TF2) is the
**data card**: what is added day to day goes there, so the boot card rarely has to come out. Asked by the maintainer 2026-12-09: parity with
r3i6nos on everything that touches the second slot. Not the same as the **data partition** (`DATA-PARTITION.md`, ext4 `/data` on the boot card).

**Off in the image for now (2026-12-09):** with 0014 on, our kernel stopped before `init` on the unit (dark panel, no network); with only
the second slot turned off it booted to the menu. The boot card runs SDR104 at 1.8 V on the `vccio_sd` both slots share, and the likely cause is
the second slot's power-up setting that rail to 3.3 V under it. Stock ArkOS's tree has the same two nodes and works, so the difference is in
mainline. 0014 ships with `status = "disabled"` until a fix boots on a unit (the first to try: the second slot on its own fixed 3.3 V supply).

## The hardware (copied from the ansiapps R36S notes, 2026-12-09; see above for the unit)

- TF2 is the RK3326's **SDIO controller** (`mmc@ff380000`), card detect **GPIO3_B6** active low, the same supplies as TF1 (`vcc_sd`, `vccio_sd`),
  as ROCKNIX's R36S tree (`rk3326-gameconsole-r3xs.dtsi`, commit `da68568`) and Gizlet OS (github.com/gizlet/os, a V30) describe it.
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
| Each app's data on the card it was started from (`R3I6NOS_APP_DATA`) | games' saves in `pockette/saves/<runtime>/` on the game's own card; Commander's folder on the data card when one is open | carried |
| Settings > Data card: Status, **Format as exFAT / ext4** ("Erase the data card?", starts on No), the system card never a target, a busy card refused, a restart asked when the kernel keeps the old table | Settings > Data card: Status, Eject, Format as exFAT or ext4: the same safeguards, said before anything is erased, confirmed twice; exFAT needs `mkfs.exfat` (exfatprogs, in the graphics image) | carried |
| Eject (sync, unmount, "safe to remove"; never lazy) | Settings > Data card > Eject data card, the same | carried |
| Prepare data card (folders, never formats) | Format makes the folders (`DOS/DOSBOOT`, `DOS/DOSDATA`, `DOS/DOSDATA/KEYMAPS` for the DOS keymaps, the runtimes'); the DOS item makes its three | adapted |
| Housekeeping at boot (`r3i6nos-tidy`): `._*`, `.DS_Store`, `Thumbs.db` checked by content, `.fseventsd` and friends at a volume's root; never a waste bin | `pockette-cards tidy [--dry-run]`, the same rules; run at every boot beside the menu, at `nice 19` (`S01base`); untested on a unit | partly |
| The data card's `.r3i6nos-card` id and r3i6nos-appdata (moving an app's data between cards, "don't ask again") | not carried: the folder is settled by the launcher, nothing is moved | not yet (roadmap) |
| Saved settings on the data card (`docs/SAVED-SETTINGS.md`: Wi-Fi, time zone, clock, levels, battery history) | Pockette keeps its few settings on BOOT; it has no Wi-Fi, time zone or battery history yet | not applicable yet |
| Packages installed onto a chosen card as squashfs (its step 4), moving apps between cards (step 5) | Pockette installs no packages | not applicable |
| The device report's storage section: both cards, their file systems, free space, speed | the menu's Data card status (both cards, free space); the report's storage lines | partly (speeds: roadmap) |
| A setup boot from the original card in TF2 (`docs/TWO-SLOT-SETUP.md`) | r3i6nos's installer keeps the original-card plans; Pockette ships its own installer | not applicable |

## Tests

`tests/test_cards.sh` (32 checks, sh, dash and bash) against a fake `/sys`, `/proc/mounts` and fake `mount`, `umount`, `blkid`, `sfdisk` and
`mkfs`: both cards by role, FAT with `flush`, no partition table, no partition 3, an NTFS card, put in and taken out, eject of a busy and a free
card, format (exFAT and ext4, from 4 MiB, the folders made, the boot card never written, busy, none, two cards), tidy (removes only by content),
the games list over both cards, saves on the game's card and the DOS item's folders. The menu's items are in `tests/test_menu_sound.sh`.
**Not run on a unit:** whether the slot works with patch 0014 at all, whether a card is ready when `S01base` runs, insertion and removal while
on, `mkfs.exfat` on a real card and how long it takes, and whether the kernel re-reads the new table without a restart.
