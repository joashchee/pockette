################################################################################
# DOSBox Staging v0.81.2 at a pinned commit, with r3i6nos's patches (package/dosbox-staging-pockette/r3, GPL-2.0-or-later like the files they change).
# Order, as in r3i6nos's scripts/build-dos-runtime.sh: 0001-r3i6nos.patch (applied by Buildroot from this folder; a subfolder is not applied), then import-dbopl.py (DBOPL from DOSBox 0.74-3's pinned source, never kept
# here), then lfn.patch and pad.patch, then the r3_* files.
################################################################################

DOSBOX_STAGING_POCKETTE_VERSION = 10de14255b48900d631985d7ffaf33ad7a9f707b
DOSBOX_STAGING_POCKETTE_SITE = $(call github,dosbox-staging,dosbox-staging,$(DOSBOX_STAGING_POCKETTE_VERSION))
DOSBOX_STAGING_POCKETTE_LICENSE = GPL-2.0+
DOSBOX_STAGING_POCKETTE_LICENSE_FILES = LICENSE
DOSBOX_STAGING_POCKETTE_EXTRA_DOWNLOADS = https://deb.debian.org/debian/pool/main/d/dosbox/dosbox_0.74-3.orig.tar.gz
DOSBOX_STAGING_POCKETTE_DEPENDENCIES = sdl2 libpng zlib opusfile speexdsp iir1 host-pkgconf

# cross build: Meson cannot run test programs, so the page size is given (4 KB, the arm64 kernels' page size) and
# 0002-pockette-cross-speexdsp.patch trusts Buildroot's speexdsp instead of testing it
# never -march=native or -mcpu=native (SIGILL on the unit, 2026-12-05): the compiler flags come from Buildroot's toolchain (cortex-a35)
DOSBOX_STAGING_POCKETTE_CONF_OPTS = \
	-Duse_opengl=false -Duse_fluidsynth=false -Duse_mt32emu=false -Duse_slirp=false \
	-Duse_sdl2_net=false -Duse_alsa=false -Duse_zlib_ng=false -Dunit_tests=disabled \
	-Dpagesize=4096

define DOSBOX_STAGING_POCKETTE_R3_CHANGES
	rm -rf $(@D)/.old && mkdir -p $(@D)/.old
	tar xzf $(DOSBOX_STAGING_POCKETTE_DL_DIR)/dosbox_0.74-3.orig.tar.gz -C $(@D)/.old
	python3 -I $(DOSBOX_STAGING_POCKETTE_PKGDIR)/r3/import-dbopl.py $(@D)/.old/dosbox-0.74-3 $(@D)
	cd $(@D) && patch -p1 < $(DOSBOX_STAGING_POCKETTE_PKGDIR)/r3/lfn.patch
	cd $(@D) && patch -p1 < $(DOSBOX_STAGING_POCKETTE_PKGDIR)/r3/pad.patch
	cp $(DOSBOX_STAGING_POCKETTE_PKGDIR)/r3/r3_lfn.cpp $(DOSBOX_STAGING_POCKETTE_PKGDIR)/r3/r3_lfn.h $(@D)/src/dos/
	cp $(DOSBOX_STAGING_POCKETTE_PKGDIR)/r3/r3_pad.cpp $(DOSBOX_STAGING_POCKETTE_PKGDIR)/r3/r3_pad.h $(DOSBOX_STAGING_POCKETTE_PKGDIR)/r3/r3_osk.h $(DOSBOX_STAGING_POCKETTE_PKGDIR)/r3/r3_keymap.h $(@D)/src/gui/
	rm -rf $(@D)/.old
endef
DOSBOX_STAGING_POCKETTE_POST_PATCH_HOOKS += DOSBOX_STAGING_POCKETTE_R3_CHANGES

# bare bones: no man pages, desktop files or icons
define DOSBOX_STAGING_POCKETTE_TRIM
	rm -rf $(TARGET_DIR)/usr/share/man $(TARGET_DIR)/usr/share/applications $(TARGET_DIR)/usr/share/icons $(TARGET_DIR)/usr/share/metainfo
endef
DOSBOX_STAGING_POCKETTE_POST_INSTALL_TARGET_HOOKS += DOSBOX_STAGING_POCKETTE_TRIM

$(eval $(meson-package))
