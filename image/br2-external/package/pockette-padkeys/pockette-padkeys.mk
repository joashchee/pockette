################################################################################
#
# pockette-padkeys: the pad as a keyboard for Ren'Py (docs/RUNTIMES.md); Pockette's own code, in this tree
#
################################################################################

POCKETTE_PADKEYS_VERSION = 1
POCKETTE_PADKEYS_SITE = $(BR2_EXTERNAL_POCKETTE_PATH)/package/pockette-padkeys/src
POCKETTE_PADKEYS_SITE_METHOD = local
POCKETTE_PADKEYS_LICENSE = MIT
POCKETTE_PADKEYS_LICENSE_FILES = LICENSE

define POCKETTE_PADKEYS_BUILD_CMDS
	$(TARGET_MAKE_ENV) $(MAKE) -C $(@D) CC="$(TARGET_CC)" CFLAGS="$(TARGET_CFLAGS)" LDFLAGS="$(TARGET_LDFLAGS)"
endef

define POCKETTE_PADKEYS_INSTALL_TARGET_CMDS
	$(INSTALL) -D -m 0755 $(@D)/pockette-padkeys $(TARGET_DIR)/usr/bin/pockette-padkeys
endef

$(eval $(generic-package))
