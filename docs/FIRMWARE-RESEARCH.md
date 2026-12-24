# What other R36S firmwares do to build a clean system card (2026-12-06)

Read by subagents from public pages on 2026-12-06; **nothing was run, no image was downloaded or inspected**, nothing
copied. Earlier survey (flashing, panels, first boot, guides): r3i6nos's `docs/reference-kit/firmware-survey.md`;
mainline estimate: r3i6nos's `docs/MAINLINE-KERNEL.md`. This file only adds what the build side showed. Each claim
is the reader's report of a README or Makefile; check at the source before relying on one.

## The routes, side by side

| | Kernel | Debian | GPU userland | Bootloader | From the stock card |
|---|---|---|---|---|---|
| **dArkOS** (christianhaitian) | 4.4, **built from source**: `christianhaitian/linux` branch `rg351` (RGB10: `odroidgoA-4.4.y`), `rg351p_tweaked_defconfig`, modules from `modules_install` | **trixie** (`DEBIAN_CODE_NAME ?= trixie`, debootstrap, armhf libs added by default for 32-bit ports) | Mali blob **downloaded at build time** from `christianhaitian/<chipset>_core_builds` (exact library name unread) | not read (DeepWiki page returned 429) | none found in the scripts read |
| **ArkOS4Clone / RK3326_Linux** (lcdyk0517, ruderigo) | **5.10.252** default (experimental), 4.4.189 fallback, both from `lcdyk0517/arkos4clone` | **trixie** | 4.4 used `rxp0`; 5.10 needs a different blob (`g29p1`); a mismatch logs `stride 48 passed to job_submit isn't supported` | rockchip-linux U-Boot `next-dev` + Rockchip `rkbin` blobs (DDR `px30_ddr_333MHz_v2.08`, miniloader v1.35, BL31 v1.37, BL32 v2.21), at **sectors 64, 16384, 24576**; boots with `extlinux.conf`, not `boot.ini` | one variant (reppard, RK3326S/PX30S) reads the stock card's DTB only to identify it |
| **ROCKNIX** | mainline (version not stated on the pages read) | n/a (own distro) | libmali **or** Panfrost (GL 3.1 / GLES 3.1) | not read | the **stock DTB**, to generate a panel overlay (`importpanel.py rk3326-r35s-linux.dtb -O dtbo`) |
| **Arch-R** | 6.12 LTS | n/a (Arch Linux ARM) | libmali default; Panfrost and PanVK selectable | stock BSP U-Boot (original boards) or mainline U-Boot (clones) | the stock DTB, for the panel overlay |
| **TreeOS** (metahubaifeel) | mainline **6.15.6** on hardware (6.12 rollback), own DTS and DSI panel driver, joypad driver ported from Arch-R's GPL one | **trixie** | **Panfrost, Mesa 25, GLES 3.1**, no libmali | not described | nothing stated |
| **nixos-r36s** (icefirex) | mainline 6.19+, own DTS | NixOS | Panfrost | Armbian's `u-boot-rockchip.bin` written at sector 64 (says mainline U-Boot lacks display init) | nothing stated; **only Panel 4** (NV3051D) works, panels 1-3 and others not yet |
| **BobMoss** | not read | "latest stable" (codename in the Makefile) | not read | not read | not read; 64-bit plus armhf userspace |

## What it means for r3i6nos

1. **Debian 13 (trixie) is what the active Debian-based builds use** (dArkOS, ArkOS4Clone, TreeOS). dArkOS ships it on
   a **4.4** kernel (Makefile default; not confirmed running on hardware by us). r3i6nos's docs say systemd 257 only
   recommends kernel 5.4; this is evidence to test, not proof.
2. **Kernel and Mali blob are a matched pair**: 4.4 with `rxp0`, 5.10 with `g29p1`, mainline with Panfrost. A wrong pair
   fails at job submit or at the GPU open. A card must never mix one kernel with another's blob.
3. **A 4.4 kernel can be built from GPL source** (`christianhaitian/linux`, `rg351` branch). That would remove the card's
   modules (520 MB) from the vendor bundle, leaving the bootloader, the DTB/panel data and the blob. It is r3i6nos's
   decision (rule 2), not the installer's; the r3i6nos installer's bundle should be a **profile** that can shrink.
4. **The stock DTB stays an input on the mainline routes** (ROCKNIX, Arch-R): panel overlays are generated from it. So the
   backup and analysis step stays useful even when the kernel is ours.
