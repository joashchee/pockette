# Pockette

ansiapps' own optimised CFW for the **R36S** handheld (RK3326): pocket computing on a handheld console. Built from the
ground up for the original R36S hardware, tuned for speed, and installed **without the original stock card** by its own
installer. Public and **pre-release**: our own Linux 6.12 kernel and Buildroot userland boot to the menu on one unit (on TreeOS's loader
for now), with sound, the pad, the panel, games in eight runtimes, and checks that measure them. The plan and the blockers are in
`docs/PLAN.md`, the order of work in `ROADMAP.md`, what changed in `CHANGELOG.md`.

It is separate from **r3i6nos**, which is installed from an original card by its own installer. Pockette runs every runtime r3i6nos ships,
with its input mapping and theme (`docs/RUNTIMES.md`, `docs/R3I6NOS-CARRYOVER.md`).

## What is in it

- **Kernel:** mainline 6.12 LTS with the R36S's device tree, panel, pad and sound (from TreeOS and Arch R), Panfrost for the GPU, and our
  own patches: the speaker route, the panel's ID, the CPU's top clocks (`docs/CLOCK.md`), the memory clock (`docs/MEMORY-CLOCK.md`) and the
  second card slot (`docs/DATA-CARD.md`).
  Every patch is pinned by hash in `NOTICE`.
- **Two images:** a small one (the menu, sound and the checks) and the graphics image (Mesa, SDL2 and SDL3, and the runtimes: LÖVE 11.5
  and 12.0, Solarus, AGS, Godot 3, Ren'Py, Pyxel and DOS). Nothing goes in unless the menu, a game or the boot needs it (`docs/BARE-BONES.md`,
  `docs/PACKAGES.md`).
- **The menu** (`docs/MENU.md`): Games, NTTFiles, DOS, Sound, Checks and reports, Graphics, Settings. Toasts for hot-plug events; a soft ping
  and a progress bar while a long check runs.
- **Two cards** (`docs/DATA-CARD.md`): a card in the second slot is the data card, for what is added day to day; games, DOS programs and
  saves on either. Settings > Data card shows, ejects and formats it.
