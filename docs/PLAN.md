# Pockette: plan, blockers and order (started 2026-12-06)

**Decided 2026-12-06 (maintainer): shipping rules, rkbin terms (DDR v2.12 first), licences (MIT own code, GPL-2.0 kernel parts) and reuse of r3i6nos as in `ROADMAP.md` section 1; mainline 6.12 LTS + Panfrost; the macOS installer ships as a direct download only. First slice also has audible cues and a panel carousel: `FIRST-RUN.md`.**

**Pockette is ansiapps' own optimised R36S CFW for pocket computing on a handheld console**: built from the ground up for the
original R36S hardware, installed with **no original stock card**, tuned for speed, running native ports and runtime-based
ports. It is separate from **r3i6nos**, whose own installer keeps the two original-card plans
(`original-system`, `original-full`) and takes the vendor kernel, modules, boot files and Mali blob from the user's own
card. Pockette takes none of that and **ships its own installer** (section 6 of `ROADMAP.md`). Decided 2026-12-06: Pockette
lives in its own repository (this one); how much of r3i6nos (menu, ports, runtimes) it reuses is decided per piece.

**Rules that bind this plan** (the maintainer's, 2026-12-06): every R36S build moves to one shared build image owned by
r3i6nos once it is delivered (not built yet); rule 19's performance rows are in the README's Performance section; the
installer follows the shared UI rules and the macOS signing pipeline (`scorelessmusic` notarytool profile).

Sources: `FIRMWARE-RESEARCH.md` (what other firmwares do; read from public pages, nothing run),
r3i6nos's `docs/MAINLINE-KERNEL.md` (the maintainer's estimate), r3i6nos's `docs/PERFORMANCE.md` (rule 19).
**Nothing in this plan has run on a unit.**

## Verdict

**Feasible, in stages. Nothing is built yet.** The installer's part is small; almost all
of the work is the image, which is this repository's. Four things decide it:

1. **Pockette's own shipping rules, which are the maintainer's to set.** r3i6nos rule 2 forbids r3i6nos shipping a kernel,
   bootloader, boot files, modules or Mali blob, and binds r3i6nos only. A Pockette image has to contain a kernel and a bootloader. With a kernel built from GPL source and Panfrost (open),
   the kernel, modules and blob stop being vendor files; the bootloader's Rockchip DDR/miniloader/trust binaries (`rkbin`)
   still are. **Read 2026-12-06:** Rockchip's `rkbin` LICENSE ("Copyright 2017-2023 Rockchip Electronics") grants a non-exclusive licence to use, copy and distribute the software, forbids reverse engineering and removing notices, and says nothing specific about the DDR or miniloader files; on its face it allows shipping them in an image (a reading, not legal advice). r3i6nos's MAINLINE-KERNEL.md already says its own rule 2 would shrink to
   "the bootloader and the card's panel data".
2. **The kernel route.** Only mainline avoids every proprietary userland piece. Evidence it works on the R36S: TreeOS
   (Debian 13, mainline 6.15.6 on hardware, Mesa 25 Panfrost, GLES 3.1), ROCKNIX (mainline, Panfrost or libmali, release
   20261202), Arch-R (6.12 LTS), nixos-r36s (6.19+, Panel 4 only). The 4.4 route (dArkOS builds it from
   `christianhaitian/linux`, branch `rg351`) is also built from source, but needs the proprietary Mali blob, so it fails Pockette's no-vendor-files goal.
3. **Panels.** Without a stock card there is no stock DTB to derive the panel from (ROCKNIX and Arch-R generate their overlay
   from it). Variants must be shipped and chosen: only **Panel 4** is known to work, on the maintainer's one unit.
4. **A unit to test on.** Everything below waits on the spike on a real R36S.

## Pieces, who owns them, where they stand

