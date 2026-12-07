# Roadmap

Plan, blockers and assessments: `docs/PLAN.md`. Research: `docs/FIRMWARE-RESEARCH.md`. Nothing is built; nothing has run on
a unit. Order is the order to do them in. Ratings: S an hour or less, M a few hours to a day, L several days, XL a week or more.

## 0. Setup

- [x] Repository scaffolded (2026-12-06): CLAUDE.md, README, ROADMAP, docs. Moved here from r3i6nos's installer repository
  after the maintainer split Pockette from r3i6nos (2026-12-06): Pockette ships its own installer.
- [x] Files moved to the repository root (2026-12-06), from the scaffold's inner `pockette/` folder (commit `562a580`).
- [x] Repo layout fixed and pushed to `joashchee/pockette`, then private (2026-12-06).
- [x] First checkpoint v0.0.1 (2026-12-06): `VERSION`, tag; nothing to build.
- [x] The maintainer's local tool settings and notes (`.claude/settings.local.json`, `CLAUDE.local.md`) are ignored by git.

## 1. Decisions (maintainer)

- [x] **Kernel route: mainline 6.12 LTS + Panfrost** (decided by the maintainer, 2026-12-06; `docs/PLAN.md`, blocker 1). The stock 4.4 stays only for r3i6nos's original-card plans.
- [x] **Pockette's shipping rules** (decided 2026-12-06): the image holds a kernel built from GPL source (licence, source and
  pinned hash recorded; GPL source offer with every release; patches pinned by hash); no ROMs, BIOS files, proprietary
  emulator assets or Mali blob; Rockchip boot binaries on the terms below. r3i6nos's rule 2 binds r3i6nos only.
- [x] **rkbin terms accepted; DDR v2.12 first** (decided 2026-12-06): fetched at build time from `rockchip-linux/rkbin`, pinned by
  commit and SHA-256, never committed to git, shipped inside the image with their `LICENSE` and notices; try v2.08 only if the
  unit is unstable. A lawyer's look is optional insurance before the public beta (the reading is not legal advice).
- [x] **Reuse from r3i6nos** (decided 2026-12-06): first slice, the menu and theme (MIT) only, ported to mainline; after it, the
  nine ports and LÖVE one at a time as each is re-tested (anything linking `librga.so.2` fixed or dropped); the DOS runtime with
  its GPL notice and source; nttplay and nttview (proprietary, R36S-only grant) only as binaries from r3i6nos's releases, never in this repo.
- [x] **Licences** (decided 2026-12-06): installer MIT; image repo's own code MIT (`LICENSE`, `NOTICE`); kernel patches, dts
  and drivers GPL-2.0; third-party code keeps its own licence; the name "Pockette" and its art are reserved.
- [x] **Beta trigger** (decided 2026-12-06): the first beta is when the first slice boots to the menu on the maintainer's
  unit with working sound, input and Panel 4.
- [x] **Public early; releases on GitHub** (decided by the maintainer, 2026-12-07): the repository goes public before the beta
  (was: at the beta), so the installer can fetch releases with no token. Releases are GitHub Releases on this repository, every
  one marked **pre-release** until the first beta, each with `SHA256SUMS`, its minisign signature and the GPL source offer. The
  installer trusts the release key, not the host. Old commits keep the folder names of the maintainer's machine; accepted.

## 2. Research (Claude, no unit)

- [x] Asked r3i6nos for the shared R36S build image (2026-12-06), with the extra packages a
  kernel, U-Boot and root file system build needs. Until r3i6nos's entry says it is delivered, builds stay as they are.
- [x] Read 2026-12-06 (`docs/FIRMWARE-RESEARCH.md`): `px30.dtsi`, U-Boot display init, ROCKNIX, TreeOS and dArkOS build
  files. Result: CPU 1296 MHz mainline (1416 turbo in ROCKNIX), no RGA node, the bootloader is built by us from U-Boot v2025.10.
