# Roadmap

Plan, blockers and assessments: `docs/PLAN.md`. Research: `docs/FIRMWARE-RESEARCH.md`. Nothing is built; nothing has run on
a unit. Order is the order to do them in. Ratings: S an hour or less, M a few hours to a day, L several days, XL a week or more.

## 0. Setup

- [x] Repository scaffolded (2026-12-06): CLAUDE.md, README, ROADMAP, docs, hub grant. Moved here from `r3i6nos-installer`
  after the maintainer split Pockette from r3i6nos (2026-12-06): Pockette ships its own installer.
- [x] Files moved to the repository root `~/Coding/pockette` (2026-12-06, this session). The scaffold's own `.git` (commit
  `562a580`) and `.gitignore` are still in the inner `pockette/` folder, because the sandbox refuses to move `.git`.
- [ ] [S] **Maintainer:** in a Terminal, `cd ~/Coding/pockette && rm -rf .git && mv pockette/.git pockette/.gitignore . && rm -rf pockette`
  (the outer `.git` has no commits and no remote; the inner one holds the scaffold's history). Then commit this session's
  edits, create the private GitHub repository and push.
- [ ] [S] First checkpoint (global rules: bump the version, commit, build, tag, push, rewrite `apps/pockette.md` without its
  `seeded:` line; `built: none (nothing to build)` until there is a build). Waits on the item above.
- [x] Hub grant (`.claude/settings.local.json`, ignored by git) and the hub entry `apps/pockette.md` exist.

## 1. Decisions (maintainer)

- [x] **Kernel route: mainline 6.12 LTS + Panfrost** (decided by the maintainer, 2026-12-06; `docs/PLAN.md`, blocker 1). The stock 4.4 stays only for r3i6nos's original-card plans.
- [ ] [S] **Pockette's shipping rules** (blocker 2): a kernel built from GPL source and the Rockchip boot binaries; write
  them into CLAUDE.md.
- [ ] [S] **Accept the `rkbin` terms and pick the DDR version** (blocker 3): v2.12 from rkbin, or v2.08 as ArkOS4Clone uses.
- [x] **How the macOS installer ships: direct download only** (decided 2026-12-06): signed and notarized as Scoreless Music,
  publisher ANSI Apps, bundle id `com.ansiapps.pockette-installer` (never changed once shipped). Raw disk writing needs
  administrator rights and the App Sandbox does not allow it (not tried).
- [x] **Installer: free and public. Image repo: private now, public at the first round of beta testing** (decided 2026-12-06).
  So the installer is a public app in `ansiapps-packages` terms: it takes committed copies made by `tools/sync.mjs`, only what
  `grants.toml` names, never a path (see the installer items in section 6).
- [ ] [S] **Licences:** one for the installer and one for the image's own code and recipes (GPL parts keep theirs); needed
  before the first public push of either, and before a `grants.toml` entry (the grant records a licence).
- [ ] [S] **What Pockette reuses from r3i6nos**, piece by piece (menu, the nine ports, LÖVE and the runtimes, DOS runtime).

## 2. Research (Claude, no unit)

- [ ] [S] Ask r3i6nos for the shared R36S build image (`needs r3i6nos:` in the hub entry, written 2026-12-06), with the extra
  packages a kernel, U-Boot and root file system build needs. Until r3i6nos's entry says it is delivered, builds stay as they are.
- [ ] [M] The unread: `px30.dtsi` (CPU top frequency, GPU table, RGA and VPU nodes), mainline U-Boot display init, licences of
  the Armbian loader and the panel-overlay repo, dArkOS scripts, ROCKNIX and TreeOS build files.

## 3. Spike (maintainer's unit)

- [ ] [S] Start the benchmark notes at the spike: stock figures for the rows of the README's Performance section (idle draw,
  boot seconds, CPU top frequency, GPU frame time on one SDL test), so mainline can be compared with them.
- [ ] [S] Boot ROCKNIX's RK3326 image (20261202 `-a`) and write down panel, sound, buttons, battery and GPU.
- [ ] [S] The same with TreeOS (Debian 13 + mainline; its cold-boot regression is marked pending).

## 4. First slice: our image to the menu on one unit (about 20-30 working days by r3i6nos's estimate)

Blocked on sections 1 to 3.

- [ ] [L] Kernel recipe: kernel.org 6.12 LTS plus pinned patches, CI cross-build in the shared build image once delivered,
  licence notices, GPL source offer. Config for speed (rule 19, kernel side): cpufreq governor and OPP table, `PREEMPT`
  level, zram, only the drivers the board has; a `-mcpu=cortex-a35` kernel build is to try, never `-march=native`.
