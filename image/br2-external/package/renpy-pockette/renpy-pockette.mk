################################################################################
# Ren'Py 8.3.4 built from source with Ren'Py's own build system (renpy-build, tag renpy-8.3.4.24120703; renpy and pygame_sdl2 at 8.3.4.24120703 and
# renpy-8.3.4.24120703), for linux aarch64 with Python 3.9.10: tools/renpy-build/build.sh then tools/renpy-build/assemble.sh make
# build-out/renpy-runtime/renpy-8.3.4-aarch64, which this package copies (the Docker build sees build-out as /artifacts). SDL2, FreeType, FFmpeg and the
# rest are inside librenpython.so (renpy-build's own static builds); the Python library is compiled files. No Live2D and no Steamworks (proprietary SDKs).
# Unlike PortMaster's build, its controller module and GL renderers are on. Licence: LICENSE.txt here (Ren'Py's, MIT with LGPL-2.1+ and Zlib parts).
################################################################################

RENPY_POCKETTE_VERSION = 8.3.4
RENPY_POCKETTE_SITE = /artifacts/renpy-runtime/renpy-8.3.4-aarch64
RENPY_POCKETTE_SITE_METHOD = local
RENPY_POCKETTE_LICENSE = MIT, LGPL-2.1+, Zlib
RENPY_POCKETTE_LICENSE_FILES = LICENSE.txt
# the licence text is kept beside this file, not in the built tree that legal-info reads
define RENPY_POCKETTE_LEGAL_LICENSE
	cp $(RENPY_POCKETTE_PKGDIR)/LICENSE.txt $(RENPY_POCKETTE_DIR)/LICENSE.txt
endef
RENPY_POCKETTE_PRE_LEGAL_INFO_HOOKS += RENPY_POCKETTE_LEGAL_LICENSE

define RENPY_POCKETTE_INSTALL_TARGET_CMDS
	rm -rf $(TARGET_DIR)/usr/lib/pockette-runtimes/renpy
	mkdir -p $(TARGET_DIR)/usr/lib/pockette-runtimes
	cp -a $(@D) $(TARGET_DIR)/usr/lib/pockette-runtimes/renpy
	rm -rf $(TARGET_DIR)/usr/lib/pockette-runtimes/renpy/.stamp_* $(TARGET_DIR)/usr/lib/pockette-runtimes/renpy/.applied_patches_list
	$(INSTALL) -m 0644 $(RENPY_POCKETTE_PKGDIR)/LICENSE.txt $(TARGET_DIR)/usr/lib/pockette-runtimes/renpy/renpy/LICENSE.txt
	printf 'Ren'"'"'Py 8.3.4 (MIT, with LGPL-2.1+ and Zlib parts: renpy/LICENSE.txt)\nsource: https://github.com/renpy/renpy (tag 8.3.4.24120703), https://github.com/renpy/pygame_sdl2 (tag renpy-8.3.4.24120703) and https://github.com/renpy/renpy-build (tag renpy-8.3.4.24120703)\nbuilt here from that source with renpy-build (tools/renpy-build), Python 3.9.10, without Live2D and Steamworks\n' > $(TARGET_DIR)/usr/lib/pockette-runtimes/renpy/NOTICE.pockette
endef

$(eval $(generic-package))