5. **The bootloader is three pieces at sectors 64, 16384 and 24576** in every source that says. The stock card's 15.1 MB
   loader area (sector 64 to the first partition) covers all three. Open U-Boot builds still need Rockchip `rkbin`
   binaries (DDR init, miniloader, BL31/32); **read 2026-12-06:** the `rkbin` LICENSE grants use, copy and distribute with no reverse engineering and notices kept (details in `PLAN.md`); not legal advice.
6. **Panel coverage is the mainline weak point.** nixos-r36s supports Panel 4 only, which is the maintainer's unit;
   ROCKNIX and Arch-R handle the rest with overlays from the card's own DTB.
7. **Things that bite**: vendor RetroArch builds linking `librga.so.2` black-screen on mainline (no RGA driver; TreeOS
   failure log); stick and buttons arrive as separate input devices without a joypad driver; `olddefconfig` without
   `ARCH=arm64` silently builds x86 (TreeOS); 32-bit PortMaster ports need armhf libraries (dArkOS builds them in);
   dArkOS says some components are licensed **non-commercial only**.
8. **Clone warnings repeat**: a standard R36S image on a clone can over-drive the speaker; ArkOS4Clone's 4.4 kernel
   cannot boot the RK3326S/PX30S loader. Keep rule 3 (genuine RK3326 only) as a gate.

## Read from source, 2026-12-06 (clones and the kernel file; nothing built or run)

Read from `git.kernel.org` (`px30.dtsi` at v6.12.60), shallow clones of ROCKNIX (RK3326 device folder only), TreeOS and
dArkOS. Each point names the file; check there before relying on one.

**Speed targets (`px30.dtsi`, mainline 6.12):**
- CPU table tops out at **1296 MHz** (600, 816, 1008, 1200, 1296), against the vendor kernel's 1512. ROCKNIX's own
  `rk3326.dtsi` adds a **1416 MHz turbo** entry. So the speed target on mainline is 1296 to 1416 MHz, to be measured.
- GPU table 200, 300, 400, **480 MHz**; compatible `rockchip,px30-mali` / `arm,mali-bifrost` (Panfrost).
- **VPU node present** (`rockchip,px30-vpu`, with an IOMMU). **No RGA node**: the file has only RGA bus-QoS entries, so the
  2D engine has no mainline device tree node; treat it as unavailable.
- ROCKNIX carries DMC (memory) devfreq patches (036, 037), a PX30 AFBC patch (039) and Mali-Bifrost fixes: memory-speed
  scaling and framebuffer compression are things to try, not claims.

**Bootloader (ROCKNIX, `devices/RK3326/packages/u-boot/package.mk`):**
- Builds **mainline U-Boot v2025.10 itself** (GPL, pinned SHA-256) with `rk3326-handheld_defconfig`, which has `CONFIG_VIDEO`
  and `CONFIG_DISPLAY` on. So **U-Boot display init exists and the loader is ours to build**; the Armbian loader (nixos-r36s) is not needed.
- Uses rkbin **DDR `rk3326_ddr_333MHz_v2.12`, miniloader v1.40, BL31 v1.37**: the versions chosen in the roadmap.
- Layout written by `rkhelper`: `idbloader.img` at sector 0 of its blob (placed at card sector 64), U-Boot proper at
  blob sector 16320 and trust at 24512 (card sectors 16384 and 24576: the same three places as before). Boots by
  `extlinux.conf` with `FDTDIR`, `FDTOVERLAYS /overlays/mipi-panel.dtbo` and `uboot.hwid_adc` (board ADC id).
- ROCKNIX sets `TARGET_CPU="cortex-a35"`, `+crc+fp+simd`: it agrees with `-mcpu=cortex-a35`.

**Kernel and panels:**
- ROCKNIX has a **`rk3326-gameconsole-r36s.dts`** (compatible `gameconsole,r35s`, `gameconsole,r36s`), a joypad driver
  (`rocknix-singleadc-joypad`) and panel patches for the `nv3051d`, `st7703` and `st7701` drivers. Its panels come from
  overlays, not one table. Its `importpanel.py` was not in the part read.
- TreeOS (6.15.6, `STATUS.md` 2026-11-20): panel, joypad, sound card (rk817), battery and Wi-Fi tested on a real R36S; boots
  to its menu in about 11 s; the first 5 s of U-Boot and kernel stay **black** (relevant to the audible cues);
  warm reboot can stall in U-Boot (power cycle needed); real-card cold boot not yet verified by its author. Its R36S panel
  driver (`panel-r36s.c`, about 420 lines, GPL-2.0+) states **not compiled, not run on a unit**. Its Panel 4 data came from the stock DTB.
