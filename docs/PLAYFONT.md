# PlayFont on Pockette (ported 2026-12-10)

**Not in the first release** (the maintainer, 2027-01-01). Its menu item shows only where it is: in an image built with it, or added from a card's `pockette/install/`.

PlayFont is ansiapps' SoundFont and synth host: SoundFonts (`.sf2`, DLS) and Neumetik's built-in engines, played live from a MIDI
keyboard, in the r3i6nos-ansiapps text-mode theme (setup, a monitor, keymap, MIDI learn, takes, a device report). It is a **proprietary,
sold app**: it is not in this repository and not built here. **Pockette's releases carry it** (decided by the maintainer 2026-12-12),
as a binary with its notices, so a release image is built with `--playfont`. The menu's **PlayFont** item starts it (graphics image only).

## How it gets into the image

- Only as the `PlayFont.deb` PlayFont's own build makes (version 0.3.5 at the port): `image/build.sh --playfont DIR`, where DIR holds
  `PlayFont.deb`. `post-build.sh` checks that the program is an arm64 binary, then unpacks `usr/bin/playfont`, `usr/share/playfont/app.js`
  (its screen code; the program finds it at `../share/playfont/app.js`) and its notices into `/usr/share/pockette/licences/playfont/`.
  Without `--playfont` the menu item says "PlayFont: not in this image".
- It needs only SDL2, libm, libgcc and libc, all in the graphics image. **No GPL code in it**; the `.deb` is arm64 Debian 12's glibc, which the
  image's newer one runs.
- **Releases:** a release image carries it only when the maintainer says so (it is a sold app). Until then it is a local build option.

## Running it

`pockette-run-playfont` (the menu's PlayFont) sets SDL on KMS/DRM with ALSA, the GPU driver (`pockette-gpu env`), and its data folder:
`PlayFont/` on the data card when one is open, else on the games card (`setup.json`, `SoundFonts/`, `Recordings/`, `Racks/`, takes, its
reports), passed as `--data` so PlayFont never asks where its data is. L1 + R1 opens its main menu (Quit leaves); Select and Start held for 2
seconds end it if it hangs (`pockette-quit`). Its output goes to `playfont.log` in the unit's folder on BOOT. SoundFonts are the user's own: none
ships. `tests/test_playfont.sh` checks the launcher against a fake program (dash and bash).

## Performance (the R36S's hardware for speed; untested on our kernel)

| Lever | Answer |
|---|---|
| Real-time priority | PlayFont asks for it for its sound thread; a refusal is normal. It was granted on the stock kernel's unit (2026-12-03); on Pockette's kernel untested |
| More cores | its engines and font loads use the four cores (measured on the stock kernel's unit, 2026-12-04: five Yamaha engines under 17% on all cores); untested here |
| Cortex-A35 instructions | built by PlayFont's own build for the Cortex-A35, never `-march=native` |
| GPU | SDL2's renderer through Panfrost (or Arm's driver) for a text-mode screen |
| Video decoder, 2D engine | not used |
| Governor | left as it is (schedutil); PlayFont's own Best Performance and Energy Saving settings choose how often the pad is read |

## Not done or not known

- **Never run on our kernel, and the image with it not built here:** whether it starts on KMS/DRM, draws, takes the pad right, finds ALSA and
  the USB MIDI keyboard (the kernel's `snd-usb-audio` and `/dev/snd/midi*`) is unknown until a unit run. Its own report
  (`pockette-run-playfont --report`) is the first check; USB MIDI and a USB sound card were unanswered even on the stock kernel.
- Idle power on the stock kernel was too high on the first run; not measured on ours.
- The raw button numbers its theme reads are the stock kernel's; our pad has the same codes (`RUNTIMES.md`, "The pad").
- The image grows by about 21 MB (budget 510 MB, graphics image 478.7 MB before it): `tools/check-image-budget.py` has the count.
