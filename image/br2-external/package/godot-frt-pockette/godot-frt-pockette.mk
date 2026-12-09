################################################################################
# Godot 3.6 player (FRT) built from source: efornara/godot3 (branch frt, the Godot 3.6.3 tree FRT's author keeps for it) with efornara/frt's
# platform folder in platform/frt, as FRT's own scripts/basic_compile.sh builds it (platform=frt tools=no, release, SDL2 from the image) but cross
# built here with Buildroot's toolchain and -mcpu=cortex-a35, never -march=native. Godot's own thirdparty libraries are the bundled ones.
# The binary is installed under the old name frt_3.6 so the launcher and r3i6nos's scripts stay as they are.
################################################################################

GODOT_FRT_POCKETTE_VERSION = 3.6.3
GODOT_FRT_POCKETTE_GODOT_COMMIT = e6522ac5aa6fb6f2c974ac0aa599e47e5e3f4b65
GODOT_FRT_POCKETTE_SOURCE = $(GODOT_FRT_POCKETTE_GODOT_COMMIT).tar.gz
GODOT_FRT_POCKETTE_SITE = https://github.com/efornara/godot3/archive
GODOT_FRT_POCKETTE_EXTRA_DOWNLOADS = https://github.com/efornara/frt/archive/refs/tags/3.6.3-1.tar.gz
GODOT_FRT_POCKETTE_LICENSE = MIT
GODOT_FRT_POCKETTE_LICENSE_FILES = LICENSE.txt COPYRIGHT.txt
GODOT_FRT_POCKETTE_DEPENDENCIES = host-scons host-pkgconf sdl2 zlib

define GODOT_FRT_POCKETTE_EXTRACT_EXTRA
	mkdir -p $(@D)/platform/frt
	tar xzf $(GODOT_FRT_POCKETTE_DL_DIR)/3.6.3-1.tar.gz --strip-components=1 -C $(@D)/platform/frt
endef
GODOT_FRT_POCKETTE_POST_EXTRACT_HOOKS += GODOT_FRT_POCKETTE_EXTRACT_EXTRA

define GODOT_FRT_POCKETTE_BUILD_CMDS
	cd $(@D) && $(TARGET_MAKE_ENV) PATH=$(STAGING_DIR)/usr/bin:$(BR_PATH) $(HOST_DIR)/bin/scons \
		-j$(PARALLEL_JOBS) platform=frt tools=no target=release arch=arm64 \
		triple=$(patsubst %-,%,$(notdir $(TARGET_CROSS))) verbose=yes warnings=no progress=no production=yes \
		LINKFLAGS=-s CCFLAGS="-mcpu=cortex-a35"
endef

define GODOT_FRT_POCKETTE_INSTALL_TARGET_CMDS
	$(INSTALL) -D -m 0755 $$(ls $(@D)/bin/godot.frt.* | head -n 1) $(TARGET_DIR)/usr/lib/pockette-runtimes/godot/frt_3.6
	$(INSTALL) -m 0644 $(@D)/LICENSE.txt $(TARGET_DIR)/usr/lib/pockette-runtimes/godot/LICENSE.godot
	$(INSTALL) -m 0644 $(@D)/COPYRIGHT.txt $(TARGET_DIR)/usr/lib/pockette-runtimes/godot/COPYRIGHT.godot
	$(INSTALL) -m 0644 $(@D)/platform/frt/LICENSE $(TARGET_DIR)/usr/lib/pockette-runtimes/godot/LICENSE.frt
	printf 'Godot 3.6.3 player (FRT 3.6.3-1): MIT (LICENSE.frt, LICENSE.godot, COPYRIGHT.godot)\nsource: https://github.com/efornara/godot3 (branch frt, commit $(GODOT_FRT_POCKETTE_GODOT_COMMIT)) and https://github.com/efornara/frt (tag 3.6.3-1)\nbuilt here from that source with SCons, SDL2 from the image\n' > $(TARGET_DIR)/usr/lib/pockette-runtimes/godot/NOTICE.pockette
endef

$(eval $(generic-package))