| Piece | Choice and evidence | Owner | State |
|---|---|---|---|
| Kernel | mainline 6.12 LTS plus R36S patches (ROCKNIX recipe, TreeOS's own dts and DSI panel driver, Arch-R's GPL joypad driver). Build with `ARCH=arm64` set (TreeOS's `olddefconfig` without it silently built x86) | Pockette | not started |
| Bootloader | three pieces at sectors 64, 16384 and 24576 (ArkOS4Clone). Sources seen: rockchip-linux U-Boot + `rkbin`; Armbian's `u-boot-rockchip.bin` (nixos-r36s: mainline U-Boot lacks display init). `rkbin` licence read (above); files exist for both chips: `rk3326_ddr_333MHz_v2.12.bin`, `px30_ddr_333MHz_v2.12.bin`, miniloader v1.35-1.40, `rk3326_bl31_v1.37.elf`, `rk3326_bl32_v2.21.bin` (ArkOS4Clone's build uses DDR v2.08, so the version is a choice) | Pockette | not started |
| Panels | an overlay per panel in the image (ROCKNIX's `mipi-panel.dtbo` approach), chosen from a board name the installer asks for (printed under the back cover, as ZyperOS does) and written to a small file on BOOT; plus a first-run **panel carousel** with audible cues (`FIRST-RUN.md`) and a boot-time picker (R3XS: hold R1 + a direction) | Pockette + installer | not started |
| Userland | Debian 13 trixie (dArkOS, ArkOS4Clone, TreeOS use it); armhf libraries for 32-bit PortMaster ports (dArkOS includes them) | Pockette | Debian 12 in r3i6nos today |
| GPU | Panfrost under SDL KMSDRM; GLES 3.1 reported by ROCKNIX and TreeOS. Not measured against the blob | Pockette | to benchmark |
| Ports and runtimes | all current ones were built for Debian 12 and the Mali blob: LÖVE 11.5 and 12.0, native apps, the DOS runtime, Pyxel, Ren'Py, Solarus, AGS, Godot 3. Anything linking `librga.so.2` breaks on mainline (TreeOS's black screen) | r3i6nos | re-test all |
| Release | image + `SHA256SUMS` (+ signature), card size minimum, panel file format | Pockette | not started |
| Installer | no original card, optional backup of the target, board choice, hash-verified image, write, read-back, first-boot log | Pockette (this repo) | not started |

## Userland base: Buildroot (decided 2026-12-06; researched the same day)

A second assistant suggested **Buildroot** with Debian as an optional layer, and said an R36S-specific mainline Linux, U-Boot and
Buildroot path exists. **I could not confirm that path**: searches found no R36S or RK3326 Buildroot tree. What exists:
Buildroot itself (real, mature; `br2-external` trees keep a board's files outside it); **TiniLinux** (`haoict/TiniLinux`, a
Buildroot external tree for H700 and RGB30 handhelds with Panfrost, SDL2 KMSDRM and a read-only squashfs root, kernel 7.0.x,
patches taken from ROCKNIX; its RGB30 board is RK3566, **no R36S board**); and the R36S boards of ROCKNIX, TreeOS and nixos-r36s read earlier.
Unverified: any claim that LCD, GPU, sound, controls, USB Ethernet and battery all work in one Buildroot tree on the R36S.

| | Buildroot base | Debian 13 base |
|---|---|---|
| Fits | small, predictable, fast boot, reproducible, no package manager at run time; `make legal-info` lists every licence and source, which the shipping rules need; the menu and the cue tool need no desktop | what r3i6nos's ports, LÖVE and the DOS runtime were built for (Debian 12 today); apt for users; armhf libraries for 32-bit PortMaster ports |
| Costs | every package is built from source by us (LÖVE is not known to be a Buildroot package: **unchecked**); a user cannot `apt install`; 32-bit ports need a multilib or a separate 32-bit root; Mesa's Panfrost option was reported to pull in LLVM (a Buildroot issue, check the version) | bigger image and boot, more background services to trim, licences and sources harder to list |
| Same either way | kernel 6.12 with the ROCKNIX and TreeOS patches, U-Boot v2025.10, panels, audio cues, carousel | |

**Decided: Buildroot builds the base image; Debian 13 is an optional layer** (a second root or a chroot on the games
partition) for the ports that need glibc packages. Decide at the spike's report; the kernel and bootloader recipes do not depend on it.

## The optimisation programme (rule 19, benchmark first)

Nothing here is a claim; each row is *measure, then decide*, with the figures going into the README's Performance section.

