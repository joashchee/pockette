################################################################################
#
# pockette-standby: automatic sleep (docs/STANDBY.md); Pockette's own code, in this tree
#
################################################################################

POCKETTE_STANDBY_VERSION = 1
POCKETTE_STANDBY_SITE = $(BR2_EXTERNAL_POCKETTE_PATH)/package/pockette-standby/src
POCKETTE_STANDBY_SITE_METHOD = local
POCKETTE_STANDBY_LICENSE = MIT
POCKETTE_STANDBY_LICENSE_FILES = LICENSE

define POCKETTE_STANDBY_BUILD_CMDS
	$(TARGET_MAKE_ENV) $(MAKE) -C $(@D) CC="$(TARGET_CC)" CFLAGS="$(TARGET_CFLAGS)" LDFLAGS="$(TARGET_LDFLAGS)"
endef

define POCKETTE_STANDBY_INSTALL_TARGET_CMDS
	$(INSTALL) -D -m 0755 $(@D)/pockette-standby $(TARGET_DIR)/usr/bin/pockette-standby
endef

$(eval $(generic-package))
