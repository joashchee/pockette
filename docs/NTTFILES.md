# NTT-Files on Pockette

NTT-Files is ansiapps' two-panel file manager and viewer for the R36S (C and SDL2, MIT): browse, view, copy, move, rename, make folders and
delete, with a viewer that identifies about 150 formats (pictures, ANSI art, archives, packages, disk images, documents) and plays music,
sound and video. It was r3i6nos's **Commander** until 2026-12-10, and replaced Commander here the same day. It is the menu's **NTT-Files**
item (graphics image only).

## How it gets into the image

`image/build.sh --nttfiles DIR`, where DIR holds the `NTTFiles.deb` its own build makes (arm64, Debian 12). `post-build.sh` unpacks the
program to `/usr/bin/nttfiles` and its notices to `/usr/share/pockette/licences/nttfiles/`. Nothing of it is kept in this repository.
Without `--nttfiles` the menu item says the image does not have it.

## What it runs, and what the image carries for it

| NTT-Files uses | For | On Pockette |
|---|---|---|
| SDL2 on KMS/DRM, the GPU driver chosen | its screen | the graphics image's SDL2; `pockette-gpu env` as games get it |
| `nttplay` | MIDI (256 voices, `NTTPLAY_VOICES`, set where every app is started), tracker modules, Neumetik's formats (the Play tab), `nttplay probe` lines on Info | **the shared packages' R36S build**, put in at build time with `image/build.sh --nttplay DIR` (DIR holds `nttplay`, `NOTICE` and `SOURCE`; or `--ntt DIR` with `nttplay/` and `nttview/` subfolders, as r3i6nos's build folder has them; proprietary, R36S-only grant, never in this repository) |
| `nttview` | (not called by NTT-Files) retro pictures from the command line, **the shared packages' R36S build** | the same way, with its samples in `/usr/share/nttview/samples` |
| `ffmpeg` | video and the sound it cannot read itself, progressive JPEG, WebP, TIFF, PSD | **r3i6nos's ffmpeg-min**: ffmpeg 5.1.6 with only those parts and x264, the same pins and lists, cross-built (`package/ffmpeg-min-pockette`), GPL-2.0+ |
| `bsdtar` | listing and opening members of 7-Zip, RAR, Cabinet, LHA, ISO, `.tar.bz2` | Buildroot's libarchive with bsdtar, xz, bzip2, zstd, lz4 |
| `R3I6NOS_APP_DATA` | its own files: `settings.conf` (colour theme, file colours), reports, Rec demo | `NTTFiles/` on the data card when one is open, else on the games card (`DATA-CARD.md`); set by the launcher, so it never asks. Settings saved as Commander are still read |

Without nttplay (a build without `--ntt`) NTT-Files still opens a MIDI file's Info, which says playing needs nttplay; without ffmpeg it shows
Info only for video; without bsdtar it lists only the archives it reads natively. Each says so; none fails.

## Running it

`pockette-run-nttfiles` (the menu's NTT-Files) sets SDL on KMS/DRM, the GPU driver, the data folder, and the start folders: with a data card
the left panel opens on it and the right on the games card; without one, the games card and the whole system (`/`). Quit from its main menu
(L1 + R1); Select and Start held for 2 seconds end it if it hangs (`pockette-quit`, as for games). Its output and which of nttplay, ffmpeg
and bsdtar it found go to `nttfiles.log` in the unit's folder on BOOT. `tools/make-nttfiles-corpus.sh` makes a test corpus for it.

The image brings one piece of music, "Citadel at Dawn" (`S31music` puts it in `Music/` on the games card once; delete it and it stays deleted).

## Performance (the R36S's hardware for speed; untested on our kernel)

| Lever | Answer |
|---|---|
| Real-time priority | not used yet: WAV plays on SDL's sound thread, music and video sound come from nttplay or ffmpeg through a pipe; to try if the Play tab underruns on the unit |
| More cores | the decoders it runs are separate processes, so they get their own core; NTT-Files itself is one thread that sleeps between looks for input |
| Cortex-A35 instructions | not tuned: the `.deb` is built with Debian's generic arm64 flags (`-O2`) |
| GPU | SDL2's renderer through Panfrost (or Arm's driver): one texture upload a frame |
| Video decoder (Hantro) and 2D engine | not used: ffmpeg-min decodes in software; mainline has no RGA node. A V4L2 M2M path is a later item |
| Governor | left as it is (schedutil): a file manager is mostly idle, unlike games, which run under `performance` |

## Not done or not known

- **NTT-Files has not run on a unit under this name** (an image with it was built and passed the in-image checks, 2026-12-10). Commander, the same program before the rename, started on the unit
  (2026-12-09).
