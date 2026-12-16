# The shared clean-install image for the apps' clean-room runs: Debian 12 with only what a package may need on the unit (libsdl2-2.0-0),
# what installs it (libarchive-tools: bsdtar, for pockette-apps) and python3, so a package that needs more fails here as it would there.
# Built by tools/r36s-image.sh (tag r36s-clean:<hash of this file>). Never add a build tool to it.
FROM debian:bookworm
ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update \
 && apt-get install -y --no-install-recommends libsdl2-2.0-0 libarchive-tools python3 \
 && rm -rf /var/lib/apt/lists/*
