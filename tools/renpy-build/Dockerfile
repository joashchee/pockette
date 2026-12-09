# The build machine for Ren'Py's own build system (renpy-build, the one that makes Ren'Py's official Linux files), for linux/aarch64.
# Ubuntu 22.04 on an arm64 host, as renpy-build's README asks (Ubuntu 22.04); run privileged (debootstrap, chroot, sudo).
FROM ubuntu:22.04
ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update && apt-get install -y --no-install-recommends sudo git ca-certificates wget curl build-essential ccache unzip autoconf autoconf-archive automake \
    libtool-bin python2-dev python3-dev python3-venv python3-jinja2 python3-requests debootstrap qemu-user-static libgmp-dev libmpfr-dev libmpc-dev \
    software-properties-common libssl-dev libbz2-dev liblzma-dev bc cmake clang-15 llvm-15 lld-15 libxml2-dev quilt pkg-config yasm nasm \
    libavcodec-dev libavformat-dev libswresample-dev libswscale-dev libfreetype6-dev libfribidi-dev libsdl2-dev libsdl2-image-dev libjpeg-dev libharfbuzz-dev \
    systemd-container xz-utils file rsync patchelf \
 && rm -rf /var/lib/apt/lists/*
RUN useradd -m rb && echo 'rb ALL = (ALL) NOPASSWD : ALL' > /etc/sudoers.d/rb
