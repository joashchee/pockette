################################################################################
# Ren'Py 8.3.4: the same PortMaster-New file and hash as r3i6nos's tools/runtimes/renpy/runtime.conf, extracted (never mounted),
# lib/python3.9 dropped as r3i6nos does (the py3 launcher uses lib/py3-linux-aarch64 and lib/python3.12). Its own Python and
# Cython modules; links the image's SDL2 and SDL2_image. A prebuilt binary: building Ren'Py from source is a roadmap item.
################################################################################

RENPY_POCKETTE_VERSION = 8.3.4
RENPY_POCKETTE_SOURCE = renpy_$(RENPY_POCKETTE_VERSION).aarch64.squashfs
RENPY_POCKETTE_SITE = https://raw.githubusercontent.com/PortsMaster/PortMaster-New/16a1a4b7d3712ec59558d3281c0108abf370c24b/runtimes
RENPY_POCKETTE_LICENSE = MIT, LGPL-2.1+, Zlib
RENPY_POCKETTE_LICENSE_FILES = rt/renpy/LICENSE.txt
RENPY_POCKETTE_EXTRACT_DEPENDENCIES = host-squashfs
RENPY_POCKETTE_DEPENDENCIES = sdl2 sdl2_image

define RENPY_POCKETTE_EXTRACT_CMDS
	$(HOST_DIR)/bin/unsquashfs -no-xattrs -f -d $(@D)/rt $(RENPY_POCKETTE_DL_DIR)/$(RENPY_POCKETTE_SOURCE)
	rm -rf $(@D)/rt/lib/python3.9
endef

define RENPY_POCKETTE_INSTALL_TARGET_CMDS
	rm -rf $(TARGET_DIR)/usr/lib/pockette-runtimes/renpy
	mkdir -p $(TARGET_DIR)/usr/lib/pockette-runtimes
	cp -a $(@D)/rt $(TARGET_DIR)/usr/lib/pockette-runtimes/renpy
	printf 'Ren'"'"'Py 8.3.4 (MIT, with LGPL-2.1+ and Zlib parts: renpy/LICENSE.txt)\nsource: https://github.com/renpy/renpy (tag 8.3.4) and https://github.com/renpy/renpy-build\nbinary: PortMaster-New 16a1a4b runtimes/renpy_8.3.4.aarch64.squashfs\n' > $(TARGET_DIR)/usr/lib/pockette-runtimes/renpy/NOTICE.pockette
endef

$(eval $(generic-package))
