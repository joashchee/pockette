# The shared R36S build image: Debian 12 arm64 with Rust and every Debian package the apps' build scripts install, so no build downloads them again.
# Built by tools/r36s-image.sh (tag r36s-build:<hash of this file>). Nothing from any repo is baked in: a build mounts its sources.
# The image is always run as linux/arm64 (Docker on an Apple chip is that natively; x86 hosts emulate), so a build takes its NATIVE branch
# (uname -m = aarch64: gcc and libsdl2-dev, no cross compiler, no qemu-user-static). docs/BUILD-IMAGE.md.
FROM rust:1.98-bookworm
ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      build-essential binutils ca-certificates dpkg-dev file git nodejs pkg-config python3 xz-utils libsdl2-dev \
 && rm -rf /var/lib/apt/lists/*
