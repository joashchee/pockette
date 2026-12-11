################################################################################
# Solarus 1.6.5: Buildroot 2026.02.3's package/solarus (same tarball, hash and patches, copied here), tied to luajit-pockette, because
# Buildroot's falls back to the lua package when its own luajit is off (and that one refuses an arm64 build machine). OpenGL ES, no GUI.
################################################################################

SOLARUS_POCKETTE_VERSION = 1.6.5
SOLARUS_POCKETTE_SITE = https://gitlab.com/solarus-games/solarus/-/archive/v$(SOLARUS_POCKETTE_VERSION)
SOLARUS_POCKETTE_SOURCE = solarus-v$(SOLARUS_POCKETTE_VERSION).tar.bz2
SOLARUS_POCKETTE_LICENSE = GPL-3.0 (code), CC-BY-SA-4.0 (Solarus logos and icons), CC-BY-SA-3.0 (GUI icons)
SOLARUS_POCKETTE_LICENSE_FILES = license.txt
SOLARUS_POCKETTE_DEPENDENCIES = glm libmodplug libogg libvorbis openal physfs sdl2 sdl2_image sdl2_ttf libgles luajit-pockette
SOLARUS_POCKETTE_CONF_OPTS = -DSOLARUS_GUI=OFF -DSOLARUS_TESTS=OFF -DSOLARUS_GL_ES=ON -DSOLARUS_USE_LUAJIT=ON \
	-DCMAKE_POLICY_VERSION_MINIMUM=3.5 \
	-DCMAKE_CXX_FLAGS="$(TARGET_CXXFLAGS) -DGLM_ENABLE_EXPERIMENTAL"
# Buildroot's GLM (1.0) refuses the gtx headers Solarus 1.6.5 includes unless they are asked for (found building it, 2026-12-08)

# patch 0003 includes this header: the D-pad's four buttons reported as hat 0 too (tests/test_solarus_dpad.sh tests the header itself)
define SOLARUS_POCKETTE_DPAD
	cp $(SOLARUS_POCKETTE_PKGDIR)/pockette_dpad.h $(@D)/src/core/pockette_dpad.h
endef
SOLARUS_POCKETTE_POST_PATCH_HOOKS += SOLARUS_POCKETTE_DPAD

define SOLARUS_POCKETTE_TRIM
	rm -rf $(TARGET_DIR)/usr/include/solarus $(TARGET_DIR)/usr/share/applications $(TARGET_DIR)/usr/share/icons $(TARGET_DIR)/usr/share/pixmaps
endef
SOLARUS_POCKETTE_POST_INSTALL_TARGET_HOOKS += SOLARUS_POCKETTE_TRIM

$(eval $(cmake-package))