- **NTTFiles** (`docs/NTTFILES.md`), a two-panel file manager and viewer, and **DOS**, a DOS prompt (`docs/DOS-RUNTIME.md`), or a program launcher in an image built with it (`docs/DOS-LAUNCHER.md`).
- **Checks that write their figures to the boot drive**, in a folder per unit: the device report, the Runtime check (a benchmark game per
  runtime, on Panfrost and on Arm's driver), the DOS IO Check, the Memory check, the Graphics compare.
- **Arm's Mali driver, optional:** the installer may fetch it to the user's card (opt-in, its licence shown); the image never ships it
  (`docs/GPU-SWITCH.md`).
- **The installer** (`installer/`): a macOS app (Tauri) that finds the newest release, checks its signature, and writes a card the user
  chose and confirmed. Built and tested on a Mac without a real card yet.

## Releases

Releases are published on this repository's GitHub Releases page. **Every release is a pre-release until the first beta**
(the first build that boots to the menu on an R36S with sound, input and the panel working); none has been published yet.
Each release carries `SHA256SUMS` and its minisign signature (`SHA256SUMS.minisig`, Ed25519); the installer checks them
against the public key in `installer/fetch` before it writes anything. The GPL source offer comes with every release.

## Licence

Own code MIT (`LICENSE`); kernel patches and drivers GPL-2.0; every vendored piece and its source in `NOTICE`. The name "Pockette" and its art are not licensed.

## Performance

Each row says *used*, *not used* (why) or *to try*, with the figures that decided it, weighed against battery use. Figures are from one unit
(the maintainer's, Panel 4) unless said; each *to try* is a roadmap item.

| Consider | Answer | Why, and what decides it |
|---|---|---|
| CPU governor | used | games and the checks run under the performance governor, schedutil otherwise. **On the unit it changed nothing** (DOS 69-96 % against 62-96 %, every game within a frame, 2026-12-08): schedutil already holds the top clock under load |
| CPU clock | used: 1416 for games and checks (default, decided 2026-12-09), 1296 for the menu and boot (standard) | mainline stops at 1296 MHz; our kernel adds 1416 at 1.35 V as a boost entry, used only for games and checks; *Settings > CPU speed for games* picks it. **1416 on the unit:** DOS kept up on 5 of 9 sound loads against 0-1 at 1296, for about +4 % draw (2.22 W against 2.13), 67-68 C peak, no throttling, three runs. **1512 MHz froze the unit the moment it was set, at 1.35 V (twice) and at Arch R's 1.40 V (once)**, so it is not offered (`docs/CLOCK.md`). Default stays 1296 until a longer run |
| Memory clock | to try | the loader leaves the DDR at 332 MHz and mainline cannot change it; Arch R's driver moves it to 528 MHz (its figures: copies about a third faster). In the kernel, with the *Memory check* (memtester) as the proof; built, not yet run (`docs/MEMORY-CLOCK.md`) |
| Real-time priority | used (DOS); to try (the other runtimes) | `SCHED_FIFO` 10 for DOSBox's sound thread, as r3i6nos does; only threads that block between buffers. The other runtimes: decided by underruns |
| More cores | to try | four Cortex-A35 on one clock; DOSBox's emulation is one thread. Measure per thread first, since synchronising can cost more than it gains |
| The CPU's own instructions | used (what we build); to try (the rest) | Everything the image builds (LÖVE, Solarus, SDL, LuaJIT, AGS, DOSBox) is built for the Cortex-A35 (DOSBox: its ARM64 recompiler, `-O3`); the kernel with it, and link-time optimisation for DOSBox, to try. Godot, Ren'Py and Pyxel are PortMaster's generic builds (to rebuild). **Never `-march=native`** (SIGILL on the unit) |
| GPU (Mali-G31) | used: Panfrost | Panfrost under SDL KMSDRM, OpenGL ES 3.1; 78.2 fps flipping to the panel. Arm's driver is about twice as fast on a heavy shader but **no faster in real games and slower at the heaviest loads** (LÖVE -14 to -21 %, Godot -12 to -17 %, two Runtime checks, 2026-12-08), so Panfrost is the default (`docs/GPU-SWITCH.md`). The GPU's clock stays at 200 MHz in most games: whether they are GPU- or CPU-bound is the next item |
| Video decoder and 2D engine | to try (decoder); not used (2D) | mainline has a Hantro decoder for the PX30 (not tried); there is **no RGA node** in mainline, so the 2D engine is not used, and anything linking `librga.so.2` black-screens |
| Runtimes | used | the Runtime check's figures on Panfrost at 0/200/1000/3000 moving squares (2026-12-08): LÖVE 11.5 and 12.0 78/78/78/66 fps, Solarus 77/78/70/30, Godot 73/78/60/25, Pyxel 60 throughout; AGS on its software renderer 60/60/34/14 (twice its OpenGL ES at load). Ren'Py draws in software only in PortMaster's build (5 fps with 200 images): to rebuild (`docs/RUNTIMES.md`) |
| Display | to try | the panel runs at about 77.4 Hz: pace frames to it, scan out through KMS with no extra copy, integer scaling of DOS modes. The Pad test (`docs/PONG.md`) measures it; not yet run on a unit |
| Storage | to try | the data card in the second slot (exFAT `noatime`, FAT with `flush`); its speed is not measured yet; ext4 mount options and read-ahead on the card; a data partition in the card's free space keeps Mesa's shader cache and the kernel's logs across restarts (built, not yet run: `docs/DATA-PARTITION.md`) |
| Power | measured; to try | **idle 1.26 W** in the menu on our kernel (target 1.3 W, met), games 1.7 to 2.2 W; deep idle, Wi-Fi and the battery log still to do |

**Boot:** the menu 2.69 s after the kernel starts on our kernel (target under 5 s; TreeOS takes 12.4 s). Details: `docs/SPIKE-RESULTS.md`.

Required before any release: every *to try* row replaced with figures. The programme is in `docs/PLAN.md`.

## What has run, and what has not

**On one R36S** (Panel 4, the maintainer's), as of 2026-12-08: our 6.12 kernel and both images boot to the menu (on TreeOS's loader); the
panel, the pad, the speaker and earphones; the unit's ID from its chip; the graphics switch both ways between
Panfrost and Arm's driver; four Runtime checks (every runtime ran its benchmark with sound on both drivers); DOSBox and IO Checker in four
DOS checks; three Clock checks (1416 MHz holds; 1512 froze at 1.35 and 1.40 V).

**Not yet on a unit:** our own loader (stage 2b), the data partition, the second card slot, NTTFiles, the DOS item, the volume keys on our kernel (they did not reach the menu), the memory clock, the Pad test, a USB Ethernet adapter on our kernel,
any panel but Panel 4, any second unit. **The installer** has not written a real card. **Nothing has run on Windows or Linux.**