- [ ] [L] Bootloader recipe (sectors 64, 16384, 24576) and the boot chain with a mainline `Image` and DTB.
- [ ] [L] Graphics: Panfrost under SDL KMSDRM; compare with the blob on the same ports.
- [ ] [L] Audio: the RK817 codec's controls differ from the vendor kernel's.
- [ ] [L] Input: joypad driver, new device identity. Face buttons must work before any panel is known (the carousel).
- [ ] [M] **Audible cues** (`docs/FIRST-RUN.md`): `pockette-cue` with `working` (soft ping every 4 s while a job runs), `done`,
  `attention`, `error`, `carousel-failed`; synthesised, volume capped and ramped, never the only report. Offline test renders
  each cue and checks length, peak and clipping (Mac, no unit); tuned by ear and checked for amp safety on the unit. Needs the audio item.
- [ ] [L] **First-run and the panel carousel** (`docs/FIRST-RUN.md`): no board file starts it; each panel in the table is shown
  with "press any face button if you can see this"; a press writes the board file; no press by the end of the table plays
  `carousel-failed`, retried at most twice, logged on BOOT. Panel 4 first. Reboot-per-candidate first, reprobe only if too slow.
  First slice has Panel 4 only, so it proves the flow, the cues and the board file, not the other panels. Needs input, audio, board-file format.
- [ ] [L] Power: battery, charger, jack, hot-plug.
- [ ] [M] Self-contained image, `SHA256SUMS`, signature, first-boot setup log on the boot drive.

## 5. Beyond the first slice

- [ ] [M] Debian 13 on the mainline kernel.
- [ ] [M] Benchmark harness on the unit (display load, CPU, GPU, memory, storage, boot, power); start at the spike.
- [ ] [XL] Panels beyond Panel 4: a panel table for the carousel, a board-name question, a boot-time picker, one owner per revision; each panel untested until an owner confirms it.
- [ ] [XL] Ports and runtimes re-tested on the new image; anything linking `librga.so.2` fixed or replaced.
- [ ] [XL] The tuning programme from the benchmarks (display load in the DOS runtime, CPU, GPU, memory, storage, power); ongoing.
- [x] README Performance section written with every row as used, not used or to try (2026-12-06; all untested).
- [ ] [M] README Performance section: replace each *to try* with the figures that decided it (needs the benchmark harness and the unit); required before any release.

## 5b. Going public (the image repo, at the first beta)

- [ ] [M] Public-readiness audit of the image repo: licence and source recorded for every vendored piece, GPL source offer
  in place, no Rockchip or other vendor binary beyond what its licence allows (`rkbin` terms accepted, notices kept), no ROMs,
  BIOS or proprietary emulator assets, no private paths, names or hub state in docs, and the whole git history checked,
  not only the tip. Waits on the licence and shipping-rule decisions.
- [ ] [S] Release the beta: make the repository public, publish the image with `SHA256SUMS`, say plainly what is untested
  (panels beyond Panel 4, every port) and where reports go.

## 6. The Pockette installer (macOS first; no original card)

- [ ] [M] Scaffold the app (Tauri; its own repo or folder, decided with the shipping decision; UI kit synced with
  `node ../ansiapps-packages/ui/kit/scripts/sync.mjs <app>` for `errors`, `progress`, `startup`, `theme` in the first commit;
  splash at once; read `ui/kit/docs/ui-rules.md` first; hub entry and `.claude/settings.local.json` grant for the new repo).
  No web build planned, so the PWA rule does not apply (it would if one is added).
- [ ] [S] Ask `ansiapps-packages` for a `grants.toml` entry (app, recipe, packages, licence, writes) so the public installer can
  take the shared card code as committed copies; the installer's own sessions may not edit that repo. Add it as a `needs
  ansiapps-packages:` line in the hub entry.
- [ ] [M] Shared card code: card-safety rules, disk listing, raw read and write, write order, read-back, as a package in
  `ansiapps-packages` taken by path by r3i6nos-installer if private, and as granted committed copies by this public installer (asked in the hub: `needs r3i6nos-installer`).
- [ ] [S] Board-file format: the panel name written to the boot drive.
- [ ] [M] Release fetch and verify: download only when the user starts it, `SHA256SUMS` and signature.
- [ ] [M] Flow: target card, optional system backup of a card that holds a stock layout, board name, image, write, read-back, eject, first boot.
- [ ] [M] macOS release script from Coupler's `scripts/build-release.sh`: universal, Developer ID, hardened runtime, notarized
  with the shared `scorelessmusic` profile on the maintainer's Mac, `spctl` check, stapled zip; never on CI, no Apple
  credentials in the repo; `<APP>_UNSIGNED=1` for local trying. Build the `.app` only unless a DMG is asked for.
- [ ] [L] Windows (raw disk with administrator and volume locking) and [L] Linux (`pkexec`); each tested on a real machine.