- Mainline `panel-simple` does not know the vendor's `simple-panel-dsi` or its init sequence (TreeOS), which is why the panel needs its own driver or ROCKNIX's patched ones.

**Licences (what we may take):**
- ROCKNIX **software and scripts GPL-2.0; branding and images CC BY-NC-SA 4.0 (non-commercial)**; "components licensed for
  non-commercial use only" are in the distribution. dArkOS says the same and its own scripts are MIT.
- Arch R's **branding, themes, logos, boot images are CC BY-NC-SA 4.0**; only its GPL-2.0 kernel patches and driver are usable (TreeOS keeps to that).
- **Pockette takes patches, driver and dts code only, never branding, art or images from any of them**, and records each
  patch's origin in `NOTICE`. The ROCKNIX distribution folder's full licence list and the panel-overlay tool's licence are still to read.
- Mainline U-Boot is GPL-2.0+; `rkbin` as in `PLAN.md`.

**dArkOS:** its kernel script clones `christianhaitian/linux` (branch `rg351`, `rg351p_tweaked_defconfig`), a 4.4 route
that needs the Mali blob: confirmed not Pockette's route. Its package lists and bootloader scripts were not worth reading further for the mainline plan.

## Read 2026-12-24: PaperPlane OS, and Gizlet OS again (nothing run)

**PaperPlane OS** 0.1.0 (github.com/PaperPlaneOS/paperplane at `4c6443b`, GPL-3.0, its kernel and U-Boot changes GPL-2.0): Linux 7.2 and Panfrost for the
R36S V30, and an "R36S universal" image for genuine Panel 4 boards that it has not confirmed on a device. Emulators only. What matters here:

| What | For us |
|---|---|
| Mainline U-Boot 2026.01 from published source, in the vendor U-Boot slot behind rkbin's DDR v2.12, miniloader and BL31 v1.34 | a loader a release could carry: ours is built the same way since 2026-12-24 (`CARD-IMAGE.md`) |
| Its figure: power-on to menu 1.7 s on a V30 (an SD tuning cache, an LZ4 kernel, caches on early in U-Boot, services after the first frame) | ideas for the 5 s target |
| The GPU's power domain kept on; one retry of a failed panel start; the sound card powered down at shutdown; the charger's detect pin | roadmap items, or leads if we see the same |

**Gizlet OS** (`1249f6f`, 2026-12-15): the built-in RTL8188EU is wired straight onto the USB-C port's data lines, and can be told to let go of them while it
stays powered. The best lead yet for USB headsets on boards with the radio (`ROADMAP.md`, section A). `130676b`: the charger's detect pin.

## Read 2026-12-09: Gizlet OS and a DTB board-revision write-up (asked by the maintainer; nothing run)

**Gizlet OS** (github.com/gizlet/os at `63e786d`, own code Apache-2.0): one read-only Debian 13 image for the R36S **V30** (NV3051D panel) and
R36MAX2, Linux 7.1.2 with ROCKNIX's RK3326 patches and R36S trees, Hardkernel's U-Boot 2017.09 with rkbin DDR v2.11, BL31 v1.34. What is
useful, and what Pockette does with it:

| Found | For Pockette | For r3i6nos (stock 4.4) |
|---|---|---|
| **TF2 is the SDIO controller** (`ff380000`, detect GPIO3_B6), from ROCKNIX's tree; TreeOS leaves it off | **taken**: kernel patch 0014, the data card (`DATA-CARD.md`) | r3i6nos's stock tree already has TF2 |
| `vcc_sd` kept on: an empty TF2's detect line falls when TF1 turns the shared rail off, and every suspend is cancelled | **taken** in 0014 (no sleep yet, but no surprise later) | the same if it ever suspends |
| **Suspend to RAM works on mainline** (`deep`, PSCI; power key wakes; about 20 mA asleep), with `rtl8xxxu` unbound across it | roadmap: a Sleep item | its own power work |
| U-Boot picks the DTB from a **board-revision ADC (SARADC channel 0)**; the V30 reads `hwrev=r33s` | roadmap: the fingerprint report reads that ADC; the stage 2b loader may use it | the board revision for its device report |
| OTG as a **host**: `dr_mode = "host"`, `otg_switch` on from boot, `usb_host0_ehci`/`ohci` enabled; V30's on-board RTL8188EU Wi-Fi shares the bus (LDO9 `vcc_wifi`) | the open USB-host item (section 3) gets these to try first | Wi-Fi notes: some boards have on-board Wi-Fi on OTG |
| `uboot.log` saved on the FAT boot partition by the boot script, so a boot without serial says how far it got | roadmap: stage 2b's boot script does the same | - |
| ROCKNIX drops the 600/816/1200 MHz steps and runs `performance`; Gizlet restores them under schedutil (idle 600 MHz at 0.95 V) | Pockette's table keeps px30.dtsi's low steps already; games alone get `performance` | - |
| Data partition grown at first boot, `e2fsck -p` before mounting a card pulled mid-write, read-only root | Pockette's `/data` is alike (`DATA-PARTITION.md`) | - |
| Linux 7.1, Bazel, a QEMU Cortex-A35 boot test of the card's kernel | not taken (6.12 decided; Buildroot); a QEMU smoke test of our kernel is an idea | - |

