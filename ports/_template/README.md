# Port template

For bringing an open-source program or game engine to Pockette. Not a port: it has no `app.conf`.

1. Copy this folder to `ports/<name>/`; rename `app.conf.template` to `app.conf` and `build.sh.template` to `build.sh`; fill them in.
2. `tools/build-port.sh <name> --validate`, then `--prepare-only some/folder` to check the pin and the patches.
3. Build (needs Docker): `docker run --rm -v "$PWD":/src -w /src debian:bookworm tools/build-port.sh <name> --smoke`.
4. Put `build-out/ports/<NAME>.deb` in `pockette/install/` on a card (`docs/APPS.md`).

On the unit the package is unpacked into `/data/apps/<name>/` with no maintainer script; the program runs on SDL KMS/DRM with ALSA, as
root, and holding Select and Start for 2 s ends it. Never ship proprietary source, ROMs, BIOS files or game data. A third-party port
draws its own screen and keeps its own controls; an app made for Pockette also follows `docs/UI.md`. Say what was not run on a unit.
