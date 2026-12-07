################################################################################
# Godot 3.6 as FRT: the same PortMaster-New file and hash as r3i6nos's tools/runtimes/godot/runtime.conf, extracted. One aarch64 executable
# linked to the image's SDL2 and zlib. The squashfs has no licence files, so FRT's and Godot's are kept beside this file (licences/).
# A prebuilt binary: building FRT from Godot 3.6's source is a roadmap item.
################################################################################

GODOT_FRT_POCKETTE_VERSION = 3.6
GODOT_FRT_POCKETTE_SOURCE = frt_$(GODOT_FRT_POCKETTE_VERSION).aarch64.squashfs
GODOT_FRT_POCKETTE_SITE = https://raw.githubusercontent.com/PortsMaster/PortMaster-New/16a1a4b7d3712ec59558d3281c0108abf370c24b/runtimes
GODOT_FRT_POCKETTE_LICENSE = MIT
GODOT_FRT_POCKETTE_LICENSE_FILES = LICENSE.frt LICENSE.godot COPYRIGHT.godot
GODOT_FRT_POCKETTE_EXTRACT_DEPENDENCIES = host-squashfs
GODOT_FRT_POCKETTE_DEPENDENCIES = sdl2 zlib

define GODOT_FRT_POCKETTE_EXTRACT_CMDS
	$(HOST_DIR)/bin/unsquashfs -no-xattrs -f -d $(@D) $(GODOT_FRT_POCKETTE_DL_DIR)/$(GODOT_FRT_POCKETTE_SOURCE)
	cp $(GODOT_FRT_POCKETTE_PKGDIR)/licences/* $(@D)/
endef

define GODOT_FRT_POCKETTE_INSTALL_TARGET_CMDS
	$(INSTALL) -D -m 0755 $(@D)/frt_3.6 $(TARGET_DIR)/usr/lib/pockette-runtimes/godot/frt_3.6
	$(INSTALL) -m 0644 $(@D)/LICENSE.frt $(@D)/LICENSE.godot $(@D)/COPYRIGHT.godot $(TARGET_DIR)/usr/lib/pockette-runtimes/godot/
	printf 'Godot 3.6 player (FRT): MIT (LICENSE.frt, LICENSE.godot, COPYRIGHT.godot)\nsource: https://github.com/efornara/frt and https://github.com/godotengine/godot (3.6-stable)\nbinary: PortMaster-New 16a1a4b runtimes/frt_3.6.aarch64.squashfs\n' > $(TARGET_DIR)/usr/lib/pockette-runtimes/godot/NOTICE.pockette
endef

$(eval $(generic-package))