| Area | What to try | How it is decided |
|---|---|---|
| **Display load** | the panel's own refresh is stated as **77.378 FPS** on ROCKNIX's R36S page: pace frames to it, not to 60. Scan out directly through KMS with no extra copy; integer scaling of 320x200 DOS modes; software surface vs GLES texture; vsync on or off; DOS `cycles` and frame skip per game | frame time, CPU % per core and battery draw per mode, on the unit |
| DOS runtime | DOSBox built `-mcpu=cortex-a35` (never `-march=native`: SIGILL on the unit, 2026-12-05); per-game `r3i6nos-dos.conf` profiles from the numbers | audio underruns, frame time, the IO Checker's voice counts (97% at 50 voices today) |
| CPU | `-mcpu=cortex-a35` for the hot packages (SDL2, Mesa, LuaJIT, ffmpeg, DOSBox); governor and OPP table (mainline may cap below the vendor's 1512 MHz); four cores only after per-thread measurement | per-thread load, frame time, temperature |
| Real-time | `SCHED_FIFO` for sound threads (granted on the unit today); limits set in the image | underruns at 128/256 frames |
| GPU | Panfrost vs blob on the same ports (KlamANSI 33 ms target is in r3i6nos) | frame time per port |
| VPU and RGA | **measured 2026-12-06 (TreeOS): the VPU registers an encoder and a decoder; no RGA lines.** Mainline's Hantro driver has a `px30_vpu_variant` (JPEG encode, MPEG2, VP8 and H.264 decode; the compatible table and `px30.dtsi` node were not read); the 2D engine (RGA) is unconfirmed: **to check**, not claimed | decode of the streaming samples |
| Memory and storage | 1 GB RAM: zram, `vm.*` settings, tmpfs sizes; ext4 mount options and read-ahead on SD; boot time (`systemd-analyze`) | idle RAM, load times, boot seconds |
| Power | the other side of every row (rule 14): idle draw, Wi-Fi off, deep idle | battery log |

A `bench/` harness that runs these on a unit and writes one report is the first deliverable of the programme; it
lives in this repository (`bench/`, not yet created). "Display load in the DOS runtime" is read here as the
CPU, GPU and power cost per frame of the runtime's output path; say if something else was meant.

## The Pockette installer's flow

1. Choose **pockette**. Nothing from an original card is needed, so the first step is the target card.
2. If the target card already holds a stock R36S layout, **offer the system backup** (`original-system`) first: it is the
   user's data and the installer never erases it unasked (rule 7).
3. Ask the board name (look at the back of the console), show what was chosen, write it to BOOT after the image.
4. Image: from the release, hash and signature checked, or a file the user picks. A Pockette image carries its bootloader, so the
   host injects nothing; the write order is the same (empty table first, real table last) with a full read-back.
5. Eject, first boot, the setup log on BOOT (what ran, hashes) for support.

It can only be finished once there is an image that carries all of this.

## Blockers, easiest first (assessed 2026-12-06)

Effort is the hands-on work left once nothing blocks it (S an hour or less, M hours to a day, L several days, XL a week or
more). "Waits on" is what stops it now. Items that clear together are grouped.

**Group 1: decisions only the maintainer can make (S each; they unblock everything below)**

| # | Blocker | Assessment | Recommendation |
|---|---|---|---|
| 1 | **Kernel route for Pockette** | mainline is the only route with no proprietary userland; 4.4 built from source still needs the Mali blob | **mainline 6.12 LTS + Panfrost**; keep the stock 4.4 for plans 1 and 2. Libmali optional, fetched by the installer onto the user's card (decided 2026-12-07; `ROADMAP.md`) |
| 2 | **Pockette's shipping rules** | a Pockette image must hold a kernel and a bootloader; r3i6nos's rule 2 forbids both for r3i6nos and does not bind Pockette | Pockette gets its own rule: a kernel built from GPL source (licence and source recorded, GPL offer) and the Rockchip boot binaries; plans 1 and 2 keep taking the vendor files from the user's card, under rule 2 |
| 3 | **Accept the `rkbin` terms and pick the DDR version** | licence read: distribution allowed on its face; DDR v2.12 (rkbin) vs v2.08 (ArkOS4Clone) is a stability choice | accept, record it, start from v2.12 and test on the unit |
| 3a | ~~Where Pockette lives~~ | **decided 2026-12-06 (maintainer): this repository** (`pockette`), with its own installer | done; what it reuses from r3i6nos is decided per piece |

**Group 2: facts Claude can still fetch (M together; no unit needed)**

| # | Blocker | Assessment |
|---|---|---|
| 4 | ~~`px30.dtsi`~~ **read 2026-12-06** | CPU tops at 1296 MHz (ROCKNIX adds 1416 turbo), GPU 480 MHz, VPU node yes, **no RGA node**: see `FIRMWARE-RESEARCH.md` |
| 5 | ~~Mainline U-Boot display init~~ **read 2026-12-06** | ROCKNIX builds U-Boot v2025.10 itself with `rk3326-handheld_defconfig` (video and display on); the bootloader is ours to build, from source |
| 6 | Licences: the Armbian loader is **not needed** (we build U-Boot); ROCKNIX software GPL-2.0 but its branding is CC BY-NC-SA | take code only, never branding; ROCKNIX's `importpanel.py` licence still to read |
| 7 | ~~dArkOS, ROCKNIX and TreeOS build files~~ **read 2026-12-06** | sectors 64, 16384, 24576 confirmed; dArkOS stays the 4.4 route; TreeOS facts in `FIRMWARE-RESEARCH.md` |

**Group 3: needs the unit (S to M each; maintainer, with Claude reading the results)**

| # | Blocker | Assessment | Recommendation |
|---|---|---|---|
| 8 | **The spike**: boot ROCKNIX's RK3326 image (release 20261202, `-a` image) on the unit | half a day (r3i6nos's own figure); the one result that decides panel, sound, buttons, battery and GPU on mainline | **do it first, in parallel with, not after, trials T1-T5**: Pockette does not use the carrier boot, so T1-T5 do not gate it |
| 9 | TreeOS on the unit | its cold-boot regression is marked "still pending"; Debian 13 plus mainline is exactly this plan | second spike, after 8 |

