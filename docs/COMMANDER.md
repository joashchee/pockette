# Commander on Pockette (ported 2026-12-09)

Commander is r3i6nos's two-panel file manager (r3i6nos `apps/commander-native/`, MIT, same maintainer): browse, view, copy, move, rename, make
folders and delete, in the r3i6nos-ansiapps text-mode theme, with a viewer that identifies about 150 formats (pictures, ANSI art, archives,
packages, disk images, documents) and plays music, sound and video. The maintainer asked for it on 2026-12-09 ("port Commander, and anything
else Commander needs"). It is the menu's **Commander** item (graphics image only).

## How it is built (`image/br2-external/package/commander-pockette/`)

- From **r3i6nos's public source at a pinned commit** (`b16ba6a`, downloaded at build time and checked by SHA-256), never copied into this
  repository: `apps/commander-native/commander.c` against r3i6nos's C theme (`theme/`, with ANSIapps Mono's tables), as r3i6nos's
  `scripts/build_native_app.sh` builds it (gnu11, `-O2`, SDL2, libm), with Buildroot's Cortex-A35 flags (never `-march=native`).
- **One change, `0001-mainline-pad-layout.patch` (Pockette's, MIT):** r3i6nos's C theme reads the pad by the stock 4.4 kernel's raw button
  numbers (D-pad 8 to 11, Select 12, Start 13, L3 14, R3 15, Fn 16). Our mainline `r36s_Gamepad` numbers them by evdev code (Select 8, Start 9,
  Fn 10, L3 11, R3 12, D-pad 13 to 16), so without it the D-pad, Select, Start, Fn and the stick clicks would do the wrong things.
  `r3_pad_raw()` translates them when `R3I6NOS_PAD_LAYOUT=mainline` (the launcher sets it), as the DOS runtime's pad already does. It is
  offered to r3i6nos, whose LÖVE theme has the same gap; once r3i6nos carries it, the patch goes.

## What it runs, and what the image carries for it

| Commander uses | For | On Pockette |
|---|---|---|
| SDL2 on KMS/DRM, the GPU driver chosen | its screen | the graphics image's SDL2; `pockette-gpu env` as games get it |
| `nttplay` | MIDI, tracker modules, Neumetik's formats (the Play tab), `nttplay probe` lines on Info | **r3i6nos's binary**, put in at build time with `image/build.sh --ntt DIR` (DIR holds `nttplay/` and `nttview/` as r3i6nos's build folder has them; proprietary, R36S-only grant, never in this repository) |
| `nttview` | (not called by Commander) retro pictures from the command line; r3i6nos ships it beside nttplay | the same way, with its samples in `/usr/share/nttview/samples` |
| `ffmpeg` | video and the sound it cannot read itself, progressive JPEG, WebP, TIFF, PSD | **r3i6nos's ffmpeg-min**: ffmpeg 5.1.6 with only those parts and x264, the same pins and lists, cross-built (`package/ffmpeg-min-pockette`), GPL-2.0+ |
| `bsdtar` | listing and opening members of 7-Zip, RAR, Cabinet, LHA, ISO, `.tar.bz2` | Buildroot's libarchive with bsdtar, xz, bzip2, zstd, lz4 |
| `R3I6NOS_APP_DATA` | its own files: `settings.conf` (colour theme, file colours), reports, Rec demo | `Commander/` on the data card when one is open, else on the games card (`DATA-CARD.md`); set by the launcher, so it never asks |

Without nttplay (a build without `--ntt`) Commander still opens a MIDI file's Info, which says playing needs nttplay; without ffmpeg it shows
Info only for video; without bsdtar it lists only the archives it reads natively. Each says so; none fails.

## Running it

`pockette-run-commander` (the menu's Commander) sets SDL on KMS/DRM, the GPU driver, `R3I6NOS_PAD_LAYOUT=mainline`, the data folder, and the
start folders: with a data card the left panel opens on it and the right on the games card (r3i6nos's rule); without one, the games card and
the whole system (`/`). Quit from its Start menu; Select and Start held for 2 seconds end it if it hangs (`pockette-quit`, as for games). Its
output and which of nttplay, ffmpeg and bsdtar it found go to `commander.log` in the unit's folder on BOOT.

## Performance (the R36S's hardware for speed; untested on our kernel)

| Lever | Answer |
|---|---|
| Real-time priority | not used yet: WAV plays on SDL's sound thread, music and video sound come from nttplay or ffmpeg through a pipe; to try if the Play tab underruns on the unit |
| More cores | the decoders it runs are separate processes, so they get their own core; Commander itself is one thread that sleeps between looks for input (its wait naps rather than using SDL's 1 ms poll under KMSDRM, r3i6nos's power finding) |
| Cortex-A35 instructions | Buildroot's `-mcpu=cortex-a35` flags; never `-march=native` |
| GPU | SDL2's renderer through Panfrost (or Arm's driver): one texture upload a frame, presented four times after a change (r3i6nos's rule for KMSDRM) |
| Video decoder (Hantro) and 2D engine | not used: ffmpeg-min decodes in software (r3i6nos's choice); mainline has no RGA node. A V4L2 M2M path is a later item |
| Governor | left as it is (schedutil): a file manager is mostly idle, unlike games, which run under `performance` |

r3i6nos's figures for Commander were taken on the stock kernel; on Pockette's kernel nothing is measured yet.

## Not done or not known

- **Not run on a unit, and not run at all here:** the binary is built in the graphics image; whether it starts on our KMS/DRM, draws, and takes
  the pad right is unknown until the first unit run. Its `--selftest` has not been run in the image yet.
- nttplay's `NOTICE` lists its third-party code; it and nttview's ship in `/usr/share/pockette/licences/`.
- r3i6nos's other native apps (IO Checker, Font Editor) and the screen mirror are not ported.
