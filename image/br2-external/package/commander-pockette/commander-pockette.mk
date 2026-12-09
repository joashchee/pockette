################################################################################
# Commander, r3i6nos's two-panel file manager (decided by the maintainer 2026-12-09: "port Commander"; docs/COMMANDER.md). Built from r3i6nos's
# public source (MIT) at a pinned commit, never copied into this repository: apps/commander-native/commander.c against r3i6nos's C theme (theme/,
# MIT, with ANSIapps Mono's tables, MIT), as r3i6nos's scripts/build_native_app.sh builds it (gnu11, -O2, SDL2, libm), for the Cortex-A35 with
# Buildroot's flags (never -march=native). Unchanged: since 2026-12-09 our pad has the stock codes, so r3i6nos's raw button numbers are right.
# What its viewer runs, when the image has it: nttplay (MIDI, tracker music), ffmpeg (video, sound, WebP, TIFF, PSD), bsdtar (7-Zip, RAR ...).
################################################################################

COMMANDER_POCKETTE_VERSION = b16ba6ad7ca9e36a0b07f54cdcd3039c30cb318a
COMMANDER_POCKETTE_SITE = $(call github,joashchee,r3i6nos,$(COMMANDER_POCKETTE_VERSION))
COMMANDER_POCKETTE_SOURCE = r3i6nos-$(COMMANDER_POCKETTE_VERSION).tar.gz
COMMANDER_POCKETTE_LICENSE = MIT (Commander, r3i6nos's theme, ANSIapps Mono)
COMMANDER_POCKETTE_LICENSE_FILES = LICENSE
COMMANDER_POCKETTE_DEPENDENCIES = sdl2 host-pkgconf

define COMMANDER_POCKETTE_BUILD_CMDS
	$(TARGET_CC) $(TARGET_CFLAGS) -std=gnu11 -Wall -Wextra -O2 -I $(@D)/theme \
		-DR3_BUILD_COMMIT='"r3i6nos $(shell echo $(COMMANDER_POCKETTE_VERSION) | cut -c1-7) (Pockette)"' \
		-o $(@D)/commander $(@D)/apps/commander-native/commander.c \
		$(TARGET_LDFLAGS) `$(PKG_CONFIG_HOST_BINARY) --cflags --libs sdl2` -lm
endef

define COMMANDER_POCKETTE_INSTALL_TARGET_CMDS
	$(INSTALL) -D -m 0755 $(@D)/commander $(TARGET_DIR)/usr/bin/commander
	$(INSTALL) -D -m 0644 $(@D)/LICENSE $(TARGET_DIR)/usr/share/commander/LICENSE
	$(INSTALL) -D -m 0644 $(BR2_EXTERNAL_POCKETTE_PATH)/../../installer/app/public/fonts/ansiapps/LICENSE-MIT $(TARGET_DIR)/usr/share/commander/LICENSE-ansiapps-mono
endef

$(eval $(generic-package))
