# Pins: what the first slice is built from (read 2026-12-06)

Read from public sources; **nothing fetched into this repo, built or run**. Every hash is the source's own, copied from its
build file, not verified by us yet (verify when fetched). A pin moves only with a note here.

| Piece | Pin | Licence | Source |
|---|---|---|---|
| Kernel | **6.12.121** (longterm on kernel.org, 2026-12-06; the point release is bumped at each rebuild) | GPL-2.0 | kernel.org stable tree. **ROCKNIX's RK3326 build uses 7.1.2, not 6.12** (patch dirs `7.0`), and TreeOS ported its pieces to 6.12 and 6.15.6 itself: see the open decision below |
| U-Boot | **v2025.10**, SHA-256 `5414ee86562abc5ed524c6dc5e092511ad281441020a88e7027de6e83fd16116`, config `rk3326-handheld_defconfig` | GPL-2.0+ | `github.com/u-boot/u-boot` (ROCKNIX's `package.mk`) |
| rkbin | commit `3e288fe814e059dd06833495f845cab04ac20a5c`; files `rk3326_ddr_333MHz_v2.12.bin`, `rk3326_miniloader_v1.40.bin`, `rk3326_bl31_v1.37.elf` | Rockchip's own LICENSE (ROCKNIX labels it `nonfree`) | `github.com/rockchip-linux/rkbin`; fetched at build time, never committed |
| Generic DSI panel driver and `importpanel.py` | commit `04e5e55b82d30c5c03d060f44cb6d7cd8840f531`, SHA-256 `e3cc86a517b1c84d6abbf8054e156fc82c95da84abb202d779148d80675b79c9` | GPL-2.0 (driver header; package says GPL) | `github.com/stolen/overlay_server` via ROCKNIX's `generic-dsi` package |
| ROCKNIX patches and dts | distribution commit `da6856852cf76e1f04a2ddc4f26119a4258dc12d` (2026-12-06), `projects/ROCKNIX/devices/RK3326/` | GPL-2.0 (branding CC BY-NC-SA: not used) | `github.com/ROCKNIX/distribution` |
| Joypad driver | TreeOS's 6.12 port (`0004`, `0005`) of Arch R's `odroidgo3-joypad`; TreeOS commit `326a977069a07b8d1ff5ba0a1f97a14d096885f1` | GPL-2.0 (TreeOS's repo is under the kernel's GPL-2.0 text) | `github.com/metahubaifeel/treeos` |

## ROCKNIX RK3326 patches: proposed keep or drop (from file names and a few headers; **not read in full, not applied**)

- **Keep for the first slice** (genuine R36S): `001-panel-updates`, `007-ogs-panel-timings`, the input patches `003-input-add-input-polldev-driver`
  (6.12 has no `input-polldev`: TreeOS rewrote this part), `004-input-drivers`, `002-gpiolib-of-legacy-api`, `005-unigue-gpio-guid`;
  USB `dwc2` fixes (`003`, `004`, `010`, `035`, `038`); `0008-mmc-sd-retry-a-failed-resume`; `030-pwm-vibra-kick`.
- **To try for speed** (own roadmap items, not the first slice): `036-px30-dmc-devfreq`, `037-px30-dmc-pass-dram-settings-to-bl31` (memory scaling),
  `039-drm-rockchip-vop-add-afbc-support-for-px30` (framebuffer compression).
- **Drop**: all `*px30s*` patches (023 to 034: RK3326S clone silicon; Pockette is genuine RK3326 only), the `mali-bifrost` kernel-module
  patches from the first slice (Panfrost is in the mainline kernel; the optional libmali route below takes ROCKNIX's kbase fork), `008-esp-8089-wifi` until a Wi-Fi item exists.
- Patches written for 7.x must be checked against 6.12 one by one; any that does not apply is a work item, not a surprise.

## Decided (maintainer, 2026-12-07): stay on 6.12 LTS

Was an open decision between 6.12 and 6.18 LTS; the reasoning below stands.

6.12 and 6.18 are both longterm today (kernel.org front page). ROCKNIX's RK3326 patches target 7.0/7.1 and its RK3399 uses
6.18; TreeOS proved 6.12 and 6.15.6. **Recommendation: keep 6.12 for the first slice** (your decision, and the only one with an R36S
result in hand), **and re-decide at the spike's report**: if most ROCKNIX patches fail on 6.12, 6.18 LTS is the closer base.

## Update after the spike (2026-12-06)

TreeOS booted with a working panel on the maintainer's unit and ROCKNIX (`-a`, `-b`) did not, so **the first slice's device tree, DSI panel driver and joypad
driver start from TreeOS's** (`dts/rk3326-r36s.dts`, `dts/panel-r36s.c`, the `odroidgo3-joypad` patches, all GPL-2.0/2.0+; TreeOS commit above), on 6.12 where TreeOS has a
6.12 build, with ROCKNIX's patches taken one by one where they help (memory scaling, VOP compression, USB fixes). The mainline U-Boot v2025.10 route is still
the bootloader plan, but **TreeOS boots through the vendor loader with a `boot.ini`**, so the first slice may start on that and move to mainline U-Boot after.

## Optional libmali (decided 2026-12-07: the installer fetches it; the image never contains it)

- **Userspace driver** (Arm EULA LES-PRE-20769, redistributable with its notices and licence): `github.com/JeffyCN/mirrors` commit
  `4233031d818e97a19e8a9cdbbd5c15795ededd93` (ROCKNIX's RK3326 pin). `lib/aarch64-linux-gnu/libmali-bifrost-g31-g29p1.so`, 59,818,232 bytes,
  SHA-256 `9a931238bf5dd65d58e30bc92d6ab4e8417f858b5778dc2fb7fb6430dc7d3b83`, reports `g29p1-12eac0`; `END_USER_LICENCE_AGREEMENT.txt`, 10,040 bytes,
  SHA-256 `a78acc73de9909efb879800d4daa4640c4aaa55cd751238a133954aba15e4285`. Pinned in `installer/fetch/src/libmali.rs`.
- **Hook library** (image side): the same repo and commit, `hook/` (Rockchip, GPL-2.0-or-later): may be built into the image.
- **Kernel driver** (image side): `github.com/rocknix/mali_kbase` commit `39da994bb6fc8819e5e8c1873907dd21d17e53c1`, Arm's r54p2-02eac0 with ROCKNIX's
  fixes (kernels to 7.x), user-kernel interface 11.46, `GPL-2.0 WITH Linux-syscall-note`; ROCKNIX builds it for RK3326 with the `devicetree` platform
  (`projects/ROCKNIX/packages/linux-drivers/mali-bifrost/package.mk`, read 2026-12-07). **Pinned 2026-12-07** in `image/br2-external/package/mali-kbase-pockette/`: GitHub archive
  SHA-256 `f947b99a1bcb5b86ea270c1ce4cd189f4df26b3c0c8ba92c1ef256bb757afa66` (computed here, and the same as ROCKNIX's pin), `product/kernel/license.txt` SHA-256
  `2de3fcbca68f6cd452561959c6385db59c8c7b60bce4b5c6c0d0b455956a2ae2`. Built the way ROCKNIX builds it; used by the GPU switch (`GPU-SWITCH.md`).

## Stage 2a, pinned (2026-12-07)

- **Kernel:** 6.12.121 (kernel.org, SHA-256 `7b2d2012e6ec4014dd5c4762100e110bc48ee03852ca687afde8a21e85d62608`, from kernel.org's
  `sha256sums.asc`; its signature not checked) in `image/br2-external/board/r36s/patches/linux/linux.hash`.
- **Patches** (`image/br2-external/board/r36s/linux/patches/`, hashes in `NOTICE`): TreeOS's 0001, 0004 and 0005 unchanged, its dts,
  dtsi and panel driver as one patch, and ours for the speaker on HPOL. **All five apply to 6.12.121** (checked 2026-12-07 on the
  files they touch). TreeOS's own 6.12 kernel built from the same pieces booted the R36S with panel, pad and sound before TreeOS moved to
  6.15.6 (its `docs/kernel-patch-mapping.md`, 2026-11-18); its 6.15 path needed ROCKNIX's input patches plus a backport.
- **Config:** TreeOS's `kernel/config-6.12-r36s` plus `pockette.fragment`. ROCKNIX patches: none yet; they target 6.18 and 7.x, which
  is the argument for 6.18 LTS when they are wanted (`ROADMAP.md`, section 1).
- **Loader:** TreeOS's, with its `boot.ini` (it loads `Image` and `rk3326-r36s-treeos.dtb` from BOOT). **Our bootloader since 2026-12-13** (the maintainer;
  pin and limits in `CARD-IMAGE.md`); ours from source is stage 2b.

## Stage 2b's loader, built (2026-12-07; never written to a card)

- **U-Boot 2026.01** (Buildroot 2026.02.3's own version and hash), **not v2025.10**: the pin moved because v2025.10 was ROCKNIX's choice for its
  own patched `rk3326-handheld` config, which upstream does not have; upstream has `odroid-go2_defconfig` (RK3326, the board the R36S copies),
  and Buildroot carries 2026.01's hash. ftp.denx.de answered 502 from here for 2025.10, so its hash could not be taken anyway.
- **rkbin** at `3e288fe814e059dd06833495f845cab04ac20a5c` through our own package `pockette-rkbin` (Buildroot's `rockchip-rkbin` pins
  `f43a462`, which has DDR v2.11 and BL31 v1.34): GitHub archive SHA-256 `db37f808d90033293e401b5db890aff37e2418a6af14bdfcd8e93ab98397edd8`,
  `rk3326_ddr_333MHz_v2.12.bin` `285a87e760a3586953f637b6de0fe80745b0ecf455dfb052bc3ecfc8b756cb7e`, `rk3326_bl31_v1.37.elf`
  `1174a89ad30b7e4fb21d3f3794f23946f659c45de8e0414c9dbf717199f43b7b`, `LICENSE` `1b3cfbd212ef0e645b34aa6beee07343ce954a4f512338f12317ab297a9c9829`.
- Result: `u-boot-rockchip.bin` 9.5 MB (SHA-256 `8b0b638e27bf926e8209406080814a5e7e83c6fa0ee17cc0a2ef0e5b834a5dd5`), for sector 64; no OP-TEE (optional).
  Whether `odroid-go2`'s U-Boot and device tree bring up the R36S (power hold, SD, DRAM at 333 MHz) is unknown until a card is tried.

## The loader with source, in the vendor layout (2026-12-24; started a unit the same day)

- `image/loader/build-loader.sh`: **U-Boot 2026.01** (`u-boot-2026.01.tar.bz2`, SHA-256 `b60d5865cefdbc75da8da4156c56c458e00de75a49b80c1a2e58a96e30ad0d54`, Buildroot's
  hash), `evb-px30_defconfig` and our fragment, no patches; rkbin as stage 2b's, with its `rk3326_miniloader_v1.40.bin`.
- **BL31 v1.34** from rkbin commit `11c6b64cf68b15575bba2de11c6b074018f0ab11`, SHA-256 `387aaee716a6753a9e6dd18c72b27783d125a294f6aa817531a5a6f340f16080`: the same code as in
  TreeOS's trust image (compared). `--bl31 1.37` takes the one above.
- Two builds give the same bytes: `loader.bin` `57c1b64c59ea2a14fb4d10347d051675bce7f9242c206b37b0c9373b0fdc0464`.
