################################################################################
# mididos: DOSBox Pure at the commit mididos pins (downloaded and checked here), built with mididos's host from a checkout given to
# image/build.sh --mididos DIR (PK_MIDIDOS_DIR; read only, nothing of it is kept in this repository). Without it nothing is installed.
# The commit and hash must be those of the checkout's core/PIN; the build stops when they differ.
################################################################################

MIDIDOS_POCKETTE_VERSION = 34362414999c5cf55e1481d93c3332d460df539d
MIDIDOS_POCKETTE_SITE = https://codeberg.org/schelling/dosbox-pure/archive
MIDIDOS_POCKETTE_SOURCE = $(MIDIDOS_POCKETTE_VERSION).tar.gz
MIDIDOS_POCKETTE_LICENSE = GPL-2.0+
MIDIDOS_POCKETTE_LICENSE_FILES = LICENSE
MIDIDOS_POCKETTE_DEPENDENCIES = sdl2 alsa-lib host-pkgconf

ifneq ($(PK_MIDIDOS_DIR),)
# never -march=native or -mcpu=native: the same cortex-a35 as the rest of the image
MIDIDOS_POCKETTE_MAKE = $(TARGET_MAKE_ENV) $(MAKE) -C $(PK_MIDIDOS_DIR) \
	CC="$(TARGET_CC)" CXX="$(TARGET_CXX)" STRIP="$(TARGET_STRIP)" PKG_CONFIG="$(PKG_CONFIG_HOST_BINARY)" \
	CPUFLAGS="-mcpu=cortex-a35" CORE_SRC=$(@D) OUT=$(@D)/mididos-out

define MIDIDOS_POCKETTE_BUILD_CMDS
	grep -qx 'DBP_COMMIT=$(MIDIDOS_POCKETTE_VERSION)' $(PK_MIDIDOS_DIR)/core/PIN || \
		{ echo "mididos-pockette: the checkout pins another DOSBox Pure commit; update this package's version and hash"; exit 1; }
	$(MIDIDOS_POCKETTE_MAKE) all
endef

define MIDIDOS_POCKETTE_INSTALL_TARGET_CMDS
	$(INSTALL) -D -m 0755 $(@D)/mididos-out/mididos $(TARGET_DIR)/usr/bin/mididos
	$(INSTALL) -D -m 0755 $(@D)/mididos-out/dosbox_pure_libretro.so $(TARGET_DIR)/usr/lib/mididos/dosbox_pure_libretro.so
	$(INSTALL) -D -m 0644 $(@D)/LICENSE $(TARGET_DIR)/usr/share/pockette/licences/mididos/LICENSE
	printf 'mididos %s, DOSBox Pure %s\n' "$$(cat $(PK_MIDIDOS_DIR)/VERSION)" $(MIDIDOS_POCKETTE_VERSION) > $(TARGET_DIR)/usr/share/pockette/licences/mididos/SOURCE
endef
else
define MIDIDOS_POCKETTE_BUILD_CMDS
	@echo "mididos-pockette: no PK_MIDIDOS_DIR (image/build.sh --mididos DIR): the image has no mididos"
endef
endif

$(eval $(generic-package))
