# pockette-libmali

The installer's opt-in "Faster graphics" step, as a library: fetches Arm's Mali-G31 userspace driver and its licence, each pinned by URL,
size and SHA-256, and writes them to `pockette/libmali/` on the card's boot drive. Pockette's image never contains the driver; the image
runs Panfrost unless that folder is complete (`SOURCE.txt` is written last). Pins and sources: `docs/PINS.md`. MIT (the code here); the
driver keeps Arm's EULA, which the installer shows before the download.

`cargo test` runs against a local server; `cargo test -- --ignored` downloads the real 60 MB driver once. Tested on a Mac only.
