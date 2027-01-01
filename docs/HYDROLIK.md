# Hydrolik on Pockette (built in 2026-12-15)

**Not in the first release** (the maintainer, 2027-01-01). Its menu item shows only where it is: in an image built with it, or added from a card's `pockette/install/`.

Hydrolik is ansiapps' music player for the R36S: a library, a queue, playlists, gapless playback and an equalizer on the pad, in the
r3i6nos-ansiapps text-mode theme. It decodes nothing itself: it runs nttplay, the image's one music decoder, for every format nttplay reads.
It is **proprietary and free for the R36S**: it is not in this repository and not built here. **Pockette's images and releases carry it**
(decided by the maintainer 2026-12-14), as a binary with its notices, never its source. The menu's **Hydrolik** item starts it (graphics image
only). **Not run on a unit.**

## How it gets into the image

- Only as the `Hydrolik.deb` Hydrolik's own build makes (version 0.0.6 when built in): `image/build.sh --hydrolik DIR`, where DIR holds
  `Hydrolik.deb`. `post-build.sh` checks that the program is an arm64 binary, then unpacks `usr/games/hydrolik` to `/usr/bin/hydrolik` and its
  notices (`copyright`, `NOTICE`, ANSIapps Mono's MIT licence) into `/usr/share/pockette/licences/hydrolik/`; a missing notice stops the build.
  Without `--hydrolik` the menu item says "Hydrolik: not in this image".
- It needs SDL2, libc, libm and libgcc_s, all in the graphics image, and **nttplay** (`image/build.sh --ntt`): without nttplay the build says so
  and Hydrolik's own start screen says it cannot play.
- A newer `Hydrolik.deb` dropped in `pockette/install/` on a card wins over the built-in one (`APPS.md`).

## Running it

`pockette-run-hydrolik` (the menu's Hydrolik) starts it as PlayFont is started: SDL on KMS/DRM with ALSA, the GPU driver (`pockette-gpu env`),
and its folder `Hydrolik/` on the data card when one is open, else on the games card, passed as `--data` and as r3i6nos's `R3I6NOS_APP_DATA`
(with `R3I6NOS_ROMS` and `R3I6NOS_DATA_CARD`), so Hydrolik never asks where its files are; the music it plays goes in that folder's music
folder. It runs in its own process group: Select and Start held for 2 seconds end it if it hangs (`pockette-quit`). It reads Pockette's toasts
(headphones, USB, the data card) and reopens its sound after a USB audio change. Its output goes to `hydrolik.log` in the unit's folder on
BOOT. `tests/test_hydrolik.sh` checks the launcher against a fake program (sh, dash and bash).

## Performance

Hydrolik's own README answers the R36S speed checklist (real-time priority for its sound thread, the cores, the A35's instructions). On
Pockette's kernel all of it is untested.
