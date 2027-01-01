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
| `BR2_PACKAGE_POCKETTE_PADKEYS` | dos | the pad as a virtual keyboard for Ren'Py, whose PortMaster build has its controller module off (`pockette-padkeys`, one small binary, no library; `docs/RUNTIMES.md`) |
| `BR2_PACKAGE_POCKETTE_STANDBY` | dos | automatic sleep (`pockette-standby`, asked by the maintainer 2026-12-31): looks once every 10 s, one binary of 18 kB, no library; `docs/STANDBY.md` |
| `BR2_PACKAGE_POCKETTE_RKBIN` | stage2 | Rockchip's RK3326 DDR init v2.12 and BL31 v1.37 for our U-Boot (stage 2b); boot binaries only, on BOOT's loader sectors, never in the root |
| `BR2_PACKAGE_LIBDRM` | dos | KMS for SDL2 and Mesa |
| `BR2_PACKAGE_MESA3D` | dos | Panfrost, the open GPU driver (GLES only) |
| `BR2_PACKAGE_MESA3D_HOST_LLVM_ONLY` | dos | **ours** (`image/br2-external/buildroot-patches/0001`): Panfrost's shader compilers (`mesa_clc`, `panfrost_compile`) are built on the host with host LLVM and clang; the target Mesa has `-Dllvm=disabled`, so no LLVM, clang or libclc is on the image (it was 157 MB) |
| `BR2_PACKAGE_MESA3D_GALLIUM_DRIVER_PANFROST` | dos | the RK3326's Mali-G31 |
| `BR2_PACKAGE_MESA3D_GBM` | dos | SDL2's KMSDRM back end needs GBM |
| `BR2_PACKAGE_MESA3D_OPENGL_EGL` | dos | EGL for SDL2 |
| `BR2_PACKAGE_MESA3D_OPENGL_ES` | dos | GLES, the only GL the image ships |
| `BR2_PACKAGE_SDL2` | dos | the DOS runtime's window, input and sound |
| `BR2_PACKAGE_SDL2_KMSDRM` | dos | no window system: straight to KMS |
| `BR2_PACKAGE_SDL2_OPENGLES` | dos | the DOS runtime's GLES output |
| `BR2_PACKAGE_LIBPNG` | dos | the graphics runtimes' pictures |
| `BR2_PACKAGE_ZLIB` | dos | libpng and the runtimes |
| `BR2_PACKAGE_MIDIDOS_POCKETTE` | dos | mididos (DOSBox Pure), the only DOS engine (`DOS-RUNTIME.md`); about 3 MB; built from pinned commits |
| `BR2_PACKAGE_BUSYBOX_SHOW_OTHERS` | dos | only lets Buildroot offer bash beside BusyBox (it hides bash otherwise); it adds nothing to the image itself |
| `BR2_PACKAGE_MEMTESTER` | dos | proof (2026-12-08): the menu's *Memory check* runs it after the DDR clock moves to 528 MHz (`MEMORY-CLOCK.md`); a faster DDR clock that corrupts memory does so silently. A few tens of kB |
| `BR2_PACKAGE_FFMPEG_MIN_POCKETTE` | dos | what NTT-Files's Play and Picture tabs need: r3i6nos's minimal ffmpeg (one binary, 5.3 MB; Debian's is 161 MB) |
| `BR2_PACKAGE_LIBARCHIVE` | dos | bsdtar's library: NTT-Files lists and opens 7-Zip, RAR, Cabinet, LHA and ISO members through bsdtar, as on r3i6nos |
| `BR2_PACKAGE_LIBARCHIVE_BSDTAR` | dos | the bsdtar command NTT-Files runs (`arc_members.h`) |
| `BR2_PACKAGE_XZ` | dos | libarchive's xz and LZMA (7-Zip, `.tar.xz`) for NTT-Files |
| `BR2_PACKAGE_BZIP2` | dos | libarchive's bzip2 (`.tar.bz2`, `.bz2`, 7-Zip's BZip2) for NTT-Files |
| `BR2_PACKAGE_ZSTD` | dos | libarchive's zstd for NTT-Files |
| `BR2_PACKAGE_LZ4` | dos | libarchive's lz4 filter for NTT-Files |
| `BR2_PACKAGE_EXFATPROGS` | dos | `mkfs.exfat` for Settings > Data card > Format as exFAT (r3i6nos parity, `DATA-CARD.md`); about 0.3 MB |
| `BR2_PACKAGE_UTIL_LINUX` | dos | the data partition (`DATA-PARTITION.md`, decided by the maintainer 2026-12-08): the two below |
| `BR2_PACKAGE_UTIL_LINUX_BINARIES` | dos | the data partition: `sfdisk` adds it in the boot card's free space, `blkid` finds it by label |
| `BR2_PACKAGE_UTIL_LINUX_PARTX` | dos | the data partition: `partx` shows it to the kernel without re-reading the busy card |
| `BR2_PACKAGE_E2FSPROGS` | dos | the data partition: `mkfs.ext4` formats it once, `e2fsck` checks it at every boot |
| `BR2_PACKAGE_BASH` | dos | `pockette-run-dos`, r3i6nos's DOS launcher, is a bash script (arrays, `shopt`); decided by the maintainer 2026-12-07 |
| `BR2_PACKAGE_MALI_KBASE_POCKETTE` | dos | the GPU switch (`GPU-SWITCH.md`): Arm's kernel driver, so the libmali the installer may put on the card can be compared with Panfrost; one module, loaded only when chosen |
| `BR2_PACKAGE_KMSCUBE` | dos | the GPU switch's compare load (`pockette-gpu compare`): the same GL runs on both drivers, 1.5 MB, MIT |
| `BR2_PACKAGE_LUAJIT_POCKETTE` | dos | runtime parity with r3i6nos (decided by the maintainer 2026-12-08, `RUNTIMES.md`): the Lua of LÖVE 11.5, LÖVE 12.0 and Solarus; our package because Buildroot's luajit refuses an arm64 build machine; the library only |
| `BR2_PACKAGE_SOLARUS_POCKETTE` | dos | runtime parity: Solarus 1.6.5 from source, Buildroot's package copied to use our LuaJIT (quests in `Solarus/`) |
| `BR2_PACKAGE_SDL3_POCKETTE` | dos | runtime parity: LÖVE 12 needs SDL 3 (3.4.20, our package; KMS/DRM and ALSA only) |
| `BR2_PACKAGE_LOVE11_POCKETTE` | dos | runtime parity: LÖVE 11.5 from source (games in `Love 11.5/`) |
| `BR2_PACKAGE_LOVE12_POCKETTE` | dos | runtime parity: LÖVE 12.0 at r3i6nos's pinned commit, from source (games in `Love 12.0/`) |
| `BR2_PACKAGE_AGS_POCKETTE` | dos | runtime parity: the AGS engine 3.6.3.17, built from source (PortMaster's pre-release refuses current games; games in `AGS/`) |
| `BR2_PACKAGE_GODOT_FRT_POCKETTE` | dos | runtime parity: the Godot 3.6.3 player (FRT), built from source (games in `Godot/`) |
| `BR2_PACKAGE_RENPY_POCKETTE` | dos | runtime parity: Ren'Py 8.3.4 built from source with Ren'Py's own build system (`tools/renpy-build`; games in `Renpy/`) |
| `BR2_PACKAGE_PYTHON3` | dos | runtime parity: Pyxel's games are Python; the image's own Python runs Pyxel's wheel, as on r3i6nos |
| `BR2_PACKAGE_PYTHON3_PYC_ONLY` | dos | Python's library as compiled files only (no `.py` sources on the target): smaller |
| `BR2_PACKAGE_PYXEL_POCKETTE` | dos | runtime parity: Pyxel 2.2.8 built from kitao/pyxel's source (games in `Pyxel/`) |
| `BR2_PACKAGE_HOST_RUSTC` | dos | build host only (nothing reaches the target): Rust, to build Pyxel's engine |
| `BR2_PACKAGE_HOST_RUSTC_BIN` | dos | build host only: Buildroot's prebuilt Rust toolchain, so Rust itself is not compiled |
| `BR2_PACKAGE_POCKETTE_THEME` | dos | r3i6nos's LÖVE theme and ANSIapps Mono's tables (0.7 MB), so LÖVE games made for r3i6nos find `/opt/loveos/theme` (the r3i6nos theme rule) |
| `BR2_PACKAGE_OPENSSL` | dos | TLS for `pockette-pkg` and the stream tools (the maintainer asked for network updates and stream tools, 2026-12-16) |
| `BR2_PACKAGE_LIBOPENSSL_BIN` | dos | the `openssl` command: `pockette-pkg` checks the catalog's Ed25519 signature with it (`PACKAGES-OTA.md`) |
| `BR2_PACKAGE_CA_CERTIFICATES` | dos | the roots that say a server is who it claims: without them no secure download works |
| `BR2_PACKAGE_PYTHON3_SSL` | dos | HTTPS in Python: `pockette-pkg`, yt-dlp, gallery-dl, streamlink |
| `BR2_PACKAGE_PYTHON3_ZLIB` | dos | compressed Python archives and web responses: yt-dlp is a zip, the stream tools read gzip |
| `BR2_PACKAGE_PYTHON3_PYEXPAT` | dos | XML for the stream tools (DASH manifests) |
| `BR2_PACKAGE_PYTHON3_UNICODEDATA` | dos | international host names and text in the stream tools |

## Budgets

Measured as the bytes of the target tree (`du -sb output/target`) at the end of the build; `ext4 used` is for comparison.

| Config | Budget | Measured | Note |
|---|---|---|---|
| `stage1` | **40 MB** | 29 MB ext4 used (2026-12-07 build) | menu, sound, report, SSH switch, six modules |
| `stage2` | **40 MB** | 9.2 to 11.0 MB target tree (2026-12-07 builds) | stage 1 plus our kernel's modules, cut to `modules.allow` (11 kept) |
| `dos` | **320 MB** | **Lowered from 410 MB on 2026-12-17** (built 309.0 MB): Solarus, AGS, Godot, Ren'Py and Pyxel left the image for opt-in packages (the maintainer; `RUNTIMES.md`). Before that: **Raised by 10 MB on 2026-12-16** (the maintainer) for network updates and the stream tools: OpenSSL and its command, the CA certificates and four Python modules (built 406.1 MB, was 397.1). **Raised by 154 MB on 2026-12-14** (built 397.1 MB, was 244.6) for mididos 0.3.0's built-in General MIDI synthesizer and its one sound bank, Fluid (R3) GM (148.4 MB, MIT; asked by mididos on the maintainer's decisions there): the bank is read at every DOS start on a low-priority thread (152 MB of RAM, about 2.3 s of card reading, mididos's estimates; not measured on a unit). **Raised by 1 MB on 2026-12-13** for Ren'Py's common scripts compiled at build time (about 0.8 MB: the read-only root made Ren'Py compile them at every start). **Lowered from 265 MB on 2026-12-12** when DOSBox Staging, iir1, opusfile and speexdsp were removed: built **243.9 MB** (it was 262.2 MB on 2026-12-12 before, both with nttplay, nttview, PlayFont, NTT-Files, mididos and LAUNCHER). (265 MB was raised from 260 MB on 2026-12-10 for mididos, about 3 MB.) **built 2026-12-09 without target LLVM: 231 MB target tree** (was 478.7 MB; the 157 MB of LLVM and clang and the rest of their development files are gone; nttplay and nttview, 9 MB, are not in that figure). Before: 320 MB ext4 used (2026-12-07 build); 452.3 MB target tree with every runtime (2026-12-08 build, AGS from source and its two games) | the graphics image. Mesa is built without target LLVM (`BR2_PACKAGE_MESA3D_HOST_LLVM_ONLY`, below). **Raised from 340 MB on 2026-12-08 for runtime parity with r3i6nos (the maintainer: parity is non-negotiable, size allowed past bare bones):** Ren'Py 61 MB, Godot 28 MB, Python 16 MB, Pyxel 7 MB, AGS 3.3 MB, LÖVE, Solarus, SDL3 and their libraries. Also carries our kernel's modules and `mali_kbase`. **Raised to 510 MB on 2026-12-09** for Commander and what it runs (the maintainer: "port Commander and anything else Commander needs"): nttplay 8.7 MB, ffmpeg-min 5.3 MB, Commander 1.0 MB, nttview 0.5 MB, bsdtar and its compressors, exfatprogs; **built 2026-12-09: 478.7 MB** |
| kernel `Image` | **23 MB** (target 16 MB) | 21.3 MB; 41.0 MB with `--full-kernel` | enforced by `inside-build.sh`; the base is TreeOS's Debian-derived config, cut by `trim.fragment` |

## The on-unit budget (from `BARE-BONES.md`, checked by the first-run report; a release is blocked on it)

| What | Budget | Stage 1 on the unit (2026-12-06, TreeOS's kernel) |
|---|---|---|
| Kernel start to the menu | under 5 s | 2.9 s to the first-run script: met |
| Idle load average | under 0.1 | 0.20 (0.03 on the first build): close |
| Processes above 1 percent of a core when idle | none | not listed yet |
| Memory in use when idle | under 100 MB | 67 MB: met |
| Idle draw, menu showing, backlight 105 | at or below 1.3 W | about 2.7 W with the USB Ethernet adapter in: **not met**; to measure with it out |

## The trimmed kernel

`image/br2-external/board/r36s/trim.fragment`, applied after `pockette.fragment`, takes out other makers' SoCs, PCI, SATA, ACPI, raw flash, RAID,
radios, wired NICs, cameras, virtual machines, the firewall and other GPUs. **The default since 2026-12-13**, after the unit ran it: the menu, sound, pad,
sleep, every runtime on Panfrost, DOS, NTT-Files, PlayFont, a USB keyboard, and SSH over a USB Ethernet adapter (`SPIKE-RESULTS.md`).
`image/build.sh --full-kernel` leaves the fragment out (outputs end in `-full`; `image/reflash.sh DISK --dos --full-kernel`).

| | full | trimmed |
|---|---|---|
| `Image` | 41.0 MB | 21.3 MB |
| built in (`=y`) | 3236 | 1707 |
| modules built | 1279 | 613 |

`tools/check-kernel-trim.py` (run after both builds) passes: every module in `modules.allow` is still built, and every device tree name with a
built-in driver keeps it but `jedec,spi-nor` (flash under a controller our tree leaves disabled). It looks for names in the two `Image` files, so
it cannot say a driver works. The video decoder's module (`hantro`) goes with the camera stack; it was not in `modules.allow`, so no image
ever carried it, and using it would mean bringing `MEDIA_SUPPORT` back.
