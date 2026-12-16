# The shared R36S build images

**One set of Docker images with the Debian packages already installed, so no R36S build downloads or stores them again.** Pockette owns it
(moved here from r3i6nos 2026-12-16).

| Kind | Base | What is in it | For |
|---|---|---|---|
| `build` | `rust:1.98-bookworm` | build-essential, binutils, ca-certificates, dpkg-dev, file, git, nodejs, pkg-config, python3, xz-utils, libsdl2-dev | an app's R36S package build (native C, Rust) |
| `clean` | `debian:bookworm` | libsdl2-2.0-0, libarchive-tools, python3 | the clean-room install and run: a package that needs more fails here as it would on the unit. Never add a build tool |
| `buildroot` | `debian:12` | what Buildroot, a kernel and U-Boot need on the host, user `builder` (uid 1000) | Pockette's firmware build (`image/builder.sh`) |

The definitions are `tools/build-image/<kind>.Dockerfile`. **`tools/r36s-image.sh <kind>`** prints the image's tag on stdout and builds the image
first if it is missing; the tag is `r36s-<kind>:<12 hex of the SHA-256 of the definition>`, so a changed definition is a new image and an unchanged
one is never rebuilt (`--tag KIND` prints the tag with no Docker). An app's build script:

    IMG="$("$POCKETTE/tools/r36s-image.sh" build)" || IMG=""
    docker run --rm --platform linux/arm64 -v ... "${IMG:-rust:1.98-bookworm}" ...

and its in-container script keeps its `apt-get install` for a build with no image (CI, no Pockette checkout): with the image the packages are
already there and apt only checks them. No app keeps its own copy of the definitions.

The images are `linux/arm64` only (native under Docker on an Apple chip), so there is no cross compiler in them.

## Changing an image

Edit the definition (a new tag, built on first use), keep `tests/test_r36s_image.sh` passing, and say what you added and why in the table above.
Old images stay until `docker image prune`.
