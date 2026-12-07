# Packages: the allow-list and the budgets (written 2026-12-07)

The rule is in `BARE-BONES.md`: nothing is in the image unless the menu, a port or the boot needs it. **This file is checked by the
build** (`tools/check-image-budget.py`, run by `image/docker/inside-build.sh` after every build, and by `tests/test_image_budget.sh`):
a `BR2_PACKAGE_*` symbol turned on in a defconfig that is not listed here for that config fails the build, and so does a root file
system over its budget. Raising a budget or adding a package is a written decision: a line here, with its reason, in the same commit.

## Allow-list

One package (or sub-option) a line; `configs` names the defconfigs it is allowed in (`stage1`, `stage2`, `dos`; `all` for every one).

| Symbol | Configs | Why |
|---|---|---|
| `BR2_PACKAGE_BUSYBOX` | all | init, shell and core tools in one binary (Buildroot's default, implied) |
| `BR2_PACKAGE_ALSA_UTILS` | all | `aplay` for the cues and checks, `amixer` for the route and volume |
| `BR2_PACKAGE_ALSA_UTILS_AMIXER` | all | sets `Playback Mux` and `Master Playback Volume` (`pockette-sound`) |
| `BR2_PACKAGE_ALSA_UTILS_APLAY` | all | plays the cues (`pockette-cue`) and the sound check's tones |
| `BR2_PACKAGE_EVTEST` | all | the jack switch and the volume keys, as events (`pockette-hotplug`); the pad in the menu |
| `BR2_PACKAGE_DROPBEAR` | all | SSH, started only by the development switch (`ssh-on` on BOOT); off by default |
| `BR2_PACKAGE_KMOD` | all | loads the listed modules by name at boot (`modules.allow`; stage 1 borrows TreeOS's kernel and modules) |
| `BR2_PACKAGE_POCKETTE_PONG` | stage1, stage2 | the pad test and performance log in the menu (`pockette-pong`, one 30 kB binary on the framebuffer, no library; `docs/PONG.md`) |
| `BR2_PACKAGE_POCKETTE_RKBIN` | stage2 | Rockchip's RK3326 DDR init v2.12 and BL31 v1.37 for our U-Boot (stage 2b); boot binaries only, on BOOT's loader sectors, never in the root |
| `BR2_PACKAGE_LIBDRM` | dos | KMS for SDL2 and Mesa |
| `BR2_PACKAGE_MESA3D` | dos | Panfrost, the open GPU driver (GLES only) |
| `BR2_PACKAGE_MESA3D_LLVM` | dos | **temporary**: Buildroot 2026.02.3 requires it for Panfrost; 157 MB on the target; removing it is a roadmap item |
| `BR2_PACKAGE_MESA3D_GALLIUM_DRIVER_PANFROST` | dos | the RK3326's Mali-G31 |
| `BR2_PACKAGE_MESA3D_GBM` | dos | SDL2's KMSDRM back end needs GBM |
| `BR2_PACKAGE_MESA3D_OPENGL_EGL` | dos | EGL for SDL2 |
| `BR2_PACKAGE_MESA3D_OPENGL_ES` | dos | GLES, the only GL the image ships |
| `BR2_PACKAGE_SDL2` | dos | the DOS runtime's window, input and sound |
| `BR2_PACKAGE_SDL2_KMSDRM` | dos | no window system: straight to KMS |
| `BR2_PACKAGE_SDL2_OPENGLES` | dos | the DOS runtime's GLES output |
| `BR2_PACKAGE_LIBPNG` | dos | DOSBox Staging's screenshots and shaders need it to build |
| `BR2_PACKAGE_OPUSFILE` | dos | DOSBox Staging's CD audio (a build requirement) |
| `BR2_PACKAGE_SPEEXDSP` | dos | DOSBox Staging's resampler |
| `BR2_PACKAGE_ZLIB` | dos | DOSBox Staging and libpng |
| `BR2_PACKAGE_IIR1` | dos | DOSBox Staging's audio filters (our package, MIT) |
| `BR2_PACKAGE_DOSBOX_STAGING_POCKETTE` | dos | the DOS runtime itself, with r3i6nos's patches (`DOS-RUNTIME.md`) |
| `BR2_PACKAGE_BUSYBOX_SHOW_OTHERS` | dos | only lets Buildroot offer bash beside BusyBox (it hides bash otherwise); it adds nothing to the image itself |
| `BR2_PACKAGE_STRACE` | dos | diagnostic (decided by the maintainer, 2026-12-07): libmali's GBM fails on the unit without a message; `pockette-gpu compare` traces one failing Mali start so the log says where it stops. Remove once Arm's driver works |
| `BR2_PACKAGE_BASH` | dos | `pockette-run-dos`, r3i6nos's DOS launcher, is a bash script (arrays, `shopt`); decided by the maintainer 2026-12-07 |
| `BR2_PACKAGE_MALI_KBASE_POCKETTE` | dos | the GPU switch (`GPU-SWITCH.md`): Arm's kernel driver, so the libmali the installer may put on the card can be compared with Panfrost; one module, loaded only when chosen |
| `BR2_PACKAGE_KMSCUBE` | dos | the GPU switch's compare load (`pockette-gpu compare`): the same GL runs on both drivers, 1.5 MB, MIT |

## Budgets

Measured as the bytes of the target tree (`du -sb output/target`) at the end of the build; `ext4 used` is for comparison.

| Config | Budget | Measured | Note |
|---|---|---|---|
| `stage1` | **40 MB** | 29 MB ext4 used (2026-12-07 build) | menu, sound, report, SSH switch, six modules |
| `stage2` | **40 MB** | 9.2 to 11.0 MB target tree (2026-12-07 builds) | stage 1 plus our kernel's modules, cut to `modules.allow` (11 kept) |
| `dos` | **340 MB** | 320 MB ext4 used (2026-12-07 build) | about half is LLVM and clang; the budget drops to **180 MB** when Mesa is built without target LLVM. Since 2026-12-07 it also carries our kernel's modules (cut to `modules.allow`) and `mali_kbase` |
| kernel `Image` (stage 2) | target 16 MB, not enforced yet | 41 MB (2026-12-07) | the first stage 2 kernel starts from TreeOS's Debian-derived config (TreeOS's was 48 MB); trimming it to this board's drivers is a roadmap item |

## The on-unit budget (from `BARE-BONES.md`, checked by the first-run report; a release is blocked on it)

| What | Budget | Stage 1 on the unit (2026-12-06, TreeOS's kernel) |
|---|---|---|
| Kernel start to the menu | under 5 s | 2.9 s to the first-run script: met |
| Idle load average | under 0.1 | 0.20 (0.03 on the first build): close |
| Processes above 1 percent of a core when idle | none | not listed yet |
| Memory in use when idle | under 100 MB | 67 MB: met |
| Idle draw, menu showing, backlight 105 | at or below 1.3 W | about 2.7 W with the USB Ethernet adapter in: **not met**; to measure with it out |
