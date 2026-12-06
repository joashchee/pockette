# What other R36S firmwares do to build a clean system card (2026-12-06)

Read by subagents from public pages on 2026-12-06; **nothing was run, no image was downloaded or inspected**, nothing
copied. Earlier survey (flashing, panels, first boot, guides): `../r3i6nos/docs/reference-kit/firmware-survey.md`;
mainline estimate: `../r3i6nos/docs/MAINLINE-KERNEL.md`. This file only adds what the build side showed. Each claim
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

## Not read (do before relying on any of this)

dArkOS: bootloader and partition build scripts (DeepWiki returned HTTP 429), `needed_packages.txt`, the exact Mali file.
ROCKNIX: kernel version, U-Boot, partition layout, Mesa, PortMaster (its repo path returned 404). TreeOS: `STATUS.md`,
kernel and dts; Arch-R's docs; BobMoss's scripts; ArkOS4Clone's build scripts. **Not studied at all: AmberELEC,
351ELEC, Batocera/Knulli internals, UnofficialOS internals.** No SDL2, PortMaster or LOVE support was confirmed on an
R36S by any page read.

## Sources

<https://github.com/christianhaitian/dArkOS> · <https://github.com/ruderigo/RK3326_Linux> ·
<https://github.com/reppard/r36s-v20-arkos4clone> · <https://github.com/MarsInsanity/BobMoss> ·
<https://rocknix.org/devices/unbranded/game-console-r35s-r36s/> ·
<https://github.com/ROCKNIX/distribution/releases/tag/20261202> · <https://github.com/archr-linux/Arch-R> ·
<https://github.com/metahubaifeel/treeos> · <https://github.com/icefirex/nixos-r36s> ·
<https://r36s-console.com/en-us/blogs/infos/firmware-r36s-darkos-rocknix>