**r36s-dtb-board-revision** (github.com/metahubaifeel/r36s-dtb-board-revision, MIT, a store's write-up, read 2026-12-09): no DTBs, a guide to the
black screen after flashing. Facts (now in the ansiapps R36S notes): board revision (`R36S-V21`, `R36S-V30` on the PCB) and panel are
independent; the stock pack's four panel DTBs share 640x480 and a 29 MHz pixel clock and differ only in blanking (68.5, 77.4, 77.4 Hz, and 59.9 Hz
in the Panel 4 file, which is lxc's experimental 60 Hz DTB); a wrong one lights the backlight on a dark panel with no error; (d)ArkOS4Clone picks
the console by `console-detect` and has a DTB analysis tool. **For Pockette:** the panels differ only in timing, so more panels later may be a
timing table in our panel driver (`PANELS.md`, still Panel 4 only by decision). **For r3i6nos:** the same table explains the dark panels its
installer research meets; nothing to change on the stock card.

## Still not read

ROCKNIX's full licences folder, its `importpanel.py` and panel-overlay source, Mesa and PortMaster; Arch-R's docs; BobMoss; AmberELEC, 351ELEC, Batocera, Knulli, UnofficialOS.

## Sources

<https://github.com/christianhaitian/dArkOS> · <https://github.com/ruderigo/RK3326_Linux> ·
<https://github.com/reppard/r36s-v20-arkos4clone> · <https://github.com/MarsInsanity/BobMoss> ·
<https://rocknix.org/devices/unbranded/game-console-r35s-r36s/> ·
<https://github.com/ROCKNIX/distribution/releases/tag/20261202> · <https://github.com/archr-linux/Arch-R> ·
<https://github.com/metahubaifeel/treeos> · <https://github.com/icefirex/nixos-r36s> ·
<https://r36s-console.com/en-us/blogs/infos/firmware-r36s-darkos-rocknix> ·
<https://github.com/gizlet/os> · <https://github.com/metahubaifeel/r36s-dtb-board-revision>

## Read 2026-12-24: ZyperOS and the MustardOS port (nothing run)

**ZyperOS** (github.com/tarikbc/ZyperOS at `1609a0c`, GPL-3.0): mainline 7.1.2, one card for the whole R36S family, a long page of measured board facts (`docs/devices/r36s.md`).
**MustardOS port** (github.com/laurorual/MustardOS-R36S-port at `69e0032`, MIT): the 4.4 and 5.10 vendor kernels, `docs/hardware-findings.md`. Facts only, no code taken.

| What | For us |
|---|---|
| The charger's detect pin as a `gpio-charger` node, no driver patch | `ROADMAP.md`: "Not charging", now a small item |
| The DC port's own charger chip cannot be limited or stopped, and never ends a charge while the unit is on | full at 100 %, and advice to charge switched off (`ROADMAP.md`) |
| A card put into the second slot resets the system card | a warning on the screen (`ROADMAP.md`) |
| `odroidgoa` U-Boots erase a card that has `spi_recovery.img` | TreeOS's loader has that path, ours does not (`CARD-IMAGE.md`) |
| A trial kernel started once, with the old one as the fallback, by records U-Boot reads | the design for system updates with rollback (`ROADMAP.md`, 5a) |
| The speaker stays clean up to -9 dB on one unit and -18 dB on another | our cap is under both |
| Backlight period 62.745 us for Panel 4 | ours already |