- [x] Licences read (2026-12-06): ROCKNIX software GPL-2.0 (its licences folder lists the non-commercial licences for
  branding and some bundled emulators, not used), generic DSI driver and `importpanel.py` GPL, TreeOS's repo under the kernel's
  GPL-2.0 text, rkbin `nonfree` (Rockchip's own licence; shipped as binaries, as decided).
- [x] Pins and the keep/drop list for ROCKNIX's patches written: `docs/PINS.md` (proposed; the patches are not read in full or applied).
- [x] **Kernel: stay on 6.12 LTS for the first slice, re-decide at the spike's report** (decided 2026-12-06; `docs/PINS.md`).
- [x] **Userland base: Buildroot** (decided 2026-12-06): Buildroot builds the whole image from source (kernel, U-Boot, root file system, menu,
  cue tool), `make legal-info` supplies the licence and source list; Debian 13 stays an optional layer for ports that need it (section 5).
  Its first items are in section 4.
- [x] `tools/spike/pockette-spike-report` written (2026-12-06): one report per boot on the FAT partition, tested on a Mac and in dash against a fake /proc and /sys; **not run on a unit**.
- [x] TreeOS 0.1.3 booted, measured by the report tool over SSH (results in `docs/SPIKE-RESULTS.md`).
- [x] Guided checks run once on TreeOS (buttons all work, pad codes recorded; the speaker cues were **not heard**, `docs/SPIKE-RESULTS.md`).
- [x] Why the cue tones were silent: the mixer sent them to HP at -48 dB (`Playback Mux` = HP, Master 125 of 255), see `docs/SPIKE-RESULTS.md`.
- [ ] [M] Shared sound output in the image (ALSA dmix and softvol, or a tiny server) so the menu, the cue tool and ports can all play; the menu closes its stream when idle. TreeOS's ES holds the card exclusively and idles with the stream running (`docs/SPIKE-RESULTS.md`).
- [x] **Menu launcher with the toast, the device report and the sound check** (2026-12-07, `docs/MENU.md`): `pockette-menu`, `pockette-hotplug` (follows the jack and **re-applies the route and the speaker's charge pump on every change**, the volume keys, power and battery), `pockette-report`, `pockette-sound-check`; feature parity with r3i6nos's hot-plug toast. Tested against fakes with dash and bash only; **never run on a unit**, not tested with BusyBox ash.
- [x] First unit run of the menu (2026-12-07): route, pump, volume keys and toasts work; nothing heard (the check tone may be inaudible), no jack change seen, USB audio impossible (no `snd-usb-audio` in TreeOS's kernel). Added the loud and forced output tests, Jack watch and Kernel log (`docs/MENU.md`).
- [x] **The speaker plays on the HP route** (2026-12-07, the maintainer): default route is now HP always, volume default 150, cap 190 (`pockette-sound`, `docs/R36S-AUDIO.md`). The `AHP_CP` pump write stays only for the SPK and `jack` policies.
- [x] Speaker lab on the unit (2026-12-07, twice): SPK route needs `0x3d` = 0x80 and `0x2f` = 0x00 besides the pump; HP route plays through the speaker at Master 130. Sound check made audible and independent of the jack detect (A = "I plugged it in").
- [x] Channels found on the unit (2026-12-07): speaker is left-only; earphones only left; the jack cuts the speaker in hardware. Default ALSA device mixes to mono (`/etc/asound.conf`, checked to parse with the image's alsa-lib; not heard on a unit); Right earphone lab added.
- [ ] [S] On the unit: Right earphone lab with earphones in; if a step makes the right sound, `pockette-sound` writes it on the HP route (until a codec driver patch), and decide whether the default stays mono.
- [ ] [S] On the unit with the new image: Sound check (does the speaker go silent with headphones plugged in? is the 3.5 mm output loud and clean?), then Jack pin scan; if the speaker keeps playing with headphones in, the jack does not cut it and the route needs the detect fixed (device tree) or a manual setting in the menu.
- [ ] [S] Is the speaker on an external amp fed from HPL (hypothesis in the R36S notes, 2026-12-07 research digest)? Read the stock and TreeOS dts for an amp enable GPIO or `use-ext-amplifier`, and watch `/sys/kernel/debug/gpio` (gpio 86) while plugging; if so, the codec patch powers the HP stage for the speaker instead of using SPK.
- [ ] [S] Cue and tone levels: the cues (0.12 of full scale) at Master 150 may be too quiet to hear; tune by ear.
- [ ] [S] On the unit: run Speaker loud test, Headphone test (forced) with headphones plugged and Jack watch while plugging and unplugging; bring back `output-test-*`, `jack-watch-*`. Decide from them: too quiet (raise the default and the cues), detect pin wrong (device tree or driver), or a real output fault.
- [ ] [L] USB headphones: our own 6.12 kernel needs `snd-usb-audio` (the TreeOS kernel on the card has none); with it, route to the USB card as r3i6nos does (`docs/SOUND.md` there).
- [ ] [S] Boot the image with the menu on the unit (`image/reflash.sh`), run the menu's Sound check twice (once cold, once after a warm reboot), bring back `sound-check-N.txt`: does the route follow the jack by itself, is the pump on after each change, do the two jack readings agree, does the toast come, do the volume keys work. Fix what the file shows (BusyBox `read -t`, the evtest lines, the control names, the panel's console size).
- [ ] [M] If the sound check shows the follower fixes the toggle, write the **codec driver patch** (power the charge pump on the speaker route) and drop the userland workaround; if it does not, the register log says where to look.
- [ ] [S] Ports and runtimes show the toast: DOS and any port read `/run/pockette/events` (a tiny reader, not a copy of the menu's).
- [ ] [S] The toast's status glyph and the other hot-plug events (USB, Wi-Fi, card in and out) once the image has them.
- [ ] [S] Re-run the sound check, with ES stopped for it (`PK_STOP_SERVICE=treeos-emulationstation.service`), with `Playback Mux` on SPK and a moderate volume (`guided-checks.py <ip> tree sound`): are the cues audible, how loud, any pop. Then headphones.
- [ ] [S] Spike by hand on TreeOS: stopwatch to the launcher, every button and stick, speaker and jack with pops, warm and cold reboot, power off, 30 minutes of idle battery fall (the report's `notes.txt`), then re-run the report on a cool unit for a clean thermal figure.
- [ ] [M] Idle power (rule 14): TreeOS idles at about 1.04 A and 76 to 80 C (launcher 50 percent of a core, `sugov:0` 21 percent); Pockette's menu and governor must beat it. Measure with the USB Ethernet adapter out and the backlight at a fixed level, to split the adapter and screen from the launcher.
- [ ] [M] Thermal: read the trip points and the cooling behaviour (4 busy cores reached 85 C and 816 MHz); decide the governor and sustained-clock policy before any speed claim.
- [x] (done) Spike: flash TreeOS 0.1.3 on the spike card, boot with the USB Ethernet adapter, run `tools/spike/collect-over-ssh.sh <ip> tree` (docs/SPIKE.md). ROCKNIX `-a` and `-b` booted to user space with a dark panel and no way in; first-slice item: Pockette's image must never be silent when the screen fails (cues, a network or serial route on by default, the report on the boot drive).
- [ ] [S] ROCKNIX's dark panel (`-a` and `-b`) is left unsolved on purpose: cause unknown (overlay not applied, driver or device tree); TreeOS shows the panel works, so Pockette follows TreeOS's panel path. Retry only if serial or a way to enable ROCKNIX's SSH appears.
- [ ] [M] **Where the panel table comes from, and may it ship:** the six stock variants import with ROCKNIX's tool; decide whether init sequences read from a vendor firmware may be shipped in a public image, or must be taken from ROCKNIX's/mainline panel drivers (GPL) or re-measured; record the licence in `NOTICE`.
- [x] Report tool installed and run on TreeOS (3 runs over SSH); ROCKNIX could not be reached (no open ports with a dark panel).
- [x] Benchmark baselines taken from TreeOS (boot, CPU, GPU, memory, idle power, heat, storage): `docs/SPIKE-RESULTS.md`, README Performance. Still to repeat on a cool unit with the adapter out.
- [x] ROCKNIX RK3326 `-a` and `-b` booted to user space on the unit; panel dark with the generated overlay (`docs/SPIKE-RESULTS.md`).
- [x] TreeOS 0.1.3 booted with a working panel; report collected (`docs/SPIKE-RESULTS.md`).

## 4. First slice: our image to the menu on one unit (about 20-30 working days by r3i6nos's estimate)

Blocked on sections 1 to 3.

- [ ] [S] **Bare-bones budget** (`docs/BARE-BONES.md`): write `docs/PACKAGES.md` (the allow-list, one reason a line), the size budget for the root file system and kernel, and the boot, idle load, memory and idle draw budget.
- [ ] [M] Build checks: the build fails on a package not in the allow-list and on going over the size budget; the first-run report prints the on-unit budget (boot seconds, idle load, process list, memory, idle draw) and a release is blocked on it.
- [ ] [S] Development switch: a file `ssh-on` on the boot drive starts SSH and DHCP for the USB Ethernet adapter; off by default, the menu shows when it is on (so a dark panel can be inspected).
- [x] Stage 1 image written (`image/`, 2026-12-06): Buildroot 2026.02.3 external tree, defconfig checked against its option names, Docker build, reflash script, boot screen, cues, report and dev SSH switch. **Never built or run.**
- [x] Stage 1 rootfs **built** in Colima (2026-12-06, about 25 min first time, 2 min after): 160 MB ext4, 22 MB used, `e2fsck` clean, only our six init scripts, the cues, the report tool and the dev SSH switch checked by listing the image. Bugs found by reading it and fixed before any flash: Buildroot's own dropbear, syslogd and crond scripts would have started; no /boot directory.
- [x] TreeOS modules saved (75 MB, 1,281 modules), cut to the 6 the image uses (`modules.allow`, 284 MB to 3.6 MB), image rebuilt with them: `e2fsck` clean, 27 MB used.
- [ ] [S] Finish stage 1: `image/reflash.sh`, boot, collect (`image/README.md`); then fix what it shows.
- [ ] [M] **Buildroot external tree** (`br2-external`, in this repository): an RK3326 defconfig (aarch64, Cortex-A35 flags, kernel 6.12 with TreeOS's dts, panel
  and joypad drivers, U-Boot, Mesa with Panfrost, SDL2 on KMSDRM, systemd or a lighter init, decided in the item), an SD image target, `legal-info` checked.
  Stage 2 of the tree: our own kernel (6.12) with TreeOS's dts, panel and joypad drivers, and our own U-Boot, replacing the TreeOS kernel and loader that stage 1 borrows. Check first that Panfrost does not drag LLVM onto the target (a Buildroot report). Built in the shared build image once delivered.
- [ ] [M] What the menu needs in Buildroot: SDL2, LuaJIT and LÖVE (LÖVE is not known to be a Buildroot package: a package of our own if so), fonts, the cue tool.
- [ ] [L] Kernel recipe: kernel.org 6.12 LTS plus pinned patches, CI cross-build in the shared build image once delivered,
  licence notices, GPL source offer. Config for speed (rule 19, kernel side): cpufreq governor and OPP table, `PREEMPT`
  level, zram, only the drivers the board has; a `-mcpu=cortex-a35` kernel build is to try, never `-march=native`.
- [ ] [L] Bootloader recipe (sectors 64, 16384, 24576) and the boot chain with a mainline `Image` and DTB.
- [ ] [L] Graphics: Panfrost under SDL KMSDRM; compare with the blob on the same ports. Started 2026-12-06 with the DOS runtime's needs (`docs/DOS-RUNTIME.md`): a second Buildroot config (`pockette_r36s_dos_defconfig`) with Mesa Panfrost, SDL2 KMS and OpenGL ES; building (host LLVM), not yet run. The first build was killed for memory in host clang (exit 137, 5 jobs in an 8 GB Colima VM); `image/build.sh --jobs 2` resumed it (2026-12-07).
- [x] DOS runtime built (2026-12-07): `rootfs-dos.ext4`, `e2fsck` clean, DOSBox aarch64 with the ARM64 recompiler; four build fixes on the way (5 jobs ran out of memory, so `--jobs 2`; iir1's CMake minimum; `0001-r3i6nos.patch` was in a subfolder Buildroot does not apply; the cross build's page size and speexdsp test, `docs/DOS-RUNTIME.md`).
- [ ] [M] DOS runtime on the unit: flash `rootfs-dos.ext4`, run IO Checker for DOS with all its voices (UltraSound 14, 24, 32, FM 9, 18, combined, PCM) on headphones, and compare with r3i6nos's figures; check the pad translation (`docs/DOS-RUNTIME.md`).
- [x] **libmali: the installer fetches it** (decided by the maintainer, 2026-12-07). The image stays blob-free and defaults to Panfrost; the installer downloads the G31 libmali (Rockchip's mirror, Arm EULA, pinned by commit and SHA-256) on the user's computer and writes it to their card. The stock card is not used (its `r13p0` matches only the stock kernel). Background: the R36S notes, 2026-12-07.
- [x] Pairing found (2026-12-07, `docs/PINS.md`): ROCKNIX runs RK3326 (kernel 7.1.2) with `rocknix/mali_kbase` r54p2 (interface 11.46, GPL-2.0, `devicetree` platform) and the `g29p1` G31 blob (reports `g29p1-12eac0`); the installer pins that blob.
- [ ] [L] `mali_kbase` for 6.12: build `rocknix/mali_kbase` at commit `39da994b` as an out-of-tree module in Buildroot (`CONFIG_MALI_MIDGARD=m`, `CONFIG_MALI_PLATFORM_NAME=devicetree`, `CONFIG_MALI_REAL_HW=y`); our kernel needs `GPU_TRACEPOINTS`, `DMA_SHARED_BUFFER`, `PM_DEVFREQ`, `DEVFREQ_THERMAL`, `DEVFREQ_GOV_SIMPLE_ONDEMAND`, `FW_LOADER`. Its Kbuild handles kernels below 6.13, but 6.12 is untested with it. Panfrost and kbase bind the same GPU: one is chosen at boot. Waits on our own kernel (stage 2).
- [ ] [M] Image side: if the card holds the blob (`pockette/libmali/` on the boot drive with the EULA and `SOURCE.txt`, written last; check the hashes there), boot loads kbase and points EGL, GLES and GBM at libmali; otherwise Panfrost. The image builds Rockchip's hook library (`hook/`, GPL-2.0+, same repo and commit) and the EGL, GLES and GBM names that point at libmali, as ROCKNIX does. The boot drive needs about 60 MB free for it. A menu setting switches (takes a reboot); the device report says which runs.
- [x] Installer side, the fetch (2026-12-07): `installer/fetch` (Rust, MIT; was `libmali-fetch`): pinned URL, size and SHA-256 for the blob and the EULA, download to a `.part` file, verify, cache, write to the card's `pockette/libmali/` with read-back and `SOURCE.txt` last; errors in the user's words. 9 tests on a Mac against a local server, plus the real 60 MB download once; not run on Windows or Linux.
- [ ] [S] Installer side, writing to the card (the card write is in, section 6; waits on writing a file to BOOT after the image, the same step as the board file; the download and licence screen are in the app): an opt-in step "Faster graphics (Arm's Mali driver)" that shows Arm's licence, downloads the pinned file, checks its SHA-256, and writes it with the EULA to the card; a failed download or a bad hash is an error the user acknowledges, and the card still works on Panfrost. Untested on Windows and Linux until run there.
- [ ] [M] Measure Panfrost against libmali on the same ports (frame time, power) before calling either the default; the Zenith figures are unverified.
- [ ] [M] Mesa for Panfrost without LLVM on the target (measured 2026-12-07: `libLLVM` 62 MB, `libclang-cpp` 59 MB, `libclang` 32 MB, `libLLVMSPIRVLib` 4.5 MB on the target, about half the DOS image; Buildroot 2026.02.3 requires LLVM for it): a package override in `br2-external`, to keep the image bare.
- [x] Speaker found (2026-12-06): silent on mainline because the headphone charge pump is off; `AHP_CP` 0x3f must be 0x11 (`docs/R36S-AUDIO.md`); the image sets it from `pockette-sound` as a stopgap.
- [ ] [M] Codec patch: the mainline `rk817_codec.c` powers the headphone charge pump on the speaker route (as the stock kernel does), tested on the unit, then offered upstream; replaces the `i2cset` stopgap.
- [ ] [S] Verify on the unit: the speaker plays the cues at volume 170 (level, pops), the jack switches HP and SPK by itself with headphones in, the pump stays on after a route change, and the idle current with the speaker route (pump on).
- [ ] [S] Ask r3i6nos to merge `docs/R36S-AUDIO.md` into its `docs/hardware-findings.md` and `docs/SOUND.md` (asked of r3i6nos by the maintainer).
- [ ] [L] Audio: the RK817 codec's controls differ from the vendor kernel's; the shared output (dmix or a server), jack hot-plug and the cue tool on the new route.
- [ ] [L] Input: joypad driver, new device identity. Face buttons must work before any panel is known (the carousel).
- [ ] [M] First-run report: Pockette's image runs a version of `pockette-spike-report` on first boot and writes it to the boot drive (with the setup log), so every beta tester's card brings the same file back.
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

- [ ] [M] Userland layer: Debian 13 on the mainline kernel (the base itself if Debian wins the decision above; an optional layer if Buildroot does).
- [ ] [M] Benchmark harness on the unit (display load, CPU, GPU, memory, storage, boot, power); start at the spike.
- [ ] [XL] Panels beyond Panel 4: a panel table for the carousel, a board-name question, a boot-time picker, one owner per revision; each panel untested until an owner confirms it.
- [ ] [XL] Ports and runtimes re-tested on the new image; anything linking `librga.so.2` fixed or replaced.
- [ ] [XL] The tuning programme from the benchmarks (display load in the DOS runtime, CPU, GPU, memory, storage, power); ongoing.
- [x] README Performance section written with every row as used, not used or to try (2026-12-06; all untested).
- [ ] [M] README Performance section: replace each *to try* with the figures that decided it (needs the benchmark harness and the unit); required before any release.

## 5b. Going public (early, decided 2026-12-07) and the beta

- [x] Private paths and names out of the tracked files (2026-12-07): the private rules moved from `CLAUDE.md` to `CLAUDE.local.md`
  (ignored); sibling-repo paths in README and docs became plain references to r3i6nos's docs. Checked: no file over 1 MB ever
  committed, `build-out/` ignored, no `rkbin`, Mali, nttplay or nttview binary tracked. Two old commits (`562a580`, `d3ade5c`)
  still show folder names of the maintainer's machine; the maintainer accepted that rather than rewrite history.
- [x] Repository made public on GitHub by the maintainer (2026-12-07, `gh repo edit --visibility public`); the page loads signed out.
- [ ] [M] Rest of the public-readiness audit: licence and source recorded for every vendored piece, GPL source offer in place,
  no Rockchip or other vendor binary beyond what its licence allows (`rkbin` terms accepted, notices kept), no ROMs, BIOS or
  proprietary emulator assets. Needed before the first release is published.
- [ ] [S] Release the beta (the first release not marked pre-release): say plainly what is untested (panels beyond Panel 4,
  every port) and where reports go. Waits on the first slice booting on the unit.

## 6. The Pockette installer (macOS first; no original card)

- [x] Scaffolded (2026-12-07): `installer/app`, Tauri 2 + React, `com.ansiapps.pockette-installer`, MIT. A folder of this repo until the
  beta, then split into its own public repo (`git subtree split`; the maintainer, 2026-12-07). UI kit `errors`, `progress`, `startup`, `theme`
  synced (kit `c4b1354`), ANSIapps Mono with its OFL, splash at once, gear menu (ANSIapps theme, colour themes, About), the Faster graphics step
  wired to the fetch crate. `tsc`, the kit check, `vite build`, `cargo build` and clippy pass; **the window was not opened** (the sandbox cannot
  launch apps). No web build, so the PWA rule does not apply.
- [ ] [S] Open the app (`npm run tauri dev`) and look at both themes: splash, the licence dialog, the download bar and Stop, an error toast
  (pull the network), About.
- [x] Shared card code delivered and granted to this installer (2026-12-07): `ansiapps-card` (MIT), shared with r3i6nos's
  installer: card-safety rules, macOS disk listing, raw read and write (authopen fallback), MBR tables, a write that survives a
  pulled card (empty table first, read-back, real table last); 24 tests where it lives, never written to a real card. It comes
  in as committed copies in `installer/app/src-tauri/vendor/card`.
- [x] Granted copy taken (2026-12-07): `installer/app/src-tauri/vendor/card` at commit `456c0b9`, its files and hashes in
  `ansiapps-packages.lock.json` (the copy check passes), recorded in `NOTICE`. The app depends on it and has a `list_cards` command
  (macOS: only cards the safety rules allow, each with why it cannot be written, if so; other systems say it is macOS only).
  `cargo build`, clippy and the crate's 24 tests pass through the app's lock on a Mac. **Not yet called from the frontend; never
  run against a real card from the app.**
- [ ] [S] The vendored card code's README and `lib.rs` name a private repository and the grant file; ask for public wording in the
  shared package (copies are never edited here), then sync again.
- [ ] [S] Board-file format: the panel name written to the boot drive.
- [x] Release fetch and verify, the library (2026-12-07): `installer/fetch` `release`: `SHA256SUMS` and `SHA256SUMS.minisig` (minisign, Ed25519) fetched fresh, checked against the built-in key, unsafe or duplicate names refused, each file checked against the signed list; with no key set it refuses releases. 14 tests (signed, tampered, wrong key, garbage and missing signature) on a Mac.
- [x] **The release key** (2026-12-07): Ed25519, made by the maintainer with `minisign -G -E`, public key in `RELEASE_PUBLIC_KEY`; the secret key stays on the maintainer's Mac. A first key made with minisign 2's default (SLH-DSA) was replaced: no Rust verifier reads that format yet.
- [x] A real signature from the key checked (2026-12-07): minisign 2 with the Ed25519 key writes `SHA256SUMS.minisig` (prehashed, `RU`), the crate verifies it and reads the signed comment; a tampered list is refused. Reusable: `POCKETTE_RELEASE_DIR=<folder> cargo test real_release_signature -- --ignored` in `installer/fetch`.
- [x] Where releases are hosted (decided 2026-12-07): GitHub Releases on this repository, marked pre-release until the first beta (section 1).
- [ ] [M] Image release script: build, `SHA256SUMS`, sign it on the maintainer's Mac (`minisign -S`, the Ed25519 key, the version as
  the trusted comment), the GPL source offer (kernel and U-Boot source archives, or the written offer), check it with
  `real_release_signature`, then `gh release create --prerelease` with every file. Waits on an image worth releasing.
- [ ] [M] Release fetch in the app: from this repository's GitHub Releases (pre-releases included until the beta, said plainly
  on screen as "pre-release: not yet tested on a unit" or what is true then); the image step downloads only when the user
  starts it, with progress, shows the signed comment (version).
- [x] Card flow, first part (2026-12-07): choose the card (only what the card-safety rules allow; a locked card shown but not chosen),
  choose a `.img` file (a card image with a partition table; when `SHA256SUMS` and its signature sit beside it, checked against the
  release key and the file's hash, and the signed version shown; a list that does not check is an error, never "unsigned"), a
  confirm that names the card, its size and id, then a recheck of the card, unmount, raw open (the password through authopen),
  the write in the shared order (empty table, image, full read-back, real table last) with a determinate bar per phase and Stop,
  then eject. `installer/app/src-tauri/src/flow.rs`: 10 tests on memory and temporary files (written whole and its table last,
  a too-small card refused before a byte, Stop leaves an empty table, not-an-image, unsigned, signed, mismatched and wrong-key
  lists). `cargo test`, clippy, `npm run check` and `vite build` pass. **Never run on a real card; the window not opened.**
- [ ] [S] Try the card flow on a spare card on the maintainer's Mac (`npm run tauri dev`): the password prompt, the bar through
  the three phases, Stop (then write again), eject, and the card's contents compared with the image (`cmp` on the raw disk).
- [ ] [S] Ask before quitting while a card is being written (closing the window mid-write leaves an empty table: safe, but say so).
- [ ] [S] After the write: mount BOOT and write files to it (the board file, Arm's driver when downloaded, the setup log with
  what ran and the hashes `write` returns), read each back, eject. Needs the board-file format.
- [ ] [S] Board name step: ask the board name (the back of the console), show what was chosen; written by the step above.
- [ ] [M] A card that holds a stock R36S layout: recognise it from its partition table and offer a backup to a file first
  (read, verify), never erase it unasked.
- [ ] [S] Compressed images: read the release's image format (raw `.img` or `.img.xz`) once the image release script decides it.
- [x] macOS release script written (2026-12-07): `installer/app/scripts/build-release.sh`, from Coupler's; `sh -n` passes, **never run**.
- [ ] [S] Run it on the maintainer's Mac (`--bundles app`; needs `rustup target add x86_64-apple-darwin` if missing) and fix what it shows. Was: macOS release script from Coupler's `scripts/build-release.sh`: universal, Developer ID, hardened runtime, notarized
  with the shared `scorelessmusic` profile on the maintainer's Mac, `spctl` check, stapled zip; never on CI, no Apple
  credentials in the repo; `<APP>_UNSIGNED=1` for local trying. Build the `.app` only unless a DMG is asked for.
- [ ] [L] Windows (raw disk with administrator and volume locking) and [L] Linux (`pkexec`); each tested on a real machine.
