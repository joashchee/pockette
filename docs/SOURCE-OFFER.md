# GPL source offer (written 2026-12-07; shipped with every release as `SOURCE-OFFER.txt`)

Every Pockette release carries the complete corresponding source of the GPL and LGPL software in it, **in the release
itself**, so no written offer is needed: `legal-info.tgz` (Buildroot's `make legal-info`, `image/build.sh --legal`: every target package's
licence, its source archive and our patches, mididos and DOSBox Pure and Pyxel's Rust crates among them; compilers and build tools
are left out), Buildroot's own tarball, `loader-source.tgz` (`image/loader/build-loader.sh`) or `legal-info-stage2.tgz` for a card image's U-Boot and, for parts built outside Buildroot, the archives listed below. `image/release.sh` refuses to
make a release without them.

The text that goes in each release:

```
Pockette <version>: source for the free software in this release

This release contains software under the GNU GPL and LGPL and other free licences. The complete corresponding source
code of every such part, with the build scripts and our patches, is published with this release:

  legal-info.tgz       every package in the root file system: licence texts, source archives, patches, and the
                       manifest (legal-info/manifest.csv) naming each package, its version and licence
  loader-source.tgz    (a card image) the boot loader, U-Boot: its source, our files, the configuration, licences
                       (legal-info-stage2.tgz instead, for a card image with the stage 2 loader)
  buildroot-*.tar.xz   the build system these are built with
  <extra archives>     parts built outside Buildroot (listed in this file by the release script)

The scripts that build the image are in the Pockette repository at the tag of this release (MIT, see LICENSE).
If any of these is missing from the release page, open an issue on the repository and the source will be provided,
for at least three years after this release, at no charge beyond the cost of shipping it.
```

## What each kind of release must carry

| Release holds | Source it needs | How |
|---|---|---|
| A root file system from Buildroot (stage 1, the DOS runtime) | every package's source and patches | `legal-info.tgz` from the same build (`image/build.sh` makes it) |
| Kernel modules taken from TreeOS's 6.15.6 kernel (stage 1 only) | that kernel's source and config | **TreeOS's kernel source archive and `config-6.12-r36s`/6.15.6 config, fetched and added as an extra archive**; until it is, stage 1 rootfs is not released |
| Our own kernel and U-Boot (stage 2) | their source at the pinned commits, our patches, the config | Buildroot builds both, so `legal-info.tgz` holds them |
| Pockette's loader (`--loader pockette`): U-Boot 2026.01, unpatched | its tarball, our device tree, configuration, boot commands and build script | `loader-source.tgz` from the same build |
| The runtimes built from source (LÖVE 11.5 and 12.0, SDL3, LuaJIT, Solarus) | their source and patches | `legal-info.tgz` (our packages carry their licence files) |
| Ren'Py 8.3.4 (built from source since 2026-12-10 with renpy-build), the AGS engine since 2026-12-08, the Godot 3.6.3 player (FRT) and Pyxel 2.2.8 (built from source: its source and patch go in `legal-info` like every built package, once `legal-info` is made for the graphics image) (`RUNTIMES.md`) | Ren'Py's LGPL-2.1+ parts need their source; the rest (MIT, Artistic-2.0, Zlib) need their licence and notices | **extra archives with the sources of everything in it** (`tools/fetch-renpy-source.sh`: Ren'Py, renpy-build with the tarballs it builds from, pygame_sdl2, aom, libavif, libyuv, and the Python packages it installs with pip), each passed to the release script with `--extra` when a graphics image is released; `legal-info.tgz` keeps the licence files and the squashfs as shipped |
| ffmpeg-min (ffmpeg 5.1.6 with x264, GPL-2.0+), for NTT-Files (graphics image, 2026-12-09) | ffmpeg's and x264's source and the configure flags | `legal-info.tgz` has ffmpeg's tarball (its flags are in the repository's package); **x264 is an extra download, and `legal-info` keeps it** (seen 2026-12-12) |
| nttplay and nttview (proprietary, R36S-only grant) | none (not free software) | their NOTICE (third-party list) in `/usr/share/pockette/licences/` on the image |
| Rockchip `rkbin` files | none (binary, Rockchip's licence) | their `LICENSE` with them, in the image and the release |
