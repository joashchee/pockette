# TEMPORARY until r3i6nos delivers the shared R36S build image (hub: needs r3i6nos); then this file is dropped and build.sh uses that image.
# The build host for the image: Debian 12 with what Buildroot needs. Nothing from the repo is baked in.
FROM debian:12
RUN apt-get update && apt-get install -y --no-install-recommends \
      build-essential bc bzip2 ca-certificates cpio file git libncurses-dev patch perl python3 rsync unzip wget xz-utils which sed diffutils \
    && rm -rf /var/lib/apt/lists/*
RUN useradd -m -u 1000 builder && mkdir -p /build /dl /artifacts && chown builder:builder /build /dl /artifacts
USER builder
WORKDIR /build
