# Roadmap

Plan, blockers and assessments: `docs/PLAN.md`. Research: `docs/FIRMWARE-RESEARCH.md`. Nothing is built; nothing has run on
a unit. Order is the order to do them in. Ratings: S an hour or less, M a few hours to a day, L several days, XL a week or more.

## 0. Setup

- [x] Repository scaffolded (2026-12-06): CLAUDE.md, README, ROADMAP, docs, hub grant. Moved here from `r3i6nos-installer`
  after the maintainer split Pockette from r3i6nos (2026-12-06): Pockette ships its own installer.
- [ ] [S] Move this folder to `~/Coding/pockette`, create the private GitHub repository, push (maintainer; the build sandbox
  could not create the folder).

## 1. Decisions (maintainer)

- [ ] [S] **Kernel route.** Recommended: mainline 6.12 LTS + Panfrost (`docs/PLAN.md`, blocker 1).
- [ ] [S] **Pockette's shipping rules** (blocker 2): a kernel built from GPL source and the Rockchip boot binaries; write
  them into CLAUDE.md.
- [ ] [S] **Accept the `rkbin` terms and pick the DDR version** (blocker 3): v2.12 from rkbin, or v2.08 as ArkOS4Clone uses.
- [ ] [S] **What Pockette reuses from r3i6nos**, piece by piece (menu, the nine ports, LÖVE and the runtimes, DOS runtime).

## 2. Research (Claude, no unit)

- [ ] [M] The unread: `px30.dtsi` (CPU top frequency, GPU table, RGA and VPU nodes), mainline U-Boot display init, licences of
  the Armbian loader and the panel-overlay repo, dArkOS scripts, ROCKNIX and TreeOS build files.

## 3. Spike (maintainer's unit)

- [ ] [S] Boot ROCKNIX's RK3326 image (20261202 `-a`) and write down panel, sound, buttons, battery and GPU.
- [ ] [S] The same with TreeOS (Debian 13 + mainline; its cold-boot regression is marked pending).

## 4. First slice: our image to the menu on one unit (about 20-30 working days by r3i6nos's estimate)

Blocked on sections 1 to 3.

- [ ] [L] Kernel recipe: kernel.org 6.12 LTS plus pinned patches, CI cross-build, licence notices, GPL source offer.
- [ ] [L] Bootloader recipe (sectors 64, 16384, 24576) and the boot chain with a mainline `Image` and DTB.
- [ ] [L] Graphics: Panfrost under SDL KMSDRM; compare with the blob on the same ports.
- [ ] [L] Audio: the RK817 codec's controls differ from the vendor kernel's.
- [ ] [L] Input: joypad driver, new device identity.
- [ ] [L] Power: battery, charger, jack, hot-plug.
- [ ] [M] Self-contained image, `SHA256SUMS`, signature, first-boot setup log on the boot drive.

## 5. Beyond the first slice

- [ ] [M] Debian 13 on the mainline kernel.
- [ ] [M] Benchmark harness on the unit (display load, CPU, GPU, memory, storage, boot, power); start at the spike.
- [ ] [XL] Panels beyond Panel 4: a panel table, a board-name question, a boot-time picker, one owner per revision; each panel untested until an owner confirms it.
- [ ] [XL] Ports and runtimes re-tested on the new image; anything linking `librga.so.2` fixed or replaced.
- [ ] [XL] The tuning programme from the benchmarks (display load in the DOS runtime, CPU, GPU, memory, storage, power); ongoing.
- [ ] [M] README Performance section, filled with figures.

## 6. The Pockette installer (macOS first; no original card)

- [ ] [M] Scaffold the app (Tauri; UI kit `errors`, `progress`, `startup`, `theme`; splash; hub check).
- [ ] [M] Shared card code: card-safety rules, disk listing, raw read and write, write order, read-back, as a package in
  `ansiapps-packages` used by this installer and by r3i6nos-installer (asked in the hub: `needs r3i6nos-installer`).
- [ ] [S] Board-file format: the panel name written to the boot drive.
- [ ] [M] Release fetch and verify: download only when the user starts it, `SHA256SUMS` and signature.
- [ ] [M] Flow: target card, optional system backup of a card that holds a stock layout, board name, image, write, read-back, eject, first boot.
- [ ] [M] macOS release script: universal, Developer ID, notarized on the maintainer's Mac.
- [ ] [L] Windows (raw disk with administrator and volume locking) and [L] Linux (`pkexec`); each tested on a real machine.
