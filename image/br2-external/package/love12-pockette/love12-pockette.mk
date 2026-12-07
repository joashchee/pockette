################################################################################
# LOVE 12.0: love2d/love main at the commit r3i6nos's scripts/build_love.sh pins (2026-11-05, same hash), CMake, with LuaJIT and SDL3.
# Its own prefix beside LOVE 11.5: /usr/lib/love-12.0/bin/love. Built for the Cortex-A35 (Buildroot's flags), never -march=native.
################################################################################

LOVE12_POCKETTE_VERSION = def245102c67909f9902095af613b1ae05249b62
LOVE12_POCKETTE_SITE = $(call github,love2d,love,$(LOVE12_POCKETTE_VERSION))
LOVE12_POCKETTE_LICENSE = Zlib (LOVE), MIT, BSD and others for bundled libraries (license.txt)
LOVE12_POCKETTE_LICENSE_FILES = license.txt
LOVE12_POCKETTE_SUPPORTS_IN_SOURCE_BUILD = NO
LOVE12_POCKETTE_DEPENDENCIES = sdl3-pockette luajit-pockette openal freetype harfbuzz zlib libmodplug libvorbis libogg libtheora host-pkgconf
LOVE12_POCKETTE_CONF_OPTS = -DLOVE_JIT=ON -DCMAKE_INSTALL_PREFIX=/usr/lib/love-12.0 \
	-DCMAKE_INSTALL_RPATH=/usr/lib/love-12.0/lib -DCMAKE_BUILD_WITH_INSTALL_RPATH=ON \
	-DBUILD_SHARED_LIBS=OFF -DCMAKE_POSITION_INDEPENDENT_CODE=ON
# its bundled libraries (box2d, glslang, physfs...) follow BUILD_SHARED_LIBS, which Buildroot turns on, and its install step copies only love and
# liblove: built static (and PIC) they go inside liblove (found in the image, 2026-12-08: "liblove_3p_box2d.so: cannot open shared object file")

define LOVE12_POCKETTE_TRIM
	rm -rf $(TARGET_DIR)/usr/lib/love-12.0/share $(TARGET_DIR)/usr/lib/love-12.0/include
endef
LOVE12_POCKETTE_POST_INSTALL_TARGET_HOOKS += LOVE12_POCKETTE_TRIM

$(eval $(cmake-package))
