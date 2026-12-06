# Bare bones: what Pockette's image contains and does not (decided 2026-12-06)

**The rule: nothing is in the image unless the menu, a port or the boot needs it, and every process that is not doing work uses no CPU.**
r3i6nos took ArkOS apart and kept a small LÖVE menu; Pockette does the same from the start, with Buildroot (`PLAN.md`), where
nothing is installed unless it is selected. TreeOS (measured in `SPIKE-RESULTS.md`) is the example of what to avoid: a full Debian with a
50-percent-of-a-core launcher, a sound stream running while idle, Weston, Ruffle, NetworkManager and Chinese fonts.

## The numbers to beat (targets, not measurements of Pockette; every one is checked on the unit)

| What | TreeOS 0.1.3 measured | r3i6nos measured | Pockette target |
|---|---|---|---|
| Idle draw, screen on, menu showing | about 3.8 W (1.04 A), launcher 50 percent of a core | **1.3 W** (`../r3i6nos/docs/POWER.md`, 2026-11-12, stock 4.4 kernel, 68 percent charge, nothing on the OTG port) | at or below r3i6nos's 1.3 W |
| Idle temperature | 76 to 80 C | not recorded here | under 50 C on a cool unit (to check) |
| Time from kernel start to the menu | 12.4 s (kernel 1.9 s, user space 12.3 s) | not recorded here | **under 5 s**, with a picture in the first 2 s |
| Memory in use when idle | about 216 MB of 978 MB | not recorded here | under 100 MB |
| Busy processes when idle | emulationstation 50 percent, `sugov` 21 percent | daemon 0.8 percent | **none above 1 percent**; load average under 0.1 |
| Sound stream when idle | open and running (exclusive) | not recorded here | **closed**; output is shared (dmix) |
| Root file system | not measured | not recorded here | a few hundred MB, listed package by package |

## What is in

1. **Bootloader and kernel:** U-Boot (v2025.10, our build), one kernel built for the RK3326 and this board only: built-in drivers for the panel, DSI, VOP, Panfrost, VPU
   (kept only if a port uses it), RK817 codec and charger, the pad, USB host (for the Ethernet adapter and storage), the SD card; no other board's drivers, no wireless drivers
   until a feature needs one, no unused file systems (ext4, vfat, exfat only), no debugging options in a release.
2. **Init and a shell:** BusyBox. A small init, not systemd, unless a port needs it (decided in the Buildroot item); every started service is on the list below.
3. **Graphics and sound:** Mesa Panfrost (GLES only, no Vulkan, no LLVM on the target), SDL2 on KMSDRM, ALSA with a shared output (`dmix` and a software volume),
   and **one root-owned helper that sets the speaker or headphone route from the jack and keeps the volume sane**.
4. **The menu:** r3i6nos's menu and theme, ported (first slice); it draws only when something changed and closes its sound stream when idle. Its runtime (LuaJIT, LÖVE 11.5) is in the image
   only because the menu is written in it; ports bring their own.
5. **The few services:** the battery and power reader, the jack and hot-plug watcher (events, not polling), `pockette-cue`, the first-run report. Nothing else starts at boot.
6. **A development switch, off by default:** a file on the boot drive (`ssh-on`, one empty file) starts an SSH server and a DHCP client for the USB Ethernet adapter, so a beta tester or the maintainer can get a log when the screen is dark.
   It is **off in a release**, and when on, the menu says so. (ROCKNIX had no such way in: its dark panel could not be inspected.)

## What is out

No desktop or window system (Weston, wgpu), no NetworkManager (a DHCP client is enough), no Bluetooth or Wi-Fi stack until a feature needs one, no Python or Perl in the image
(the report and cue tools are shell and C), no man pages, docs, info, locales or fonts beyond the English UI and ANSIapps Mono, no emulators, no EmulationStation, no themes, no Flash runtime, no kiosk or
browser, no package manager or compiler on the unit, no extra TTYs, no system logging to disk (a RAM log that the report copies to the boot drive), no swap on the card (zram only if it measures better), no cron or timers that wake it.
**Every port's runtime is its own optional package** (LÖVE 12, the DOS runtime, Pyxel, Solarus, and so on), added by the user, never in the base image.

## How it stays bare

1. **An allow-list:** the Buildroot defconfig lists every package; a build check fails if a package is added that is not in `docs/PACKAGES.md` with a one-line reason.
2. **A size budget** for the root file system and the kernel, checked in every build; going over fails the build, and raising a budget is a written decision.
3. **A boot-and-idle budget on the unit**, measured by the first-run report (`tools/spike/pockette-spike-report`): boot seconds, idle load, the process list, idle draw, memory; a release is blocked on it.
4. **`make legal-info`** lists every package and licence, which doubles as the inventory.

None of this exists yet: the numbers in the third column are targets, and nothing has been built.
