# Spike results (started 2026-12-06)

Facts only, each with where it came from. Anything not listed was not tried. One unit (the maintainer's, Panel 4), one card.

## ROCKNIX RK3326 `-a` (20261201), first boot, no stock card inserted

Reported by the maintainer: after 5 minutes the **screen stays black with the backlight on, no logo, no sound**.

Read from the card's FAT partition afterwards (the partition is the only part a Mac can read; the system's own logs are on its ext4 storage partition):
- **The system did start Linux and its user space.** `fs-resize.log` exists: the first-boot service grew partition 2 (`/storage`, ext4)
  to the card's full size, ran `e2fsck`, `resize2fs` and `tune2fs`, and the filesystem is now 30,765,056 4 KiB blocks. The
  log's date is 2026-12-06T10:00, the unit's clock being unset. So loader, kernel and systemd ran with no stock card: **only the display is dark**.
- `overlays/` holds **only `README.txt`: there is no `mipi-panel.dtbo`.** ROCKNIX's own README says R36S boards with the "new displays
  (2024)" need a proper `mipi-panel.dtbo` before the display works. This is the panel problem `PLAN.md` blocker 14 expected, found on the first try.
- `extlinux/extlinux.conf` lets `boot.scr` pick the dtb from the board's ADC value; the folder also has `extlinux.conf.r36s`, which names
  `rk3326-gameconsole-r36s.dtb` directly. Which dtb the unit really used is **not known** (the system's log was not readable).
- Kernel args include `quiet console=ttyS2,1500000 console=tty0`: a serial console at 1.5 Mbaud exists on the board (not tried).
- `-b` and TreeOS: not tried.

## What it means

- The loader, kernel and early user space of a mainline image start on this unit without the stock card: good for the first slice's base case.
- **Panels are the first real blocker, as expected**: an R36S with no matching overlay boots to a dark panel. Pockette must ship its panel data
  and not depend on the stock DTB at run time. For this spike the official route is to **generate the overlay from the original card's DTB**
  (`importpanel.py`, read-only on the original card).
- A dark screen with a working system is exactly the case the audible cues are for: here nothing told the user whether it had booted.
