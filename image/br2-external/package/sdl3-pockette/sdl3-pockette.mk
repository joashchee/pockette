################################################################################
# SDL 3.4.20, the version r3i6nos's scripts/build_love.sh pins for LOVE 12 (Buildroot 2026.02.3 has no SDL3).
# A console build: KMS/DRM and ALSA only, like r3i6nos's, and no udev (the image has none; SDL finds the pad through /dev/input).
################################################################################

SDL3_POCKETTE_VERSION = 3.4.20
SDL3_POCKETTE_SOURCE = SDL3-$(SDL3_POCKETTE_VERSION).tar.gz
SDL3_POCKETTE_SITE = https://github.com/libsdl-org/SDL/releases/download/release-$(SDL3_POCKETTE_VERSION)
SDL3_POCKETTE_LICENSE = Zlib
SDL3_POCKETTE_LICENSE_FILES = LICENSE.txt
SDL3_POCKETTE_INSTALL_STAGING = YES
SDL3_POCKETTE_DEPENDENCIES = libdrm libgles libegl libgbm alsa-lib host-pkgconf
SDL3_POCKETTE_CONF_OPTS = \
	-DSDL_SHARED=ON -DSDL_STATIC=OFF -DSDL_TESTS=OFF -DSDL_EXAMPLES=OFF -DSDL_TEST_LIBRARY=OFF \
	-DSDL_X11=OFF -DSDL_WAYLAND=OFF -DSDL_PULSEAUDIO=OFF -DSDL_PIPEWIRE=OFF -DSDL_JACK=OFF -DSDL_SNDIO=OFF \
	-DSDL_VULKAN=OFF -DSDL_OPENGL=OFF -DSDL_OPENGLES=ON -DSDL_KMSDRM=ON -DSDL_ALSA=ON \
	-DSDL_LIBUDEV=OFF -DSDL_DBUS=OFF -DSDL_IBUS=OFF -DSDL_HIDAPI_LIBUSB=OFF -DSDL_UNIX_CONSOLE_BUILD=ON -DSDL_INSTALL=ON

$(eval $(cmake-package))