**Group 4: Pockette is built (L; about 20-30 days for the first slice by r3i6nos's estimate for the mainline work; tracked in Pockette's ROADMAP)**

| # | Blocker | Assessment | Waits on |
|---|---|---|---|
| 10 | Kernel recipe: kernel.org 6.12 LTS + pinned ROCKNIX/TreeOS patches, CI cross-build, licence notices, `ARCH=arm64` set | 4-7 days | 1, 2, 8 |
| 11 | Bootloader recipe (sectors 64, 16384, 24576) and boot chain with a mainline `Image` and DTB | 4-6 days | 3, 5, 6, 8 |
| 12 | Graphics (Panfrost under SDL KMSDRM), audio (RK817 codec controls differ), input (joypad driver, new GUID), power (battery, charger, jack) | 3-8 days each | 10, 11 |
| 13 | Self-contained image, `SHA256SUMS`, signature, first-boot setup log | 2-3 days | 10-12 |

**Group 5: calendar and testers (XL)**

| # | Blocker | Assessment | Recommendation |
|---|---|---|---|
| 14 | **Panels beyond Panel 4** | one unit; nixos-r36s supports only Panel 4; ROCKNIX and Arch-R need panels' overlays from the stock DTB, which a Pockette install has not got | ship a panel table, ask the board name in the installer, add a boot-time picker; recruit owners per revision; **mark each panel untested until an owner confirms it** |
| 15 | **Ports and runtimes re-test** | nine ports, LÖVE 11.5 and 12.0, the DOS runtime, Pyxel, Ren'Py, Solarus, AGS, Godot 3 were all built for Debian 12 and the Mali blob; anything linking `librga.so.2` breaks | after 13; one report per port |
| 16 | **Benchmark harness and the tuning programme** (display load, DOS runtime, CPU, GPU, memory, storage, power) | the harness is M; the tuning never ends | start the harness at the spike, so mainline and blob are compared on the same ports |

**Group 6: the Pockette installer's own work (unblocked now on files)**

| # | Item | Effort |
|---|---|---|
| 17 | Pockette flow pipeline tested on a synthetic release: verify hash, write order, board file, read-back (card code shared with r3i6nos's installer) | M |
| 18 | Board-file format (panel name on BOOT), agreed with Pockette | S |
| 19 | Release fetch and verify (user-started download only, `SHA256SUMS` and signature) | M |
| 20 | The installer's first screen (target card, board name) with time estimates | S, after the Tauri scaffold |

## Where it stands, and what to do next (2026-12-07)

Section 1's decisions are made, the spike is done, and the stage 1 image (our Buildroot userland on TreeOS's kernel and loader)
boots to the menu on the unit in 2.9 s. So the plan's groups 1 to 3 are done, and group 6's items 17 to 20 are written (the card
flow, the board-file format, the signed-release fetch, the board step); none has written a real card.
**Update 2026-12-13:** TreeOS's loader is the bootloader for test cards (the maintainer, `CARD-IMAGE.md`); a release still needs a loader with source.
**Update 2027-01-01:** Pockette's own loader, with published source, has started both units and is the default; what is left before the first release is at the top of `ROADMAP.md`.

**The critical path is now group 4, our own kernel and loader**, in two steps: **2a** our 6.12.121 kernel and dts on TreeOS's loader
(built 2026-12-07, not yet run; `ROADMAP.md` section 4), then **2b** our U-Boot and `rkbin` and a whole-card image. Everything the
beta needs (graphics, the menu port, audio, input, carousel, power) sits on 2a. Items the beta does not need moved to section 5.
Decided 2026-12-07: Panel 4 only for now, kernel stays on 6.12 LTS. What the maintainer can clear quickly: the 2a boot with its sound and power checks (section 3) and
the installer's three Mac tries (section 6). The sound sitting was retired the same day (`UNIT-SESSION.md`).

## What to do first (2026-12-06; done)

1. Decisions 1-3 and 3a (one sitting). 2. The spike (8) in parallel with group 2 and 17-19. 3. Only then commit Pockette to the
first slice (10-13). Groups 4 and 5 need the maintainer's unit: **the Pockette installer cannot be finished alone, and
nothing can ship before group 4 delivers an image.**

The whole kernel-and-image side is about **40-75 working days** by MAINLINE-KERNEL.md's own estimate (plus or minus half).
