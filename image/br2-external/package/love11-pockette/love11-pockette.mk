################################################################################
# LOVE 11.5 from its release tarball (autotools), as r3i6nos's scripts/build_love.sh builds it (same URL and hash), with LuaJIT.
# Its own prefix, so LOVE 12 can sit beside it: /usr/lib/love-11.5/bin/love. Built for the Cortex-A35 (Buildroot's flags), never -march=native.
################################################################################

LOVE11_POCKETTE_VERSION = 11.5
LOVE11_POCKETTE_SOURCE = love-$(LOVE11_POCKETTE_VERSION)-linux-src.tar.gz
LOVE11_POCKETTE_SITE = https://github.com/love2d/love/releases/download/$(LOVE11_POCKETTE_VERSION)
LOVE11_POCKETTE_LICENSE = Zlib (LOVE), MIT, BSD and others for bundled libraries (license.txt)
LOVE11_POCKETTE_LICENSE_FILES = license.txt
LOVE11_POCKETTE_DEPENDENCIES = sdl2 luajit-pockette openal freetype zlib libmodplug libvorbis libogg libtheora mpg123 host-pkgconf
# the later --prefix and --exec-prefix win over Buildroot's /usr
LOVE11_POCKETTE_CONF_OPTS = --prefix=/usr/lib/love-11.5 --exec-prefix=/usr/lib/love-11.5 \
	--with-lua=luajit --disable-gme --disable-sdltest
LOVE11_POCKETTE_CONF_ENV = ac_cv_prog_SDL2_CONFIG=no

define LOVE11_POCKETTE_TRIM
	rm -rf $(TARGET_DIR)/usr/lib/love-11.5/share $(TARGET_DIR)/usr/lib/love-11.5/include
	rm -f $(TARGET_DIR)/usr/lib/love-11.5/lib/*.la
endef
LOVE11_POCKETTE_POST_INSTALL_TARGET_HOOKS += LOVE11_POCKETTE_TRIM

$(eval $(autotools-package))
